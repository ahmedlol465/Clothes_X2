// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get language => 'Language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get chooseLanguage => 'Choose language';

  @override
  String get statusNew => 'New';

  @override
  String get statusConfirmed => 'Confirmed';

  @override
  String get statusShipped => 'Shipped';

  @override
  String get statusDelivered => 'Delivered';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get fieldName => 'Name';

  @override
  String get yourCart => 'Your Cart';

  @override
  String get cartEmpty =>
      'Your cart is empty. Add pieces from the picks below.';

  @override
  String get total => 'Total';

  @override
  String get payCod => 'Pay cash on delivery.';

  @override
  String get placingOrder => 'Placing your order…';

  @override
  String get checkout => 'Checkout';

  @override
  String get pickSizeFirst => 'Pick a size first';

  @override
  String sizeLabel(String size) {
    return 'Size: $size';
  }

  @override
  String get checkoutFailed => 'Checkout failed. Is the backend running?';

  @override
  String get codNote => 'Cash on delivery. You pay when the order arrives.';

  @override
  String get fieldPhone => 'Phone';

  @override
  String get fieldAddress => 'Delivery address';

  @override
  String get fieldCity => 'City';

  @override
  String get checkoutFormError =>
      'Please enter your name, a phone number and the delivery address.';

  @override
  String get placeOrder => 'Place order';

  @override
  String get orderPlaced => 'Order placed';

  @override
  String itemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String orderCodLine(String id) {
    return 'Order $id - pay cash on delivery';
  }

  @override
  String get done => 'Done';

  @override
  String get payMethod => 'Payment method';

  @override
  String get payCodOption => 'Cash on delivery';

  @override
  String get payCardWhop => 'Card (Whop)';

  @override
  String get payOpened =>
      'Finish the payment in the page that opened. Your order is confirmed as paid once the payment provider tells us.';

  @override
  String get payRedirectFailed =>
      'Order placed, but the payment page could not open. It stays unpaid; you can pay on delivery.';

  @override
  String get payRateNote =>
      'Online payments are charged in USD at the current exchange rate.';
}
