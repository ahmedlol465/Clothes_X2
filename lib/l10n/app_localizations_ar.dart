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
  String get adminOrdersTitle => 'الطلبات';

  @override
  String get statOrders => 'الطلبات';

  @override
  String get statNew => 'جديد';

  @override
  String get statRevenue => 'الإيرادات';

  @override
  String get tabOrders => 'الطلبات';

  @override
  String get tabBuyList => 'قائمة الشراء';

  @override
  String get tabCustomers => 'العملاء';

  @override
  String get filterAll => 'الكل';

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
  String get noOrdersYet => 'لا توجد طلبات بعد.';

  @override
  String get noCustomersYet => 'لا يوجد عملاء بعد.';

  @override
  String get nothingToBuy => 'لا شيء للشراء: لا توجد طلبات جديدة أو مؤكدة.';

  @override
  String get cancelOrder => 'إلغاء';

  @override
  String markStatus(String status) {
    return 'تحديد كـ $status';
  }

  @override
  String get adminLoadError =>
      'تعذر تحميل الطلبات. هل الحساب أدمن والخادم شغال؟';

  @override
  String get statusChangeError => 'تعذر تغيير الحالة.';

  @override
  String orderTotalLine(String total, String method, String payment) {
    return 'الإجمالي $total ($method، $payment)';
  }

  @override
  String fromStore(String store) {
    return 'من: $store';
  }

  @override
  String customerOrdersLine(String orders, String cancelled, String spent) {
    return '$orders طلبات ($cancelled ملغاة) | الإنفاق $spent';
  }

  @override
  String storesLabel(String stores) {
    return 'المحلات: $stores';
  }

  @override
  String lastOrderLabel(String number) {
    return 'آخر طلب: $number';
  }

  @override
  String payStore(String cost, String customers, String margin) {
    return 'ادفع للمحل $cost | العملاء $customers | الهامش $margin';
  }

  @override
  String get adminMenuProducts => 'الأدمن: المنتجات';

  @override
  String get addProduct => 'أضف منتج';

  @override
  String get editProduct => 'تعديل المنتج';

  @override
  String get deleteWord => 'حذف';

  @override
  String get cancelWord => 'إلغاء';

  @override
  String get saveWord => 'حفظ';

  @override
  String get deleteProductConfirm => 'تحذف المنتج ده؟ مفيش تراجع.';

  @override
  String get productSaved => 'اتحفظ';

  @override
  String get fieldName => 'الاسم';

  @override
  String get fieldCategory => 'الفئة';

  @override
  String get fieldPrice => 'السعر (جنيه)';

  @override
  String get fieldOriginalPrice => 'السعر قبل الخصم (اختياري)';

  @override
  String get fieldImageUrl => 'رابط الصورة (اختياري)';

  @override
  String get fieldStore => 'المتجر';

  @override
  String get fieldColor => 'اللون (اختياري)';

  @override
  String get fieldSizes => 'المقاسات مفصولة بفواصل (اختياري)';

  @override
  String get fieldReason => 'سبب الترشيح (اختياري)';

  @override
  String get inStockLabel => 'متوفر';

  @override
  String get searchProducts => 'دوّر في المنتجات';

  @override
  String get noProducts => 'مفيش منتجات لسه';

  @override
  String get adminMenuOrders => 'الأدمن: الطلبات';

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
