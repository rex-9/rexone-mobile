// lib/modules/payment/pages/checkout_webview.page.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../payment.dart';

/// Fallback in-app WebView for Stripe checkout when the system in-app browser
/// cannot be opened. Forces the light theme so the Stripe-hosted page
/// doesn't clash with a dark app theme and disables outer unfocus gestures so
/// WebView form taps and scrolling are never interrupted.
class CheckoutWebViewPage extends GetView<CheckoutController> {
  const CheckoutWebViewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Design.theme.light,
      child: Builder(
        builder: (themeContext) {
          final colors = themeContext.colors;

          return AppPage(
            title: AppLocales.payment.checkout.tr,
            showBackButton: false,
            dismissKeyboardOnTap: false,
            padding: EdgeInsets.zero,
            backgroundColor: colors.background,
            actions: [
              AppButton(
                type: EButtonType.icon,
                icon: Design.icons.close,
                onPressed: Get.back,
              ),
            ],
            child: SafeArea(
              top: false,
              bottom: true,
              child: Obx(() {
                final errorText = controller.loadError.value;
                return Stack(
                  children: [
                    WebViewWidget(controller: controller.webController),
                    if (errorText.isNotEmpty)
                      Container(
                        color: colors.background,
                        padding: EdgeInsets.all(Design.spacing.xl),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Design.icons.error,
                              size: 40,
                              color: Design.colors.error,
                            ),
                            SizedBox(height: Design.spacing.md),
                            Text(
                              AppLocales.payment.checkoutFailed.trParams({
                                'error': errorText,
                              }),
                              style: themeContext.typo.bodyMedium.copyWith(
                                color: colors.textPrimary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            SizedBox(height: Design.spacing.lg),
                            AppButton(
                              text: AppLocales.payment.retryCheckout.tr,
                              type: EButtonType.primary,
                              isExpanded: true,
                              onPressed: controller.retry,
                            ),
                            SizedBox(height: Design.spacing.sm),
                            AppButton(
                              text: AppLocales.payment.openInBrowser.tr,
                              type: EButtonType.secondary,
                              isExpanded: true,
                              onPressed: controller.openInBrowser,
                            ),
                          ],
                        ),
                      ),
                    if (controller.isLoading.value && errorText.isEmpty)
                      const IgnorePointer(child: Center(child: AppLoading())),
                  ],
                );
              }),
            ),
          );
        },
      ),
    );
  }
}
