import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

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

class SubscriptionStatuses {
  const SubscriptionStatuses._();

  static const active = 'active';
  static const trialing = 'trialing';
  static const canceled = 'canceled';
}

enum PaymentPlatform { ios, android, other }

class PaymentRuntimeFlags {
  final bool iapIosEnabled;
  final bool iapAndroidEnabled;

  const PaymentRuntimeFlags({
    this.iapIosEnabled = false,
    this.iapAndroidEnabled = false,
  });
}

class PaymentConfig {
  const PaymentConfig._();

  static PaymentRuntimeFlags Function()? _runtimeFlagsReader;
  static PaymentPlatform? _platformOverride;

  /// Binds a live runtime settings reader (registered by [SettingController]).
  /// Defaults safely to disabled IAP flags when not bound.
  static void bindRuntimeFlags(PaymentRuntimeFlags Function()? reader) {
    _runtimeFlagsReader = reader;
  }

  /// Releases the bound reader only if it still belongs to the caller.
  static void unbindRuntimeFlags(PaymentRuntimeFlags Function() reader) {
    if (identical(_runtimeFlagsReader, reader)) {
      _runtimeFlagsReader = null;
    }
  }

  @visibleForTesting
  static set platformOverride(PaymentPlatform? value) {
    _platformOverride = value;
  }

  static PaymentPlatform get currentPlatform {
    if (_platformOverride != null) return _platformOverride!;
    if (kIsWeb) return PaymentPlatform.other;
    if (Platform.isIOS) return PaymentPlatform.ios;
    if (Platform.isAndroid) return PaymentPlatform.android;
    return PaymentPlatform.other;
  }

  static bool get isIos => currentPlatform == PaymentPlatform.ios;
  static bool get isAndroid => currentPlatform == PaymentPlatform.android;

  static PaymentRuntimeFlags get _flags =>
      _runtimeFlagsReader?.call() ?? const PaymentRuntimeFlags();

  static bool get iapIosEnabled => _flags.iapIosEnabled;
  static bool get iapAndroidEnabled => _flags.iapAndroidEnabled;

  /// Whether the current mobile OS strictly mandates native Store IAP only.
  /// Driven dynamically by Core `GET /v1/settings/public` with safe `false` defaults.
  static bool get isPlatformIapOnly =>
      (isIos && iapIosEnabled) || (isAndroid && iapAndroidEnabled);

  /// Whether In-App Purchases are enabled on the current device platform.
  static bool get enableInAppPurchases => isPlatformIapOnly;

  /// When native IAP is enabled on this platform, native IAP is preferred.
  static bool get preferInAppPurchases => isPlatformIapOnly;

  /// Native store subscription management links.
  static const appleSubscriptionsUrl =
      'https://apps.apple.com/account/subscriptions';
  static const googlePlaySubscriptionsUrl =
      'https://play.google.com/store/account/subscriptions';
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
}
