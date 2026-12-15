import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/routes/routes.dart';
import 'package:rexone_mobile/services/analytics.service.dart';

import 'package:rexone_mobile/controllers/pagy.mixin.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/modules/auth/auth.dart';
import '../payment.dart';

class PaymentController extends GetxController
    with PagyControllerMixin<ProductModel>, WidgetsBindingObserver {
  late final PaymentService _payment;
  AnalyticsService? _analytics;
  final Set<String> _viewedProductIds = <String>{};
  final Set<String> _handledSessionIds = <String>{};
  String? _pendingStripeSessionId;
  DateTime? _lastSocketSuccessAt;

  @visibleForTesting
  Future<bool> Function(Uri url)? launchCheckoutUrl;

  @visibleForTesting
  Future<void> Function()? closeCheckoutBrowser;

  /// Aliases [items] from [PagyControllerMixin] for full backward compatibility.
  RxList<ProductModel> get products => items;
  final RxList<SubscriptionModel> subscriptions = <SubscriptionModel>[].obs;
  final RxList<PurchaseModel> purchases = <PurchaseModel>[].obs;
  final RxList<AccessModel> accesses = <AccessModel>[].obs;

  // Filter Chip Constants
  static const filterAll = 'all';
  static const filterSubscription = 'subscription';
  static const filterOneTime = 'one_time';

  String get selectedFilterId {
    final recurring = activeFilters[PaymentKeys.recurring] as bool?;
    if (recurring == true) return filterSubscription;
    if (recurring == false) return filterOneTime;
    return filterAll;
  }

  void selectFilterId(String id) {
    switch (id) {
      case filterSubscription:
        setFilter(PaymentKeys.recurring, true);
        break;
      case filterOneTime:
        setFilter(PaymentKeys.recurring, false);
        break;
      case filterAll:
      default:
        setFilter(PaymentKeys.recurring, null);
        break;
    }
  }

  // Coupon state
  final Rx<CouponValidationModel?> appliedCoupon = Rx<CouponValidationModel?>(null);
  final RxBool isValidatingCoupon = false.obs;
  final RxString couponError = ''.obs;
  final RxInt couponCooldownSecondsLeft = 0.obs;
  Timer? _couponCooldownTimer;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _payment = Get.find<PaymentService>();
    _analytics = Get.isRegistered<AnalyticsService>()
        ? Get.find<AnalyticsService>()
        : null;
  }

  @override
  void onReady() {
    super.onReady();
    fetchData();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _couponCooldownTimer?.cancel();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _pendingStripeSessionId != null &&
        _pendingStripeSessionId!.isNotEmpty) {
      unawaited(handleCheckoutReturn(sessionId: _pendingStripeSessionId));
    }
  }

  // ============================================================
  // SOCKET EVENT HANDLER (called by SocketController)
  // ============================================================

  /// Called by [SocketController] for every inbound notification event.
  ///
  /// Payment success/failure: dismiss the checkout WebView (if open) so the
  /// user lands back on the payment page; then refresh data.
  /// The success snackbar is shown globally by [SocketController].
  ///
  /// Subscription cancel/resume: just refresh data so the card updates.
  Future<void> onSocketEvent(EWsEventType eventType, String? message) async {
    switch (eventType) {
      case EWsEventType.paymentSuccess:
      case EWsEventType.subscriptionCreated:
      case EWsEventType.subscriptionUpdated:
      case EWsEventType.paymentIntentSucceeded:
        _lastSocketSuccessAt = DateTime.now();
        if (_pendingStripeSessionId != null &&
            _pendingStripeSessionId!.isNotEmpty) {
          _handledSessionIds.add(_pendingStripeSessionId!);
          _pendingStripeSessionId = null;
        }
        unawaited(_closeBrowserSafely());
        // Pop the checkout WebView back to the payment page on completion.
        if (Get.currentRoute == AppRoutes.checkout) {
          Get.until((route) => route.settings.name != AppRoutes.checkout);
        }
        if (Get.isRegistered<AuthController>()) {
          unawaited(Get.find<AuthController>().getCurrentUser());
        }
        await fetchData();
        break;
      case EWsEventType.paymentFailed:
      case EWsEventType.paymentIntentPaymentFailed:
        // Keep Stripe Hosted Checkout open so the user can read the decline
        // reason and retry with another card without freezing.
        if (Get.isRegistered<AuthController>()) {
          unawaited(Get.find<AuthController>().getCurrentUser());
        }
        await fetchData();
        break;
      case EWsEventType.subscriptionCanceled:
      case EWsEventType.subscriptionResumed:
        if (Get.isRegistered<AuthController>()) {
          unawaited(Get.find<AuthController>().getCurrentUser());
        }
        await fetchData();
        break;
      default:
        break;
    }
  }

  // ============================================================
  // DATA FETCHING & PAGY PAGINATION
  // ============================================================

  @override
  Future<PaginatedResponse<ProductModel>> fetchPage({
    required int page,
    required int limit,
    String? search,
    Map<String, dynamic>? filters,
  }) async {
    final recurring = filters?[PaymentKeys.recurring] as bool?;
    var res = await _payment.getProducts(
      page: page,
      limit: limit,
      search: search,
      recurring: recurring,
      showLoading: false,
    );

    if (!res.success && items.isEmpty && page == 1) {
      debugPrint(
        '💳 [PaymentController] getProducts failed (${res.statusCode}), retrying in 400ms...',
      );
      await Future.delayed(const Duration(milliseconds: 400));
      res = await _payment.getProducts(
        page: page,
        limit: limit,
        search: search,
        recurring: recurring,
        showLoading: false,
      );
    }

    debugPrint(
      '💳 [PaymentController] getProducts success=${res.success} (status ${res.statusCode}), count=${res.records.length}',
    );

    if (res.success) {
      for (final product in res.records) {
        if (_viewedProductIds.add(product.id)) {
          _analytics?.logViewProduct(
            productId: product.id,
            productName: product.name,
          );
        }
      }
    }

    return res;
  }

  Future<void> fetchData() async {
    try {
      await Future.wait([
        refreshList(),
        _payment.getSubscriptions(showLoading: false).then((res) {
          if (res.success) {
            subscriptions.assignAll(res.records);
          }
        }),
        _payment.getPurchases(showLoading: false).then((res) {
          if (res.success) {
            purchases.assignAll(res.records);
          }
        }),
        _payment.getActiveAccesses(showLoading: false).then((res) {
          if (res.success) {
            accesses.assignAll(res.records);
          }
        }),
      ]);
    } catch (e, stk) {
      debugPrint(
        '💳 [PaymentController] Failed to fetch payment data: $e\n$stk',
      );
    }
  }

  // ============================================================
  // ACTIONS
  // ============================================================

  InAppPurchaseService? get _iap => Get.isRegistered<InAppPurchaseService>()
      ? Get.find<InAppPurchaseService>()
      : null;

  Future<bool> buyWithInApp(ProductModel product, {String? couponCode}) async {
    if (_iap == null) {
      AppSnackbar.error(AppLocales.payment.iap.serviceUnavailable.tr);
      return false;
    }
    return await _iap!.buyProduct(product, couponCode: couponCode);
  }

  Future<void> restorePurchases() async {
    if (_iap == null) {
      AppSnackbar.error(AppLocales.payment.iap.serviceUnavailable.tr);
      return;
    }
    await _iap!.restorePurchases();
  }

  Future<void> _closeBrowserSafely() async {
    try {
      final closeFn = closeCheckoutBrowser;
      if (closeFn != null) {
        await closeFn();
      } else {
        await closeInAppWebView();
      }
    } catch (_) {}
  }

  Future<bool> _launchStripeBrowser(Uri uri) async {
    try {
      final launcher = launchCheckoutUrl;
      if (launcher != null) {
        return await launcher(uri);
      }
      return await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    } catch (_) {
      return false;
    }
  }

  Future<void> handleCheckoutReturn({String? status, String? sessionId}) async {
    final normalizedStatus = status?.trim().toLowerCase();
    if (normalizedStatus == 'cancel') {
      _pendingStripeSessionId = null;
      AppSnackbar.info(AppLocales.payment.cancelDesc.tr);
      return;
    }

    final cleanSessionId = sessionId?.trim();
    final effectiveSessionId =
        (cleanSessionId != null && cleanSessionId.isNotEmpty)
        ? cleanSessionId
        : _pendingStripeSessionId;

    if (effectiveSessionId == null || effectiveSessionId.isEmpty) {
      await fetchData();
      return;
    }

    if (_pendingStripeSessionId == effectiveSessionId) {
      _pendingStripeSessionId = null;
    }
    if (_handledSessionIds.contains(effectiveSessionId)) {
      await fetchData();
      return;
    }

    final res = await _payment.getSessionStatus(effectiveSessionId);
    final sessionStatus = res.data?[PaymentKeys.status]?.toString().toLowerCase();
    final paymentStatus = res.data?['payment_status']?.toString().toLowerCase();
    final isCompleted =
        res.success &&
        (sessionStatus == 'complete' ||
            paymentStatus == 'paid' ||
            paymentStatus == 'no_payment_required');

    if (isCompleted) {
      _handledSessionIds.add(effectiveSessionId);
      if (Get.isRegistered<AuthController>()) {
        unawaited(Get.find<AuthController>().getCurrentUser());
      }
      await fetchData();
      final socketRecentlyNotified =
          _lastSocketSuccessAt != null &&
          DateTime.now().difference(_lastSocketSuccessAt!).inSeconds < 5;
      if (!socketRecentlyNotified) {
        AppSnackbar.success(AppLocales.payment.successDesc.tr);
      }
      return;
    }

    await fetchData();
  }

  Future<void> startCheckout(String productId, {String? couponCode}) async {
    try {
      final effectiveCode = couponCode ?? appliedCoupon.value?.code;

      final response = await _payment.createCheckout(
        CreateCheckoutRequest(
          productId: productId,
          couponCode: effectiveCode,
        ),
      );
      if (response.success && response.data != null) {
        final isFreeAccessGranted =
            response.data![PaymentKeys.freeAccessGranted] == true;

        if (isFreeAccessGranted) {
          removeCoupon();
          AppSnackbar.success(AppLocales.payment.accessGranted.tr);
          if (Get.isRegistered<AuthController>()) {
            unawaited(Get.find<AuthController>().getCurrentUser());
          }
          await fetchData();
          return;
        }

        final checkoutUrl = response.data![PaymentKeys.checkoutUrl]?.toString();
        final sessionId = response.data![PaymentKeys.sessionId]?.toString();

        if (checkoutUrl != null && checkoutUrl.isNotEmpty) {
          removeCoupon();
          _pendingStripeSessionId =
              (sessionId != null && sessionId.isNotEmpty) ? sessionId : null;
          final checkoutUri = Uri.tryParse(checkoutUrl);
          if (checkoutUri != null) {
            final launched = await _launchStripeBrowser(checkoutUri);
            if (launched) return;
          }
          AppRoutes.toCheckout(url: checkoutUrl, sessionId: sessionId);
        } else {
          AppSnackbar.error(
            response.error ?? AppLocales.payment.invalidCheckout.tr,
          );
        }
      } else {
        AppSnackbar.error(response.error ?? response.message);
      }
    } catch (e) {
      AppSnackbar.error(
        AppLocales.payment.checkoutFailed.trParams({'error': e.toString()}),
      );
    }
  }

  Future<bool> applyCoupon(String code, String productId) async {
    if (couponCooldownSecondsLeft.value > 0) return false;

    final cleanCode = code.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (cleanCode.isEmpty) {
      couponError.value = 'Please enter a coupon code';
      return false;
    }
    if (cleanCode.length < 6) {
      couponError.value = 'Coupon code must be at least 6 alphanumeric characters';
      return false;
    }

    isValidatingCoupon.value = true;
    couponError.value = '';

    try {
      final res = await _payment.validateCoupon(cleanCode, productId);
      isValidatingCoupon.value = false;

      if (res.success && res.data != null && res.data!.valid) {
        appliedCoupon.value = res.data;
        couponError.value = '';
        _stopCouponCooldown();
        return true;
      } else {
        appliedCoupon.value = null;
        couponError.value = res.error ?? res.message;
        final cooldown = res.meta?[PaymentKeys.cooldownRemaining] as int? ?? 0;
        if (cooldown > 0) {
          _startCouponCooldown(cooldown);
        }
        return false;
      }
    } catch (e) {
      isValidatingCoupon.value = false;
      appliedCoupon.value = null;
      couponError.value = AppLocales.payment.couponValidationFailed.trParams({
        'error': e.toString(),
      });
      return false;
    }
  }

  void _startCouponCooldown(int seconds) {
    _couponCooldownTimer?.cancel();
    couponCooldownSecondsLeft.value = seconds;
    _couponCooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (couponCooldownSecondsLeft.value <= 1) {
        _stopCouponCooldown();
      } else {
        couponCooldownSecondsLeft.value--;
      }
    });
  }

  void _stopCouponCooldown() {
    _couponCooldownTimer?.cancel();
    _couponCooldownTimer = null;
    couponCooldownSecondsLeft.value = 0;
  }

  void removeCoupon() {
    appliedCoupon.value = null;
    couponError.value = '';
  }

  Future<void> cancelSubscription(String subscriptionId) async {
    try {
      final res = await _payment.cancelSubscription(subscriptionId);
      if (res.success) {
        AppSnackbar.info(res.message);
        await fetchData();
      } else {
        AppSnackbar.error(res.error ?? res.message);
      }
    } catch (e) {
      AppSnackbar.error(AppLocales.payment.cancelFailed.tr);
    }
  }

  Future<void> resumeSubscription(String subscriptionId) async {
    try {
      final res = await _payment.resumeSubscription(subscriptionId);
      if (res.success) {
        AppSnackbar.success(res.message);
        await fetchData();
      } else {
        AppSnackbar.error(res.error ?? res.message);
      }
    } catch (e) {
      AppSnackbar.error(AppLocales.payment.resumeFailed.tr);
    }
  }

  // ============================================================
  // HELPERS
  // ============================================================

  bool hasActiveAccess(String productId) {
    if (Get.isRegistered<AuthController>()) {
      if (Get.find<AuthController>().hasAccess(productId)) {
        return true;
      }
    }
    return accesses.any((a) => a.productId == productId && a.isCurrentlyActive);
  }

  SubscriptionModel? getActiveSubscription(String productId) {
    try {
      return subscriptions.firstWhere(
        (s) =>
            s.productId == productId &&
            s.active &&
            !s.scheduledForCancellation &&
            s.canceledAt == null &&
            s.endedAt == null,
      );
    } catch (_) {
      return null;
    }
  }

  SubscriptionModel? getCanceledSubscription(String productId) {
    try {
      return subscriptions.firstWhere(
        (s) =>
            s.productId == productId &&
            (s.scheduledForCancellation || s.canceledAt != null) &&
            s.endedAt == null &&
            s.status != 'canceled',
      );
    } catch (_) {
      return null;
    }
  }

  SubscriptionModel? getFullyCanceledSubscription(String productId) {
    try {
      return subscriptions.firstWhere(
        (s) =>
            s.productId == productId &&
            (s.status == 'canceled' || s.endedAt != null),
      );
    } catch (_) {
      return null;
    }
  }

  int getPurchaseCount(String productId) {
    return purchases.where((t) => t.productId == productId && t.paid).length;
  }
}
