import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/helpers/helpers.dart';

class PurchaseModel {
  final String id;
  final String? productId;
  final int unitAmount;
  final String currency;
  final bool paid;
  final String status;
  final String? productName;
  final String? createdAt;
  final String? provider;
  final String? providerLabel;
  final String? providerPaymentId;

  PurchaseModel({
    required this.id,
    this.productId,
    required this.unitAmount,
    required this.currency,
    required this.paid,
    required this.status,
    this.productName,
    this.createdAt,
    this.provider,
    this.providerLabel,
    this.providerPaymentId,
  });

  String get formattedAmount => MoneyHelper.format(unitAmount, currency);

  factory PurchaseModel.fromJson(Map<String, dynamic> json) {
    return PurchaseModel(
      id: json[ApiKeys.id]?.toString() ?? '',
      productId: json[PaymentKeys.productId]?.toString(),
      unitAmount: MoneyHelper.parseNonNegativeMinor(json[PaymentKeys.unitAmount]),
      currency: MoneyHelper.normalizeCurrency(
        json[PaymentKeys.currency]?.toString() ?? PaymentCurrencies.usd,
      ),
      paid:
          json[PaymentKeys.paid] == true ||
          json[PaymentKeys.status] == 'succeeded',
      status: json[PaymentKeys.status]?.toString() ?? '',
      productName: json[PaymentKeys.productName]?.toString(),
      createdAt: json[PaymentKeys.createdAt]?.toString(),
      provider: json[PaymentKeys.provider]?.toString(),
      providerLabel: json[PaymentKeys.providerLabel]?.toString(),
      providerPaymentId: json[PaymentKeys.providerPaymentId]?.toString(),
    );
  }
}
