import 'package:flutter/foundation.dart';

import '../../core/api/smartwardrobe_api.dart';
import '../../core/location/device_location.dart';
import '../backend_status.dart';
import '../models.dart';
import '../dto/mappers.dart';

/// Outcome of [OutfitsController.createOutfit].
enum SaveOutfitResult {
  /// The outfit was persisted and the saved grid refreshed.
  saved,

  /// An identical outfit (same name, occasion and ordered items) is already
  /// saved, so no second record was created.
  duplicate,

  /// The save failed; the backend status carries the reason.
  failed,
}

/// Outfits, today's pick, live weather and compatibility scoring.
class OutfitsController extends ChangeNotifier {
  OutfitsController({
    required SmartWardrobeApi api,
    required BackendStatus status,
  })  : _api = api,
        _status = status;

  final SmartWardrobeApi _api;
  final BackendStatus _status;

  SmartWardrobeApi get api => _api;

  List<Outfit> saved = [];
  Outfit? today;
  Map<String, dynamic>? weather;

  Future<void> loadSaved() async {
    try {
      final res = await _api.outfits();
      saved = [
        for (final j in res)
          outfitFromJson(Map<String, dynamic>.from(j as Map)),
      ];
      _status.markOnline();
      notifyListeners();
    } catch (e) {
      _status.markOffline(e);
    }
  }


  /// Today's pick + live weather. The two loads are independent: a failing
  /// outfit call must never pin the weather pill, and vice versa.
  /// Occasion the Today row on home is set to; pre-filled from the
  /// onboarding answers, changeable with one tap, remembered per session.
  String todayOccasion = 'casual';

  Future<void> loadToday({String? occasion}) async {
    occasion ??= todayOccasion;
    todayOccasion = occasion;
    // One GPS fix feeds both the recommendation and the weather pill so the
    // outfit is picked for the same weather the card shows. A slow or refused
    // fix must not hold the whole screen: after two and a half seconds the
    // backend's configured city is used instead.
    ({double lat, double lon})? coords;
    try {
      coords = await currentCoords().timeout(const Duration(seconds: 3));
    } catch (_) {
      coords = null;
    }

    // The look and the weather are independent requests; running them one after
    // the other made the home screen wait for both in sequence.
    final outfitFuture = _api.recommendedOutfits(
      occasion: occasion,
      count: 1,
      lat: coords?.lat,
      lon: coords?.lon,
    );
    final weatherFuture = _loadLiveWeather(coords);

    var outfitsOk = false;
    try {
      final outfits = await outfitFuture;
      if (outfits.isNotEmpty) {
        today = outfitFromJson(
          Map<String, dynamic>.from(outfits.first as Map),
        );
      }
      outfitsOk = true;
    } catch (e) {
      _status.markOffline(e);
    }
    try {
      final live = await weatherFuture;
      if (live != null) weather = live;
      _status.markOnline();
      notifyListeners();
    } catch (e) {
      _status.markOffline(e);
      if (outfitsOk) notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> _loadLiveWeather(
    ({double lat, double lon})? coords,
  ) async {
    try {
      if (coords != null) {
        return await _api.weather(lat: coords.lat, lon: coords.lon);
      }
    } catch (_) {
      // GPS failed — fall through to the IP lookup below.
    }
    // No GPS fix: ask the backend for its configured default city rather than
    // guessing from the public IP. A datacenter, campus NAT or VPN address
    // geolocates to wherever the provider is hosted — the demo machine was
    // resolved to Boardman, Oregon and the home screen offered a 0C outfit for
    // Cairo. The backend default (DEFAULT_LOCATION, Cairo here) is the honest
    // fallback; `ipCoords` stays available for callers that want it.
    return _api.weather();
  }

  Future<Map<String, dynamic>?> compatibility(
    List<String> itemIds, {
    String occasion = 'casual',
  }) async {
    try {
      final res = await _api.compatibility(itemIds, occasion: occasion);
      _status.markOnline();
      return res;
    } catch (e) {
      _status.markOffline(e);
      return null;
    }
  }

  /// Identity used to collapse repeated saves: two outfits are "the same save"
  /// when they share a trimmed [Outfit.name], a case-insensitive trimmed
  /// [Outfit.occasion] and the exact same ordered [Outfit.itemIds].
  ///
  /// The rule is deliberately strict (all three fields, order-sensitive) so it
  /// can only ever under-merge: two genuinely different outfits are never
  /// collapsed into one.
  static bool sameOutfit(Outfit a, Outfit b) {
    if (a.name.trim() != b.name.trim()) return false;
    if (a.occasion.trim().toLowerCase() != b.occasion.trim().toLowerCase()) {
      return false;
    }
    final x = a.itemIds ?? const <String>[];
    final y = b.itemIds ?? const <String>[];
    if (x.length != y.length) return false;
    for (var i = 0; i < x.length; i++) {
      if (x[i] != y[i]) return false;
    }
    return true;
  }

  /// Saves a user-created outfit (§8.5 `POST /outfits`) and refreshes [saved]
  /// so the new outfit shows up in the Saved grid without leaving the screen.
  ///
  /// The backend scores the selected pieces itself, so only the name, the
  /// item ids and the occasion cross the wire. Repeated saves of the exact
  /// same outfit are collapsed: the current list is refreshed first, and when
  /// [sameOutfit] matches an existing entry the POST is skipped and
  /// [SaveOutfitResult.duplicate] is returned, so a double tap cannot mint a
  /// second identical record. Any failure returns [SaveOutfitResult.failed].
  Future<SaveOutfitResult> createOutfit({
    required String name,
    required List<String> itemIds,
    String occasion = 'Casual',
  }) async {
    if (name.trim().isEmpty || itemIds.isEmpty) {
      return SaveOutfitResult.failed;
    }
    final candidate = Outfit(
      id: '',
      name: name,
      image: '',
      occasion: occasion,
      match: 0,
      pieces: const <String>[],
      itemIds: itemIds,
    );
    // Refresh against the server before deciding, so the duplicate check does
    // not trust a stale cache. When the refresh fails the POST below fails
    // too, so the duplicate check is simply skipped offline.
    await loadSaved();
    if (saved.any((o) => sameOutfit(o, candidate))) {
      return SaveOutfitResult.duplicate;
    }
    try {
      await _api.createOutfit(name, itemIds, occasion: occasion);
      _status.markOnline();
      await loadSaved();
      return SaveOutfitResult.saved;
    } catch (e) {
      _status.markOffline(e);
      return SaveOutfitResult.failed;
    }
  }

  bool _toggling = false;

  /// The saved copy of [candidate], or null when it is not saved.
  Outfit? findSaved(Outfit candidate) {
    for (final o in saved) {
      if (sameOutfit(o, candidate)) return o;
    }
    // The backend treats the same SET of pieces as the same outfit whatever
    // its name or order (a second save returns the first one). Match the
    // same way, otherwise an outfit saved earlier under another name looks
    // "not saved": the Favorite tap then reports a failure and the Save tap
    // keeps re-posting instead of toggling.
    final want = _idSet(candidate.itemIds);
    if (want.isEmpty) return null;
    for (final o in saved) {
      final have = _idSet(o.itemIds);
      if (have.length == want.length && have.containsAll(want)) return o;
    }
    return null;
  }

  static Set<String> _idSet(List<String>? ids) =>
      {for (final id in ids ?? const <String>[]) id};

  /// Star button: saves the outfit, or removes it from Saved when it is
  /// already there. Returns true when it is saved afterwards, false when it
  /// was removed, null on failure. Taps while a call is running are ignored,
  /// and the list is refreshed first, so repeated taps never store it twice.
  Future<bool?> toggleSaved({
    required String name,
    required List<String> itemIds,
    String occasion = 'Casual',
  }) async {
    if (_toggling || itemIds.isEmpty) return null;
    _toggling = true;
    try {
      await loadSaved();
      final candidate = Outfit(
        id: '', name: name, image: '', occasion: occasion,
        match: 0, pieces: const <String>[], itemIds: itemIds,
      );
      final existing = findSaved(candidate);
      if (existing != null) {
        await _api.deleteOutfit(existing.id);
        await loadSaved();
        return false;
      }
      await _api.createOutfit(name, itemIds, occasion: occasion);
      await loadSaved();
      return true;
    } catch (e) {
      _status.markOffline(e);
      return null;
    } finally {
      _toggling = false;
    }
  }

  /// Favorite button: makes sure the outfit is saved (once), then flips its
  /// favorite flag. Returns the new favorite state, or null on failure.
  Future<bool?> toggleFavoriteFor({
    required String name,
    required List<String> itemIds,
    String occasion = 'Casual',
  }) async {
    if (_toggling || itemIds.isEmpty) return null;
    _toggling = true;
    try {
      await loadSaved();
      final candidate = Outfit(
        id: '', name: name, image: '', occasion: occasion,
        match: 0, pieces: const <String>[], itemIds: itemIds,
      );
      var existing = findSaved(candidate);
      if (existing == null) {
        await _api.createOutfit(name, itemIds, occasion: occasion);
        await loadSaved();
        existing = findSaved(candidate);
        if (existing == null) return null;
      }
      await _api.toggleFavorite(existing.id);
      await loadSaved();
      return findSaved(candidate)?.favorite ?? false;
    } catch (e) {
      _status.markOffline(e);
      return null;
    } finally {
      _toggling = false;
    }
  }

  Future<bool> toggleFavorite(Outfit outfit) async {
    try {
      await _api.toggleFavorite(outfit.id);
      _status.markOnline();
      await loadSaved();
      return true;
    } catch (e) {
      _status.markOffline(e);
      return false;
    }
  }

  Future<Outfit?> remix(List<String> itemIds, String variant) async {
    if (itemIds.isEmpty) return null;
    try {
      final res = await _api.remix(itemIds, variant);
      final outfit = res['outfit'];
      _status.markOnline();
      return outfit is Map
          ? outfitFromJson(Map<String, dynamic>.from(outfit))
          : null;
    } catch (e) {
      _status.markOffline(e);
      return null;
    }
  }

  Future<bool> feedback(Outfit outfit, {int rating = 5}) async {
    try {
      await _api.outfitFeedback(outfit.id, rating: rating);
      _status.markOnline();
      return true;
    } catch (e) {
      _status.markOffline(e);
      return false;
    }
  }

  void reset() {
    saved = [];
    today = null;
    weather = null;
  }
}
