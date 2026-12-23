// lib/modules/payment/models/product.model.dart
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/helpers/helpers.dart';

class ProductModel {
  final String id;
  final String name;
  final String description;
  final String price;
  final int unitAmount;
  final String currency;
  final String? interval;
  final String periodLabel;
  final bool recurring;
  final bool active;
  final bool free;
  final bool consumable;
  final String? stripeProductId;
  final String? stripePriceId;
  final String? googlePlayProductId;
  final String? appStoreProductId;
  final List<String> supportedProviders;

  ProductModel({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.unitAmount,
    required this.currency,
    this.interval,
    required this.periodLabel,
    required this.recurring,
    required this.active,
    this.free = false,
    this.consumable = false,
    this.stripeProductId,
    this.stripePriceId,
    this.googlePlayProductId,
    this.appStoreProductId,
    this.supportedProviders = const [],
  });

  bool get isFree => free || unitAmount <= 0;

  String get formattedPrice {
    if (isFree) return price.trim().isNotEmpty ? price : 'Free';
    if (unitAmount > 0) return MoneyHelper.format(unitAmount, currency);
    return price;
  }

  /// Returns the native platform in-app store SKU:
  /// Google Play Product ID on Android, App Store Product ID on iOS.
  String? get storeId {
    switch (PaymentConfig.currentPlatform) {
      case PaymentPlatform.android:
        return googlePlayProductId;
      case PaymentPlatform.ios:
        return appStoreProductId;
      case PaymentPlatform.other:
        return null;
    }
  }

  /// Whether this product is available for native in-app purchase on the current device.
  bool get isInApp => storeId != null && storeId!.isNotEmpty;

  /// Whether this product supports web / card checkout via Stripe.
  bool get supportsStripe =>
      (stripePriceId != null && stripePriceId!.isNotEmpty) ||
      supportedProviders.contains(PaymentProviders.stripe);

  static String? _normalizeOptionalId(dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) return null;
    return text;
  }

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final amount = MoneyHelper.parseNonNegativeMinor(
      json[PaymentKeys.unitAmount],
    );

    final providersRaw = json[PaymentKeys.supportedProviders];
    final providersList = providersRaw is List
        ? providersRaw
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
        : <String>[];

    final stripeProductId = _normalizeOptionalId(
      json[PaymentKeys.stripeProductId],
    );
    final stripePriceId = _normalizeOptionalId(json[PaymentKeys.stripePriceId]);
    final googlePlayProductId = _normalizeOptionalId(
      json[PaymentKeys.googlePlayProductId],
    );
    final appStoreProductId = _normalizeOptionalId(
      json[PaymentKeys.appStoreProductId],
    );

    final currency = MoneyHelper.normalizeCurrency(
      json[PaymentKeys.currency]?.toString() ?? PaymentCurrencies.usd,
    );
    final rawPrice = json[PaymentKeys.price]?.toString().trim();
    final resolvedPrice = (rawPrice != null && rawPrice.isNotEmpty)
        ? rawPrice
        : (amount <= 0 ? 'Free' : MoneyHelper.format(amount, currency));

    return ProductModel(
      id: json[ApiKeys.id]?.toString() ?? '',
      name: json[PaymentKeys.name]?.toString() ?? '',
      description: json[PaymentKeys.description]?.toString() ?? '',
      price: resolvedPrice,
      unitAmount: amount,
      currency: currency,
      interval: _normalizeOptionalId(json[PaymentKeys.interval]),
      periodLabel: json[PaymentKeys.periodLabel]?.toString() ?? '',
      recurring: json[PaymentKeys.recurring] == true,
      active: json[PaymentKeys.active] != false,
      free: json[PaymentKeys.free] == true || amount <= 0,
      consumable: json[PaymentKeys.consumable] == true,
      stripeProductId: stripeProductId,
      stripePriceId: stripePriceId,
      googlePlayProductId: googlePlayProductId,
      appStoreProductId: appStoreProductId,
      supportedProviders: providersList,
    );
  }

  Map<String, dynamic> toJson() => {
    ApiKeys.id: id,
    PaymentKeys.name: name,
    PaymentKeys.description: description,
    PaymentKeys.price: price,
    PaymentKeys.unitAmount: unitAmount,
    PaymentKeys.currency: currency,
    PaymentKeys.interval: interval,
    PaymentKeys.periodLabel: periodLabel,
    PaymentKeys.recurring: recurring,
    PaymentKeys.active: active,
    PaymentKeys.free: isFree,
    PaymentKeys.consumable: consumable,
    if (stripeProductId != null) PaymentKeys.stripeProductId: stripeProductId,
    if (stripePriceId != null) PaymentKeys.stripePriceId: stripePriceId,
    if (googlePlayProductId != null)
      PaymentKeys.googlePlayProductId: googlePlayProductId,
    if (appStoreProductId != null)
      PaymentKeys.appStoreProductId: appStoreProductId,
    if (supportedProviders.isNotEmpty)
      PaymentKeys.supportedProviders: supportedProviders,
  };
}
