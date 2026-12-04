import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageArabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @chooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose language'**
  String get chooseLanguage;

  /// No description provided for @adminOrdersTitle.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get adminOrdersTitle;

  /// No description provided for @statOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get statOrders;

  /// No description provided for @statNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get statNew;

  /// No description provided for @statRevenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get statRevenue;

  /// No description provided for @tabOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get tabOrders;

  /// No description provided for @tabBuyList.
  ///
  /// In en, this message translates to:
  /// **'Buy list'**
  String get tabBuyList;

  /// No description provided for @tabCustomers.
  ///
  /// In en, this message translates to:
  /// **'Customers'**
  String get tabCustomers;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @statusNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get statusNew;

  /// No description provided for @statusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get statusConfirmed;

  /// No description provided for @statusShipped.
  ///
  /// In en, this message translates to:
  /// **'Shipped'**
  String get statusShipped;

  /// No description provided for @statusDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get statusDelivered;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @noOrdersYet.
  ///
  /// In en, this message translates to:
  /// **'No orders yet.'**
  String get noOrdersYet;

  /// No description provided for @noCustomersYet.
  ///
  /// In en, this message translates to:
  /// **'No customers yet.'**
  String get noCustomersYet;

  /// No description provided for @nothingToBuy.
  ///
  /// In en, this message translates to:
  /// **'Nothing to buy: no new or confirmed orders.'**
  String get nothingToBuy;

  /// No description provided for @cancelOrder.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelOrder;

  /// No description provided for @markStatus.
  ///
  /// In en, this message translates to:
  /// **'Mark {status}'**
  String markStatus(String status);

  /// No description provided for @adminLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load orders. Admin account and backend running?'**
  String get adminLoadError;

  /// No description provided for @statusChangeError.
  ///
  /// In en, this message translates to:
  /// **'Could not change the status.'**
  String get statusChangeError;

  /// No description provided for @orderTotalLine.
  ///
  /// In en, this message translates to:
  /// **'Total {total} ({method}, {payment})'**
  String orderTotalLine(String total, String method, String payment);

  /// No description provided for @fromStore.
  ///
  /// In en, this message translates to:
  /// **'from: {store}'**
  String fromStore(String store);

  /// No description provided for @customerOrdersLine.
  ///
  /// In en, this message translates to:
  /// **'{orders} orders ({cancelled} cancelled) | spent {spent}'**
  String customerOrdersLine(String orders, String cancelled, String spent);

  /// No description provided for @storesLabel.
  ///
  /// In en, this message translates to:
  /// **'Stores: {stores}'**
  String storesLabel(String stores);

  /// No description provided for @lastOrderLabel.
  ///
  /// In en, this message translates to:
  /// **'Last order: {number}'**
  String lastOrderLabel(String number);

  /// No description provided for @payStore.
  ///
  /// In en, this message translates to:
  /// **'Pay store {cost} | customers {customers} | margin {margin}'**
  String payStore(String cost, String customers, String margin);

  /// No description provided for @adminMenuProducts.
  ///
  /// In en, this message translates to:
  /// **'Admin: Products'**
  String get adminMenuProducts;

  /// No description provided for @addProduct.
  ///
  /// In en, this message translates to:
  /// **'Add product'**
  String get addProduct;

  /// No description provided for @editProduct.
  ///
  /// In en, this message translates to:
  /// **'Edit product'**
  String get editProduct;

  /// No description provided for @deleteWord.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteWord;

  /// No description provided for @cancelWord.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelWord;

  /// No description provided for @saveWord.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveWord;

  /// No description provided for @deleteProductConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this product? This cannot be undone.'**
  String get deleteProductConfirm;

  /// No description provided for @productSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get productSaved;

  /// No description provided for @fieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get fieldName;

  /// No description provided for @fieldCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get fieldCategory;

  /// No description provided for @fieldPrice.
  ///
  /// In en, this message translates to:
  /// **'Price (EGP)'**
  String get fieldPrice;

  /// No description provided for @fieldOriginalPrice.
  ///
  /// In en, this message translates to:
  /// **'Original price (optional)'**
  String get fieldOriginalPrice;

  /// No description provided for @fieldImageUrl.
  ///
  /// In en, this message translates to:
  /// **'Image URL (optional)'**
  String get fieldImageUrl;

  /// No description provided for @fieldStore.
  ///
  /// In en, this message translates to:
  /// **'Store'**
  String get fieldStore;

  /// No description provided for @fieldColor.
  ///
  /// In en, this message translates to:
  /// **'Color (optional)'**
  String get fieldColor;

  /// No description provided for @fieldSizes.
  ///
  /// In en, this message translates to:
  /// **'Sizes, comma separated (optional)'**
  String get fieldSizes;

  /// No description provided for @fieldReason.
  ///
  /// In en, this message translates to:
  /// **'Why recommended (optional)'**
  String get fieldReason;

  /// No description provided for @inStockLabel.
  ///
  /// In en, this message translates to:
  /// **'In stock'**
  String get inStockLabel;

  /// No description provided for @searchProducts.
  ///
  /// In en, this message translates to:
  /// **'Search products'**
  String get searchProducts;

  /// No description provided for @noProducts.
  ///
  /// In en, this message translates to:
  /// **'No products yet'**
  String get noProducts;

  /// No description provided for @adminMenuOrders.
  ///
  /// In en, this message translates to:
  /// **'Admin: Orders'**
  String get adminMenuOrders;

  /// No description provided for @yourCart.
  ///
  /// In en, this message translates to:
  /// **'Your Cart'**
  String get yourCart;

  /// No description provided for @cartEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your cart is empty. Add pieces from the picks below.'**
  String get cartEmpty;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @payCod.
  ///
  /// In en, this message translates to:
  /// **'Pay cash on delivery.'**
  String get payCod;

  /// No description provided for @placingOrder.
  ///
  /// In en, this message translates to:
  /// **'Placing your order…'**
  String get placingOrder;

  /// No description provided for @checkout.
  ///
  /// In en, this message translates to:
  /// **'Checkout'**
  String get checkout;

  /// No description provided for @pickSizeFirst.
  ///
  /// In en, this message translates to:
  /// **'Pick a size first'**
  String get pickSizeFirst;

  /// No description provided for @sizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Size: {size}'**
  String sizeLabel(String size);

  /// No description provided for @checkoutFailed.
  ///
  /// In en, this message translates to:
  /// **'Checkout failed. Is the backend running?'**
  String get checkoutFailed;

  /// No description provided for @codNote.
  ///
  /// In en, this message translates to:
  /// **'Cash on delivery. You pay when the order arrives.'**
  String get codNote;

  /// No description provided for @fieldPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get fieldPhone;

  /// No description provided for @fieldAddress.
  ///
  /// In en, this message translates to:
  /// **'Delivery address'**
  String get fieldAddress;

  /// No description provided for @fieldCity.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get fieldCity;

  /// No description provided for @checkoutFormError.
  ///
  /// In en, this message translates to:
  /// **'Please enter your name, a phone number and the delivery address.'**
  String get checkoutFormError;

  /// No description provided for @placeOrder.
  ///
  /// In en, this message translates to:
  /// **'Place order'**
  String get placeOrder;

  /// No description provided for @orderPlaced.
  ///
  /// In en, this message translates to:
  /// **'Order placed'**
  String get orderPlaced;

  /// No description provided for @itemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String itemsCount(int count);

  /// No description provided for @orderCodLine.
  ///
  /// In en, this message translates to:
  /// **'Order {id} - pay cash on delivery'**
  String orderCodLine(String id);

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @payMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get payMethod;

  /// No description provided for @payCodOption.
  ///
  /// In en, this message translates to:
  /// **'Cash on delivery'**
  String get payCodOption;

  /// No description provided for @payCardWhop.
  ///
  /// In en, this message translates to:
  /// **'Card (Whop)'**
  String get payCardWhop;

  /// No description provided for @payOpened.
  ///
  /// In en, this message translates to:
  /// **'Finish the payment in the page that opened. Your order is confirmed as paid once the payment provider tells us.'**
  String get payOpened;

  /// No description provided for @payRedirectFailed.
  ///
  /// In en, this message translates to:
  /// **'Order placed, but the payment page could not open. It stays unpaid; you can pay on delivery.'**
  String get payRedirectFailed;

  /// No description provided for @payRateNote.
  ///
  /// In en, this message translates to:
  /// **'Online payments are charged in USD at the current exchange rate.'**
  String get payRateNote;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
