import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/helpers/network.helper.dart';
import 'package:rexone_mobile/routes/routes.dart';
import 'package:rexone_mobile/services/analytics.service.dart';

import 'package:rexone_mobile/controllers/pagy.mixin.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/modules/auth/auth.dart';
import 'package:rexone_mobile/modules/setting/setting.dart';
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
  Future<bool> Function(Uri url)? launchExternalUrl;

  @visibleForTesting
  Future<void> Function()? closeCheckoutBrowser;

  /// Aliases [items] from [PagyControllerMixin] for full backward compatibility.
  RxList<ProductModel> get products => items;
  final RxList<SubscriptionModel> subscriptions = <SubscriptionModel>[].obs;
  final RxList<PurchaseModel> purchases = <PurchaseModel>[].obs;
  final RxList<AccessModel> accesses = <AccessModel>[].obs;
  final RxMap<String, ProductDetails> storeProductDetails =
      <String, ProductDetails>{}.obs;
  final RxBool storeCatalogLoaded = false.obs;
  final RxBool isStartingCheckout = false.obs;
  final RxSet<String> mutatingSubscriptionIds = <String>{}.obs;

  /// Provider filter sent to `GET /v1/payment/products?provider=...` based on
  /// device platform and Core public runtime IAP flags.
  String get activeProviderFilter {
    if (PaymentConfig.isIos && PaymentConfig.iapIosEnabled) {
      return PaymentProviders.appStore;
    }
    if (PaymentConfig.isAndroid && PaymentConfig.iapAndroidEnabled) {
      return PaymentProviders.googlePlay;
    }
    return PaymentProviders.stripe;
  }

  /// Whether this device currently operates in strictly native IAP-only mode.
  bool get isStrictlyInAppOnly => PaymentConfig.isPlatformIapOnly;

  /// Products visible on [PaymentPage]. When operating strictly IAP-only and
  /// StoreKit / Play Billing returned a valid catalog, unconfigured paid SKUs
  /// are filtered out so users never hit dead-end purchase buttons.
  List<ProductModel> get visibleProducts {
    if (!isStrictlyInAppOnly || !storeCatalogLoaded.value) {
      return products.toList();
    }
    return products.where((product) {
      if (product.isFree) return true;
      final sku = product.storeId;
      if (sku == null || sku.isEmpty) return false;
      return storeProductDetails.containsKey(sku);
    }).toList();
  }

  ProductDetails? getStoreProductDetails(ProductModel product) {
    if (!PaymentConfig.enableInAppPurchases) return null;
    final sku = product.storeId;
    if (sku == null || sku.isEmpty) return null;
    return storeProductDetails[sku];
  }

  /// Localized native store price when available; falls back to formatted catalog price.
  String displayPriceFor(ProductModel product) {
    if (product.isFree) return product.formattedPrice;
    final details = getStoreProductDetails(product);
    if (details != null && details.price.trim().isNotEmpty) {
      return details.price;
    }
    return product.formattedPrice;
  }

  bool get isRestoringPurchases => _iap?.isRestoring.value ?? false;
  bool get isPurchasingInApp => _iap?.isPurchasing.value ?? false;
  bool isMutatingSubscription(String subscriptionId) =>
      mutatingSubscriptionIds.contains(subscriptionId);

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
    final provider = activeProviderFilter;
    var res = await _payment.getProducts(
      page: page,
      limit: limit,
      search: search,
      recurring: recurring,
      provider: provider,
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
        provider: provider,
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
      await syncStoreProductDetails(res.records, replace: page == 1);
    }

    return res;
  }

  Future<void> syncStoreProductDetails(
    List<ProductModel> loadedProducts, {
    bool replace = false,
  }) async {
    if (!PaymentConfig.enableInAppPurchases || _iap == null) {
      if (replace) {
        storeProductDetails.clear();
        storeCatalogLoaded.value = false;
      }
      return;
    }

    final skus = loadedProducts
        .map((product) => product.storeId)
        .whereType<String>()
        .where((sku) => sku.isNotEmpty)
        .toSet();

    if (skus.isEmpty) {
      if (replace) {
        storeProductDetails.clear();
        storeCatalogLoaded.value = false;
      }
      return;
    }

    final details = await _iap!.queryStoreProducts(skus);
    if (details == null) {
      if (replace) {
        storeCatalogLoaded.value = false;
      }
      return;
    }

    if (replace) {
      storeProductDetails.assignAll(details);
    } else {
      storeProductDetails.addAll(details);
    }
    storeCatalogLoaded.value = storeProductDetails.isNotEmpty;
  }

  Future<void> fetchData() async {
    try {
      if (Get.isRegistered<SettingController>()) {
        await Get.find<SettingController>().refreshPublicSettings();
      }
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

  Future<bool> buyWithInApp(ProductModel product) async {
    if (_iap == null) {
      AppSnackbar.error(AppLocales.payment.iap.serviceUnavailable.tr);
      return false;
    }
    return await _iap!.buyProduct(product);
  }

  Future<void> restorePurchases() async {
    if (_iap == null) {
      AppSnackbar.error(AppLocales.payment.iap.serviceUnavailable.tr);
      return;
    }
    await _iap!.restorePurchases();
  }

  Future<bool> openStoreSubscriptionManagement(
    SubscriptionModel subscription,
  ) async {
    final targetUrl = subscription.isAppStore
        ? PaymentConfig.appleSubscriptionsUrl
        : PaymentConfig.googlePlaySubscriptionsUrl;
    final uri = Uri.parse(targetUrl);
    try {
      final launcher = launchExternalUrl;
      if (launcher != null) {
        return await launcher(uri);
      }
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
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
    if (isStartingCheckout.value) return;
    if (!requireOnline()) return;
    isStartingCheckout.value = true;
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
        AppLocales.payment.checkoutFailed.trParams({
          'error': friendlyNetworkError(e),
        }),
      );
    } finally {
      isStartingCheckout.value = false;
    }
  }

  Future<bool> applyCoupon(String code, String productId) async {
    if (isValidatingCoupon.value) return false;
    if (couponCooldownSecondsLeft.value > 0) return false;
    if (!requireOnline()) return false;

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
      appliedCoupon.value = null;
      couponError.value = AppLocales.payment.couponValidationFailed.trParams({
        'error': friendlyNetworkError(e),
      });
      return false;
    } finally {
      isValidatingCoupon.value = false;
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
    if (!requireOnline()) return;
    if (subscriptionId.isEmpty ||
        !mutatingSubscriptionIds.add(subscriptionId)) {
      return;
    }
    try {
      final res = await _payment.cancelSubscription(subscriptionId);
      if (res.success) {
        AppSnackbar.info(res.message);
        await fetchData();
      } else {
        AppSnackbar.error(res.error ?? res.message);
      }
    } catch (e) {
      AppSnackbar.error(
        friendlyNetworkError(e, fallback: AppLocales.payment.cancelFailed.tr),
      );
    } finally {
      mutatingSubscriptionIds.remove(subscriptionId);
    }
  }

  Future<void> resumeSubscription(String subscriptionId) async {
    if (!requireOnline()) return;
    if (subscriptionId.isEmpty ||
        !mutatingSubscriptionIds.add(subscriptionId)) {
      return;
    }
    try {
      final res = await _payment.resumeSubscription(subscriptionId);
      if (res.success) {
        AppSnackbar.success(res.message);
        await fetchData();
      } else {
        AppSnackbar.error(res.error ?? res.message);
      }
    } catch (e) {
      AppSnackbar.error(
        friendlyNetworkError(e, fallback: AppLocales.payment.resumeFailed.tr),
      );
    } finally {
      mutatingSubscriptionIds.remove(subscriptionId);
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

  bool _isActiveRenewingSubscription(SubscriptionModel s) =>
      (s.active || s.status == SubscriptionStatuses.trialing) &&
      !s.scheduledForCancellation &&
      s.canceledAt == null &&
      s.endedAt == null &&
      s.status != SubscriptionStatuses.canceled;

  bool _isActiveCycleSubscription(SubscriptionModel s) =>
      (s.active || s.status == SubscriptionStatuses.trialing) &&
      s.endedAt == null &&
      s.status != SubscriptionStatuses.canceled;

  bool _isScheduledCancellationSubscription(SubscriptionModel s) =>
      (s.scheduledForCancellation || s.canceledAt != null) &&
      s.endedAt == null &&
      s.status != SubscriptionStatuses.canceled;

  /// First active or trialing subscription across all providers and products,
  /// preferring a renewing subscription over one scheduled for cancellation.
  SubscriptionModel? get activeAccountSubscription {
    for (final s in subscriptions) {
      if (_isActiveRenewingSubscription(s)) return s;
    }
    for (final s in subscriptions) {
      if (_isActiveCycleSubscription(s)) return s;
    }
    return null;
  }

  /// Active, trialing, or cancel-at-period-end subscription still within its
  /// active period across all providers and product IDs.
  SubscriptionModel? get currentAccountSubscription {
    final active = activeAccountSubscription;
    if (active != null) return active;
    for (final s in subscriptions) {
      if (_isScheduledCancellationSubscription(s)) return s;
    }
    return null;
  }

  /// Whether the account currently has any active or still-active-cycle
  /// subscription across any provider (Web Stripe, App Store, Google Play).
  bool get hasActiveAccountSubscription => currentAccountSubscription != null;

  /// True when [product] is recurring and the account already has a current
  /// subscription on another product ID (for example, a Web Stripe plan).
  bool isSubscribedOnAnotherProduct(ProductModel product) =>
      product.recurring &&
      currentAccountSubscription != null &&
      currentAccountSubscription!.productId != product.id;

  /// True when the user's current subscription product is not present in
  /// [visibleProducts] (for example, a Stripe-only plan while browsing IAP SKUs).
  bool get hasActiveSubscriptionOutsideCatalog {
    final sub = currentAccountSubscription;
    if (sub == null) return false;
    return !visibleProducts.any((p) => p.id == sub.productId);
  }

  SubscriptionModel? getActiveSubscription(String productId) {
    try {
      return subscriptions.firstWhere(
        (s) => s.productId == productId && _isActiveRenewingSubscription(s),
      );
    } catch (_) {
      return null;
    }
  }

  SubscriptionModel? getCanceledSubscription(String productId) {
    try {
      return subscriptions.firstWhere(
        (s) =>
            s.productId == productId && _isScheduledCancellationSubscription(s),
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
            (s.status == SubscriptionStatuses.canceled || s.endedAt != null),
      );
    } catch (_) {
      return null;
    }
  }

  int getPurchaseCount(String productId) {
    return purchases.where((t) => t.productId == productId && t.paid).length;
  }
}
