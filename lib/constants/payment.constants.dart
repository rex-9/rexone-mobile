class BillingIntervals {
  const BillingIntervals._();

  static const day = 'day';
  static const week = 'week';
  static const month = 'month';
  static const year = 'year';

  static const all = <String>[day, week, month, year];
}

class CouponTypes {
  const CouponTypes._();

  static const percentage = 'percentage';
  static const fixed = 'fixed';
}

class PaymentConfig {
  const PaymentConfig._();

  /// Set to true to enable In-App Purchases (Google Play & Apple App Store).
  /// Kept false by default for silent, clean, pluggable decoupling.
  static bool enableInAppPurchases = false;

  /// When both IAP and Stripe web checkout are available, prefer IAP.
  static bool preferInAppPurchases = false;
}

class PaymentProviders {
  const PaymentProviders._();

  static const stripe = 'stripe';
  static const googlePlay = 'google_play';
  static const appStore = 'app_store';

  static const inApp = <String>[googlePlay, appStore];
  static const all = <String>[stripe, googlePlay, appStore];
}

class PaymentTypes {
  const PaymentTypes._();

  static const purchase = 'purchase';
  static const subscription = 'subscription';
}

class PaymentCurrencies {
  const PaymentCurrencies._();

  static const usd = 'usd';
  static const mmk = 'mmk';
  static const sgd = 'sgd';
  static const all = <String>[usd, mmk, sgd];

  static const usdSymbol = r'$';
  static const mmkSymbol = 'MMK ';
  static const sgdSymbol = r'S$';
}
