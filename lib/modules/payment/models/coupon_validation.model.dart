import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/helpers/helpers.dart';
import 'coupon.model.dart';

class CouponValidationModel {
  final bool valid;
  final int discountAmount;
  final int finalAmount;
  final int originalAmount;
  final String currency;
  final CouponModel? coupon;
  final int? remainingAttempts;
  final int? cooldownRemaining;

  const CouponValidationModel({
    required this.valid,
    required this.discountAmount,
    required this.finalAmount,
    required this.originalAmount,
    required this.currency,
    this.coupon,
    this.remainingAttempts,
    this.cooldownRemaining,
  });

  bool get isFree => finalAmount <= 0;
  String get code => coupon?.code ?? '';
  bool get isPercentage => coupon?.isPercentage ?? false;
  int get amount => coupon?.amount ?? 0;
  String get formattedOriginalAmount =>
      MoneyHelper.format(originalAmount, currency);
  String get formattedDiscountAmount =>
      MoneyHelper.format(discountAmount, currency);
  String get formattedFinalAmount => MoneyHelper.format(finalAmount, currency);

  factory CouponValidationModel.fromJson(Map<String, dynamic> json) {
    final rawRemaining = json[PaymentKeys.remainingAttempts];
    final rawCooldown = json[PaymentKeys.cooldownRemaining];

    return CouponValidationModel(
      valid: json[PaymentKeys.valid] == true,
      discountAmount: MoneyHelper.parseNonNegativeMinor(
        json[PaymentKeys.discountAmount],
      ),
      finalAmount: MoneyHelper.parseNonNegativeMinor(
        json[PaymentKeys.finalAmount],
      ),
      originalAmount: MoneyHelper.parseNonNegativeMinor(
        json[PaymentKeys.originalAmount],
      ),
      currency: MoneyHelper.normalizeCurrency(
        json[PaymentKeys.currency]?.toString() ?? PaymentCurrencies.usd,
      ),
      coupon: json[PaymentKeys.coupon] is Map
          ? CouponModel.fromJson(
              Map<String, dynamic>.from(json[PaymentKeys.coupon] as Map),
            )
          : null,
      remainingAttempts: rawRemaining == null
          ? null
          : MoneyHelper.parseNonNegativeMinor(rawRemaining),
      cooldownRemaining: rawCooldown == null
          ? null
          : MoneyHelper.parseNonNegativeMinor(rawCooldown),
    );
  }

  Map<String, dynamic> toJson() => {
    PaymentKeys.valid: valid,
    PaymentKeys.discountAmount: discountAmount,
    PaymentKeys.finalAmount: finalAmount,
    PaymentKeys.originalAmount: originalAmount,
    PaymentKeys.currency: currency,
    if (coupon != null) PaymentKeys.coupon: coupon!.toJson(),
    if (remainingAttempts != null)
      PaymentKeys.remainingAttempts: remainingAttempts,
    if (cooldownRemaining != null)
      PaymentKeys.cooldownRemaining: cooldownRemaining,
  };
}
