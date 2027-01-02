import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/smartwardrobe_api.dart';
import '../backend_status.dart';

/// One thing that happened to one of the customer's orders.
class OrderUpdate {
  const OrderUpdate({
    required this.orderId,
    required this.orderNumber,
    required this.status,
    required this.at,
  });

  final String orderId;
  final String orderNumber;
  final String status;
  final DateTime? at;

  String get title => status.isEmpty
      ? 'Order $orderNumber updated'
      : 'Order $orderNumber is ${status.toLowerCase()}';

  String get body => switch (status.toLowerCase()) {
        'confirmed' => 'The store confirmed your order.',
        'shipped' => 'Your order is on its way.',
        'delivered' => 'Your order was delivered. Enjoy it.',
        'cancelled' => 'This order was cancelled.',
        'new' => 'Your order was received.',
        _ => 'Your order status changed.',
      };
}

/// Order status updates, computed from the orders the API already returns.
///
/// There is no notifications table and no push channel, so this is honest
/// about what it is: the app remembers the last status it showed for each
/// order and reports the ones that moved since. Nothing is invented, and the
/// time shown is the order's own updated time from the server.
class NotificationsController extends ChangeNotifier {
  NotificationsController({
    required SmartWardrobeApi api,
    required BackendStatus status,
  })  : _api = api,
        _status = status;

  final SmartWardrobeApi _api;
  final BackendStatus _status;

  static const _seenKey = 'sw.orders.seenStatus';

  List<OrderUpdate> updates = [];
  bool loading = false;
  String? error;

  /// The statuses the server reported most recently. They are only written to
  /// storage when the person has actually looked, so closing the app before
  /// opening the list does not swallow the update.
  Map<String, String> _latest = {};

  /// True once the person has opened the list for the updates on screen. The
  /// rows stay visible; only the badge goes quiet.
  bool _marked = false;

  /// Orders whose status the person has not looked at yet.
  int get unread => _marked ? 0 : updates.length;

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    notifyListeners();
    try {
      final res = await _api.shopOrders();
      final rows = (res['orders'] as List?) ?? const [];
      final prefs = await SharedPreferences.getInstance();
      final seen = _decode(prefs.getString(_seenKey));
      final found = <OrderUpdate>[];
      final next = <String, String>{};
      for (final row in rows) {
        if (row is! Map) continue;
        final id = '${row['id'] ?? ''}';
        if (id.isEmpty) continue;
        final status = '${row['status'] ?? ''}';
        next[id] = status;
        // An order this device has never recorded is a first sighting, not a
        // change: it is baselined below and nothing is reported for it. That
        // covers the first run after an install, a new order, and a second
        // account on the same device.
        final before = seen[id];
        if (before != null && before != status) {
          found.add(OrderUpdate(
            orderId: id,
            orderNumber: '${row['orderNumber'] ?? id}',
            status: status,
            at: DateTime.tryParse('${row['updatedAt'] ?? ''}'),
          ));
        }
      }
      _latest = next;
      // Record orders this device has not seen before, so a later status move
      // on them can be noticed. Statuses already stored are left untouched
      // until the person opens the list, so a refresh they never looked at
      // cannot swallow an update.
      final baseline = <String, String>{...seen};
      var added = false;
      for (final entry in next.entries) {
        if (!baseline.containsKey(entry.key)) {
          baseline[entry.key] = entry.value;
          added = true;
        }
      }
      if (added) {
        try {
          await prefs.setString(_seenKey, jsonEncode(baseline));
        } catch (_) {
          // Storage is best effort; the next refresh tries again.
        }
      }
      updates = found;
      _marked = false;
      error = null;
      _status.markOnline();
    } catch (_) {
      error = 'Could not check for order updates.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Opening the list is what marks them read.
  Future<void> markSeen() async {
    if (updates.isEmpty) return;
    _marked = true;
    notifyListeners();
    if (_latest.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_seenKey, jsonEncode(_latest));
    } catch (_) {
      // Storage is best effort; the list still shows what it showed.
    }
  }

  Map<String, String> _decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return {
          for (final entry in decoded.entries)
            '${entry.key}': '${entry.value}',
        };
      }
    } catch (_) {
      // A corrupt snapshot just means "nothing seen yet".
    }
    return {};
  }
}
