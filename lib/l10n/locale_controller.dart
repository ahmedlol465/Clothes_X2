import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app language. To add a language: drop `app_<code>.arb` into lib/l10n,
/// add its code to [supported] and its name to [names]. No other code changes.
class LocaleController extends ChangeNotifier {
  LocaleController._();
  static final LocaleController instance = LocaleController._();

  static const _key = 'sw.locale';
  static const supported = [Locale('en'), Locale('ar')];
  static const names = {'en': 'English', 'ar': 'العربية'};

  Locale? _locale; // null = follow the phone
  Locale? get locale => _locale;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_key);
    if (code != null && names.containsKey(code)) {
      _locale = Locale(code);
      notifyListeners();
    }
  }

  Future<void> set(Locale? locale) async {
    _locale = locale;
    final prefs = await SharedPreferences.getInstance();
    if (locale == null) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, locale.languageCode);
    }
    notifyListeners();
  }
}
