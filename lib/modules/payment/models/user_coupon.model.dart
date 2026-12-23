import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/helpers/helpers.dart';

class UserCouponModel {
  final String id;
  final String couponId;
  final String userId;
  final String productId;
  final String paymentId;
  final String paymentType;
  final int discountAmount;
  final int originalAmount;
  final int finalAmount;
  final String currency;
  final String? couponCode;
  final String? couponTitle;
  final String? userEmail;
  final String? productName;
  final String? createdAt;

  UserCouponModel({
    required this.id,
    required this.couponId,
    required this.userId,
    required this.productId,
    required this.paymentId,
    required this.paymentType,
    required this.discountAmount,
    required this.originalAmount,
    required this.finalAmount,
    required this.currency,
    this.couponCode,
    this.couponTitle,
    this.userEmail,
    this.productName,
    this.createdAt,
  });

  factory UserCouponModel.fromJson(Map<String, dynamic> json) {
    return UserCouponModel(
      id: json[ApiKeys.id]?.toString() ?? '',
      couponId: json[PaymentKeys.couponId]?.toString() ?? '',
      userId: json[PaymentKeys.userId]?.toString() ?? '',
      productId: json[PaymentKeys.productId]?.toString() ?? '',
      paymentId: json[PaymentKeys.paymentId]?.toString() ?? '',
      paymentType: json[PaymentKeys.paymentType]?.toString() ?? PaymentTypes.purchase,
      discountAmount: MoneyHelper.parseNonNegativeMinor(
        json[PaymentKeys.discountAmount],
      ),
      originalAmount: MoneyHelper.parseNonNegativeMinor(
        json[PaymentKeys.originalAmount],
      ),
      finalAmount: MoneyHelper.parseNonNegativeMinor(
        json[PaymentKeys.finalAmount],
      ),
      currency: MoneyHelper.normalizeCurrency(
        json[PaymentKeys.currency]?.toString() ?? PaymentCurrencies.usd,
      ),
      couponCode: json[PaymentKeys.couponCode]?.toString(),
      couponTitle: json[PaymentKeys.couponTitle]?.toString(),
      userEmail: json[PaymentKeys.userEmail]?.toString(),
      productName: json[PaymentKeys.productName]?.toString(),
      createdAt: json[PaymentKeys.createdAt]?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    ApiKeys.id: id,
    PaymentKeys.couponId: couponId,
    PaymentKeys.userId: userId,
    PaymentKeys.productId: productId,
    PaymentKeys.paymentId: paymentId,
    PaymentKeys.paymentType: paymentType,
    PaymentKeys.discountAmount: discountAmount,
    PaymentKeys.originalAmount: originalAmount,
    PaymentKeys.finalAmount: finalAmount,
    PaymentKeys.currency: currency,
    PaymentKeys.couponCode: couponCode,
    PaymentKeys.couponTitle: couponTitle,
    PaymentKeys.userEmail: userEmail,
    PaymentKeys.productName: productName,
    PaymentKeys.createdAt: createdAt,
  };
}
