// lib/modules/payment/models/subscription.model.dart
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/helpers/helpers.dart';
import 'product.model.dart';

class SubscriptionModel {
  final String id;
  final String status;
  final String productId;
  final String? provider;
  final String? providerLabel;
  final String? providerSubscriptionId;
  final String? providerPriceId;
  final String currency;
  final int unitAmount;
  final int quantity;
  final String interval;
  final int intervalCount;
  final String? currentPeriodStart;
  final String? currentPeriodEnd;
  final String? startedAt;
  final String? endedAt;
  final String? canceledAt;
  final bool active;
  final bool canceled;
  final bool scheduledForCancellation;
  final String? productName;
  final ProductModel? product;
  final String? price;
  final String? periodLabel;

  SubscriptionModel({
    required this.id,
    required this.status,
    required this.productId,
    this.provider,
    this.providerLabel,
    this.providerSubscriptionId,
    this.providerPriceId,
    required this.currency,
    required this.unitAmount,
    required this.quantity,
    required this.interval,
    required this.intervalCount,
    this.currentPeriodStart,
    this.currentPeriodEnd,
    this.startedAt,
    this.endedAt,
    this.canceledAt,
    required this.active,
    required this.canceled,
    required this.scheduledForCancellation,
    this.productName,
    this.product,
    this.price,
    this.periodLabel,
  });

  factory SubscriptionModel.fromJson(Map<String, dynamic> json) {
    final status = json[PaymentKeys.status]?.toString() ?? '';
    final canceledAt = json[PaymentKeys.canceledAt]?.toString();
    final endedAt = json[PaymentKeys.endedAt]?.toString();
    final active =
        json[PaymentKeys.active] == true ||
        status == SubscriptionStatuses.active ||
        status == SubscriptionStatuses.trialing;
    final cancelAtPeriodEnd = json[PaymentKeys.cancelAtPeriodEnd] == true;
    final scheduled =
        json[PaymentKeys.scheduledForCancellation] == true ||
        cancelAtPeriodEnd ||
        (canceledAt != null && endedAt == null && active);

    final subId = json[PaymentKeys.providerSubscriptionId]?.toString() ?? '';
    final priceId = json[PaymentKeys.providerPriceId]?.toString() ?? '';
    final nestedProduct = json[PaymentKeys.product] is Map
        ? ProductModel.fromJson(
            Map<String, dynamic>.from(json[PaymentKeys.product] as Map),
          )
        : null;
    final rawProductName = json[PaymentKeys.productName]?.toString().trim();
    final resolvedProductName =
        (rawProductName != null && rawProductName.isNotEmpty)
        ? rawProductName
        : (nestedProduct != null && nestedProduct.name.trim().isNotEmpty)
        ? nestedProduct.name.trim()
        : null;

    final parsedQuantity = MoneyHelper.parseNonNegativeMinor(
      json[PaymentKeys.quantity],
    );
    final parsedIntervalCount = MoneyHelper.parseNonNegativeMinor(
      json[PaymentKeys.intervalCount],
    );

    return SubscriptionModel(
      id: json[ApiKeys.id]?.toString() ?? '',
      status: status,
      productId: json[PaymentKeys.productId]?.toString() ?? '',
      provider: json[PaymentKeys.provider]?.toString(),
      providerLabel: json[PaymentKeys.providerLabel]?.toString(),
      providerSubscriptionId: subId.isNotEmpty ? subId : null,
      providerPriceId: priceId.isNotEmpty ? priceId : null,
      currency: MoneyHelper.normalizeCurrency(
        json[PaymentKeys.currency]?.toString() ?? PaymentCurrencies.usd,
      ),
      unitAmount: MoneyHelper.parseNonNegativeMinor(json[PaymentKeys.unitAmount]),
      quantity: parsedQuantity > 0 ? parsedQuantity : 1,
      interval: json[PaymentKeys.interval]?.toString() ?? '',
      intervalCount: parsedIntervalCount > 0 ? parsedIntervalCount : 1,
      currentPeriodStart: json[PaymentKeys.currentPeriodStart]?.toString(),
      currentPeriodEnd: json[PaymentKeys.currentPeriodEnd]?.toString(),
      startedAt: json[PaymentKeys.startedAt]?.toString(),
      endedAt: endedAt,
      canceledAt: canceledAt,
      active: active,
      canceled:
          json[PaymentKeys.canceled] == true ||
          status == SubscriptionStatuses.canceled,
      scheduledForCancellation: scheduled,
      productName: resolvedProductName,
      product: nestedProduct,
      price: json[PaymentKeys.price]?.toString(),
      periodLabel: json[PaymentKeys.periodLabel]?.toString(),
    );
  }

  String get formattedPrice {
    final raw = price?.trim();
    if (raw != null && raw.isNotEmpty) return raw;
    if (unitAmount <= 0) return '';
    return MoneyHelper.format(unitAmount, currency);
  }

  bool get isActive => active;
  bool get isCanceled => canceled;
  bool get isScheduledForCancellation => scheduledForCancellation;
  bool get isStripe =>
      provider == null ||
      provider!.isEmpty ||
      provider == PaymentProviders.stripe;
  bool get isAppStore => provider == PaymentProviders.appStore;
  bool get isGooglePlay => provider == PaymentProviders.googlePlay;
  bool get isInApp => isAppStore || isGooglePlay;
}
