import 'package:intl/intl.dart';

/// Money, numbers and weekdays written the way the current language writes
/// them.
///
/// Prices used to be rounded to whole pounds and grouped with a hardcoded
/// comma, which both lost the piastres and ignored the language. Everything
/// user-facing that formats a number goes through here so one locale change
/// fixes the whole app.
abstract final class AppFormat {
  /// `1812.5` + `EGP` -> `1,812.50 EGP`, with the grouping the locale uses.
  static String money(Object? raw, {String? currency, String? locale}) {
    final code = (currency ?? '').trim();
    if (raw is num) {
      final format = NumberFormat.decimalPatternDigits(
        locale: locale,
        decimalDigits: 2,
      );
      final grouped = format.format(raw);
      return code.isEmpty ? grouped : '$grouped $code';
    }
    final text = '${raw ?? ''}'.trim();
    return text.isEmpty ? text : (code.isEmpty ? text : '$text $code');
  }

  /// A weekday label from the API (`Mon`, `Monday`, `MON`) in the app language.
  static String weekday(String label, {String? locale}) {
    final key = label.trim().toLowerCase();
    const names = {
      'mon': DateTime.monday,
      'monday': DateTime.monday,
      'tue': DateTime.tuesday,
      'tues': DateTime.tuesday,
      'tuesday': DateTime.tuesday,
      'wed': DateTime.wednesday,
      'wednesday': DateTime.wednesday,
      'thu': DateTime.thursday,
      'thur': DateTime.thursday,
      'thurs': DateTime.thursday,
      'thursday': DateTime.thursday,
      'fri': DateTime.friday,
      'friday': DateTime.friday,
      'sat': DateTime.saturday,
      'saturday': DateTime.saturday,
      'sun': DateTime.sunday,
      'sunday': DateTime.sunday,
    };
    final day = names[key];
    if (day == null) return label;
    // 2024-01-01 was a Monday, so this lands on the right weekday.
    final date = DateTime(2024, 1, 1).add(Duration(days: day - 1));
    return DateFormat.E(locale).format(date);
  }
}
