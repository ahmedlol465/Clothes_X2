// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get language => 'اللغة';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get chooseLanguage => 'اختر اللغة';

  @override
  String get statusNew => 'جديد';

  @override
  String get statusConfirmed => 'مؤكد';

  @override
  String get statusShipped => 'تم الشحن';

  @override
  String get statusDelivered => 'تم التسليم';

  @override
  String get statusCancelled => 'ملغي';

  @override
  String get fieldName => 'الاسم';

  @override
  String get yourCart => 'سلتك';

  @override
  String get cartEmpty => 'سلتك فاضية. أضف قطعًا من الاقتراحات بالأسفل.';

  @override
  String get total => 'الإجمالي';

  @override
  String get payCod => 'الدفع نقدًا عند الاستلام.';

  @override
  String get placingOrder => 'جاري تسجيل طلبك…';

  @override
  String get checkout => 'إتمام الطلب';

  @override
  String get pickSizeFirst => 'اختار المقاس الأول';

  @override
  String sizeLabel(String size) {
    return 'المقاس: $size';
  }

  @override
  String get checkoutFailed => 'فشل إتمام الطلب. هل الخادم شغال؟';

  @override
  String get codNote => 'الدفع عند الاستلام. تدفع عند وصول الطلب.';

  @override
  String get fieldPhone => 'الهاتف';

  @override
  String get fieldAddress => 'عنوان التوصيل';

  @override
  String get fieldCity => 'المدينة';

  @override
  String get checkoutFormError =>
      'من فضلك أدخل اسمك ورقم الهاتف وعنوان التوصيل.';

  @override
  String get placeOrder => 'تأكيد الطلب';

  @override
  String get orderPlaced => 'تم تسجيل الطلب';

  @override
  String itemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قطعة',
      few: '$count قطع',
      two: 'قطعتان',
      one: 'قطعة واحدة',
    );
    return '$_temp0';
  }

  @override
  String orderCodLine(String id) {
    return 'الطلب $id - الدفع عند الاستلام';
  }

  @override
  String get done => 'تم';

  @override
  String get payMethod => 'طريقة الدفع';

  @override
  String get payCodOption => 'الدفع عند الاستلام';

  @override
  String get payCardWhop => 'بطاقة (Whop)';

  @override
  String get payOpened =>
      'أكمل الدفع في الصفحة اللي اتفتحت. الطلب بيتأكد كمدفوع لما شركة الدفع تبلّغنا.';

  @override
  String get payRedirectFailed =>
      'الطلب اتسجل لكن صفحة الدفع ماتفتحتش. لسه غير مدفوع وتقدر تدفع عند الاستلام.';

  @override
  String get payRateNote => 'الدفع أونلاين بيتحاسب بالدولار بسعر الصرف الحالي.';
}
