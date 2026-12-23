import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/helpers/helpers.dart';

import '../controllers/payment.controller.dart';
import '../models/models.dart';

class CheckoutBottomSheet extends StatefulWidget {
  final ProductModel product;

  const CheckoutBottomSheet({super.key, required this.product});

  static Future<void> show(BuildContext context, ProductModel product) {
    final controller = Get.find<PaymentController>();
    controller.removeCoupon();

    return Get.bottomSheet<void>(
      CheckoutBottomSheet(product: product),
      isScrollControlled: true,
      backgroundColor: Design.colors.transparent,
    );
  }

  @override
  State<CheckoutBottomSheet> createState() => _CheckoutBottomSheetState();
}

class _CheckoutBottomSheetState extends State<CheckoutBottomSheet> {
  late final TextEditingController _codeController;
  late final PaymentController _controller;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController();
    _controller = Get.find<PaymentController>();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  bool _canUseExternalCheckout(ProductModel product) {
    if (PaymentConfig.isPlatformIapOnly) return false;
    return true;
  }

  bool _isInAppSelected(ProductModel product) {
    if (product.isFree) return false;
    return PaymentConfig.isPlatformIapOnly;
  }

  String _formatAmount(int amountMinor, String currency) {
    if (amountMinor <= 0) return AppLocales.payment.free.tr;
    return MoneyHelper.format(amountMinor, currency);
  }

  void _submitExternalCheckout(ProductModel product, String? couponCode) {
    if (_isSubmitting || _controller.isStartingCheckout.value) return;
    _isSubmitting = true;
    Get.back();
    unawaited(_controller.startCheckout(product.id, couponCode: couponCode));
  }

  void _submitInAppPurchase(ProductModel product) {
    if (_isSubmitting || _controller.isPurchasingInApp) return;
    _isSubmitting = true;
    Get.back();
    unawaited(_controller.buyWithInApp(product));
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;

    return AppBottomSheet(
      avoidKeyboard: true,
      maxHeightFraction: 0.90,
      padding: EdgeInsets.fromLTRB(
        Design.spacing.lg,
        Design.spacing.sm,
        Design.spacing.lg,
        Design.spacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    product.name,
                    style: context.typo.headline2.copyWith(
                      color: context.colors.textPrimary,
                    ),
                  ),
                ),
                AppButton(
                  type: EButtonType.icon,
                  icon: Design.icons.close,
                  color: context.colors.textSecondary,
                  onPressed: () => Get.back(),
                ),
              ],
            ),
            if (product.description.isNotEmpty) ...[
              SizedBox(height: Design.spacing.xs),
              Text(
                product.description,
                style: context.typo.bodySmall.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ],
            SizedBox(height: Design.spacing.lg),

            // Coupon Code Box (hidden for free products & native App Store / Google Play checkout)
            Obx(() {
              if (product.isFree ||
                  PaymentConfig.isPlatformIapOnly ||
                  _isInAppSelected(product)) {
                return const SizedBox.shrink();
              }

              final applied = _controller.appliedCoupon.value;
              final isLoading = _controller.isValidatingCoupon.value;
              final errorMsg = _controller.couponError.value;
              final cooldownLeft = _controller.couponCooldownSecondsLeft.value;
              final isCooldown = cooldownLeft > 0;
              final isButtonDisabled = isLoading || isCooldown;

              if (applied != null && applied.valid) {
                return Padding(
                  padding: EdgeInsets.only(bottom: Design.spacing.lg),
                  child: Container(
                    padding: EdgeInsets.all(Design.spacing.md),
                    decoration: BoxDecoration(
                      color: Design.colors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(
                        Design.spacing.radiusMedium,
                      ),
                      border: Border.all(
                        color: Design.colors.success.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Design.icons.coupon,
                          color: Design.colors.success,
                          size: 20,
                        ),
                        SizedBox(width: Design.spacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                applied.code.isNotEmpty
                                    ? applied.code
                                    : AppLocales.payment.promoCode.tr,
                                style: context.typo.bodyMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Design.colors.success,
                                ),
                              ),
                              Text(
                                AppLocales.payment.discountApplied.trParams({
                                  'discount': applied.isPercentage
                                      ? '${applied.amount}%'
                                      : _formatAmount(
                                          applied.discountAmount,
                                          applied.currency,
                                        ),
                                }),
                                style: context.typo.caption.copyWith(
                                  color: context.colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        AppButton(
                          type: EButtonType.icon,
                          icon: Design.icons.close,
                          color: context.colors.textSecondary,
                          onPressed: () {
                            _controller.removeCoupon();
                            _codeController.clear();
                          },
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Padding(
                padding: EdgeInsets.only(bottom: Design.spacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: AppInputField(
                            controller: _codeController,
                            hint: AppLocales.payment.promoCodeHint.tr,
                            prefixIcon: Icon(
                              Design.icons.coupon,
                              color: context.colors.textSecondary,
                              size: 20,
                            ),
                            textCapitalization: TextCapitalization.characters,
                            onSubmitted: () {
                              if (!isButtonDisabled &&
                                  _codeController.text.trim().isNotEmpty) {
                                _controller.applyCoupon(
                                  _codeController.text,
                                  product.id,
                                );
                              }
                            },
                          ),
                        ),
                        SizedBox(width: Design.spacing.sm),
                        AppButton(
                          text: isLoading
                              ? AppLocales.common.loading.tr
                              : isCooldown
                              ? '${cooldownLeft}s'
                              : AppLocales.payment.apply.tr,
                          type: EButtonType.secondary,
                          onPressed: isButtonDisabled
                              ? null
                              : () {
                                  if (_codeController.text.trim().isNotEmpty) {
                                    _controller.applyCoupon(
                                      _codeController.text,
                                      product.id,
                                    );
                                  }
                                },
                        ),
                      ],
                    ),
                    if (errorMsg.isNotEmpty) ...[
                      SizedBox(height: Design.spacing.xs),
                      Text(
                        errorMsg,
                        style: context.typo.caption.copyWith(
                          color: Design.colors.error,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),

            // Order Summary
            Container(
              padding: EdgeInsets.all(Design.spacing.md),
              decoration: BoxDecoration(
                color: context.colors.surface.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(
                  Design.spacing.radiusMedium,
                ),
              ),
              child: Obx(() {
                final isInApp = _isInAppSelected(product);
                final applied = isInApp ? null : _controller.appliedCoupon.value;
                final originalAmount =
                    applied?.originalAmount ?? product.unitAmount;
                final finalAmount = applied?.finalAmount ?? product.unitAmount;
                final discountAmount = applied?.discountAmount ?? 0;
                final currency = applied?.currency ?? product.currency;
                final storePrice = _controller.displayPriceFor(product);
                final subtotalLabel = isInApp
                    ? storePrice
                    : _formatAmount(originalAmount, currency);
                final totalLabel = finalAmount <= 0
                    ? AppLocales.payment.free.tr
                    : isInApp
                    ? storePrice
                    : _formatAmount(finalAmount, currency);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      AppLocales.payment.orderSummary.tr,
                      style: context.typo.bodySmall.copyWith(
                        fontWeight: FontWeight.bold,
                        color: context.colors.textPrimary,
                      ),
                    ),
                    SizedBox(height: Design.spacing.sm),

                    // Subtotal
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            product.name,
                            style: context.typo.bodySmall.copyWith(
                              color: context.colors.textSecondary,
                            ),
                          ),
                        ),
                        SizedBox(width: Design.spacing.sm),
                        Text(
                          subtotalLabel,
                          style: context.typo.bodySmall.copyWith(
                            color: context.colors.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            decoration: discountAmount > 0
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ],
                    ),

                    // Discount (if any)
                    if (discountAmount > 0) ...[
                      SizedBox(height: Design.spacing.xs),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppLocales.payment.discount.tr,
                            style: context.typo.bodySmall.copyWith(
                              color: Design.colors.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '-${_formatAmount(discountAmount, currency)}',
                            style: context.typo.bodySmall.copyWith(
                              color: Design.colors.success,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],

                    Divider(
                      height: Design.spacing.lg,
                      color: context.colors.divider,
                    ),

                    // Total Due
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppLocales.payment.totalDue.tr,
                          style: context.typo.bodyMedium.copyWith(
                            fontWeight: FontWeight.bold,
                            color: context.colors.textPrimary,
                          ),
                        ),
                        Text(
                          totalLabel,
                          style: context.typo.headline3.copyWith(
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: finalAmount <= 0
                                ? Design.colors.success
                                : context.colors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }),
            ),

            SizedBox(height: Design.spacing.xl),

            // Checkout Button
            Obx(() {
              final canUseExternal = _canUseExternalCheckout(product);
              final isInApp = _isInAppSelected(product);
              final applied = isInApp ? null : _controller.appliedCoupon.value;
              final isStartingCheckout = _controller.isStartingCheckout.value;
              final isPurchasingInApp = _controller.isPurchasingInApp;
              final isBusy =
                  _isSubmitting || isStartingCheckout || isPurchasingInApp;
              final isDirectFreeGrant =
                  product.isFree ||
                  (!product.recurring && applied != null && applied.isFree);

              if (isDirectFreeGrant) {
                return AppButton(
                  text: AppLocales.payment.claimFreeAccess.tr,
                  type: EButtonType.primary,
                  isExpanded: true,
                  onPressed: isBusy
                      ? null
                      : () => _submitExternalCheckout(product, applied?.code),
                );
              }

              final storeButtonLabel = PaymentConfig.isIos
                  ? AppLocales.payment.iap.payWithAppStore.tr
                  : AppLocales.payment.iap.payWithGooglePlay.tr;

              if (isInApp || !canUseExternal) {
                return AppButton(
                  text: storeButtonLabel,
                  type: EButtonType.primary,
                  isExpanded: true,
                  onPressed: isBusy ? null : () => _submitInAppPurchase(product),
                );
              }

              return AppButton(
                text: AppLocales.payment.proceedToCheckout.tr,
                type: EButtonType.primary,
                isExpanded: true,
                onPressed: isBusy
                    ? null
                    : () => _submitExternalCheckout(product, applied?.code),
              );
            }),
          ],
        ),
      ),
    );
  }
}
