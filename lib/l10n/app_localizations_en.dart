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
  String get adminOrdersTitle => 'Orders';

  @override
  String get statOrders => 'Orders';

  @override
  String get statNew => 'New';

  @override
  String get statRevenue => 'Revenue';

  @override
  String get tabOrders => 'Orders';

  @override
  String get tabBuyList => 'Buy list';

  @override
  String get tabCustomers => 'Customers';

  @override
  String get filterAll => 'All';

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
  String get noOrdersYet => 'No orders yet.';

  @override
  String get noCustomersYet => 'No customers yet.';

  @override
  String get nothingToBuy => 'Nothing to buy: no new or confirmed orders.';

  @override
  String get cancelOrder => 'Cancel';

  @override
  String markStatus(String status) {
    return 'Mark $status';
  }

  @override
  String get adminLoadError =>
      'Could not load orders. Admin account and backend running?';

  @override
  String get statusChangeError => 'Could not change the status.';

  @override
  String orderTotalLine(String total, String method, String payment) {
    return 'Total $total ($method, $payment)';
  }

  @override
  String fromStore(String store) {
    return 'from: $store';
  }

  @override
  String customerOrdersLine(String orders, String cancelled, String spent) {
    return '$orders orders ($cancelled cancelled) | spent $spent';
  }

  @override
  String storesLabel(String stores) {
    return 'Stores: $stores';
  }

  @override
  String lastOrderLabel(String number) {
    return 'Last order: $number';
  }

  @override
  String payStore(String cost, String customers, String margin) {
    return 'Pay store $cost | customers $customers | margin $margin';
  }

  @override
  String get adminMenuProducts => 'Admin: Products';

  @override
  String get addProduct => 'Add product';

  @override
  String get editProduct => 'Edit product';

  @override
  String get deleteWord => 'Delete';

  @override
  String get cancelWord => 'Cancel';

  @override
  String get saveWord => 'Save';

  @override
  String get deleteProductConfirm =>
      'Delete this product? This cannot be undone.';

  @override
  String get productSaved => 'Saved';

  @override
  String get fieldName => 'Name';

  @override
  String get fieldCategory => 'Category';

  @override
  String get fieldPrice => 'Price (EGP)';

  @override
  String get fieldOriginalPrice => 'Original price (optional)';

  @override
  String get fieldImageUrl => 'Image URL (optional)';

  @override
  String get fieldStore => 'Store';

  @override
  String get fieldColor => 'Color (optional)';

  @override
  String get fieldSizes => 'Sizes, comma separated (optional)';

  @override
  String get fieldReason => 'Why recommended (optional)';

  @override
  String get inStockLabel => 'In stock';

  @override
  String get searchProducts => 'Search products';

  @override
  String get noProducts => 'No products yet';

  @override
  String get adminMenuOrders => 'Admin: Orders';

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
