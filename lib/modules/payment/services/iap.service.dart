// lib/modules/payment/services/iap.service.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/helpers/app_info.helper.dart';
import 'package:rexone_mobile/helpers/network.helper.dart';
import 'package:rexone_mobile/modules/auth/auth.dart';
import '../models/models.dart';
import '../controllers/payment.controller.dart';
import 'payment.service.dart';

/// Service managing In-App Purchases for Google Play Store and Apple App Store.
/// Runtime-driven via Core `GET /v1/settings/public`: if [PaymentConfig.enableInAppPurchases]
/// is false for the current platform, no store initialization or listeners occur.
class InAppPurchaseService extends GetxService {
  late final PaymentService _paymentService;
  InAppPurchase? _iapInstance;
  InAppPurchase get _inAppPurchase => _iapInstance ??= InAppPurchase.instance;

  StreamSubscription<List<PurchaseDetails>>? _subscription;
  final RxBool isStoreAvailable = false.obs;
  final RxBool isPurchasing = false.obs;
  final RxBool isRestoring = false.obs;
  final Set<String> _verifyingTransactionKeys = <String>{};
  String? _currentPurchasingProductId;
  int _restoredReceiptsInSession = 0;

  @visibleForTesting
  void setInAppPurchaseInstance(InAppPurchase instance) {
    _iapInstance = instance;
  }

  @override
  void onInit() {
    super.onInit();
    _paymentService = Get.find<PaymentService>();
    if (PaymentConfig.enableInAppPurchases) {
      unawaited(ensureStoreInitialized());
    }
  }

  @override
  void onClose() {
    _subscription?.cancel();
    _subscription = null;
    _verifyingTransactionKeys.clear();
    super.onClose();
  }

  /// Lazily initializes the store connection and attaches the purchase stream
  /// listener once IAP is enabled by runtime settings.
  Future<bool> ensureStoreInitialized() async {
    if (!PaymentConfig.enableInAppPurchases) {
      return false;
    }
    if (_subscription != null && isStoreAvailable.value) {
      return true;
    }
    try {
      final available = await _inAppPurchase.isAvailable();
      isStoreAvailable.value = available;
      if (!available) return false;

      _subscription ??= _inAppPurchase.purchaseStream.listen(
        _onPurchaseStream,
        onError: (dynamic error) {
          debugPrint('🛒 [IAP] Purchase stream error: $error');
          isPurchasing.value = false;
          _currentPurchasingProductId = null;
        },
      );
      return true;
    } catch (e) {
      debugPrint('🛒 [IAP] Failed to initialize store: $e');
      isStoreAvailable.value = false;
      return false;
    }
  }

  String? _currentApplicationUserName() {
    if (!Get.isRegistered<AuthController>()) return null;
    final userId = Get.find<AuthController>().currentUser.value?.id.trim();
    if (userId == null || userId.isEmpty) return null;
    return userId;
  }

  /// Pre-fetches localized [ProductDetails] from App Store / Google Play.
  /// Returns `null` when IAP is disabled or the store cannot be queried.
  Future<Map<String, ProductDetails>?> queryStoreProducts(
    Set<String> storeProductIds,
  ) async {
    if (!PaymentConfig.enableInAppPurchases || storeProductIds.isEmpty) {
      return null;
    }

    final ready = await ensureStoreInitialized();
    if (!ready) return null;

    try {
      final response = await _inAppPurchase.queryProductDetails(
        storeProductIds,
      );
      if (response.error != null) {
        debugPrint('🛒 [IAP] Store product query error: ${response.error}');
        return null;
      }

      final detailsBySku = <String, ProductDetails>{};
      for (final details in response.productDetails) {
        detailsBySku[details.id] = details;
      }
      return detailsBySku;
    } catch (e) {
      debugPrint('🛒 [IAP] Failed to query store products: $e');
      return null;
    }
  }

  String _transactionKeyFor(PurchaseDetails purchase) {
    final purchaseId = purchase.purchaseID?.trim();
    final identifier = (purchaseId != null && purchaseId.isNotEmpty)
        ? purchaseId
        : purchase.verificationData.serverVerificationData;
    return '${purchase.productID}:$identifier';
  }

  Future<void> _onPurchaseStream(
    List<PurchaseDetails> purchaseDetailsList,
  ) async {
    for (final purchase in purchaseDetailsList) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          isPurchasing.value = true;
          break;

        case PurchaseStatus.purchased:
          await _handlePurchased(purchase);
          break;

        case PurchaseStatus.restored:
          if (!_verifyingTransactionKeys.contains(_transactionKeyFor(purchase))) {
            _restoredReceiptsInSession++;
          }
          await _handlePurchased(purchase);
          break;

        case PurchaseStatus.error:
          isPurchasing.value = false;
          _currentPurchasingProductId = null;
          AppSnackbar.error(
            purchase.error?.message ?? AppLocales.payment.iap.failed.tr,
          );
          if (purchase.pendingCompletePurchase) {
            await _inAppPurchase.completePurchase(purchase);
          }
          break;

        case PurchaseStatus.canceled:
          isPurchasing.value = false;
          _currentPurchasingProductId = null;
          if (purchase.pendingCompletePurchase) {
            await _inAppPurchase.completePurchase(purchase);
          }
          break;
      }
    }
  }

  Future<void> _handlePurchased(PurchaseDetails purchase) async {
    final transactionKey = _transactionKeyFor(purchase);
    if (!_verifyingTransactionKeys.add(transactionKey)) {
      return;
    }

    try {
      final isIos = PaymentConfig.isIos;
      final provider = isIos
          ? PaymentProviders.appStore
          : PaymentProviders.googlePlay;
      final isRestored = purchase.status == PurchaseStatus.restored;

      final body = <String, dynamic>{
        PaymentKeys.provider: provider,
        PaymentKeys.storeProductId: purchase.productID,
        PaymentKeys.transactionId: purchase.purchaseID,
      };

      // Include internal product UUID only for foreground purchases started in-app.
      // Restored or interrupted transactions resolve cleanly on Core via store_product_id.
      if (!isRestored &&
          _currentPurchasingProductId != null &&
          _currentPurchasingProductId!.isNotEmpty) {
        body[PaymentKeys.productId] = _currentPurchasingProductId;
      }

      if (isIos) {
        body[PaymentKeys.receiptData] =
            purchase.verificationData.serverVerificationData;
      } else {
        body[PaymentKeys.purchaseToken] =
            purchase.verificationData.serverVerificationData;
        body[PaymentKeys.packageName] = AppInfo.packageName;
      }

      final response = await _paymentService.verifyInAppPurchase(body);

      if (response.success) {
        if (purchase.pendingCompletePurchase) {
          await _inAppPurchase.completePurchase(purchase);
        }
        AppSnackbar.success(
          response.message.isNotEmpty
              ? response.message
              : AppLocales.payment.iap.verifySuccess.tr,
        );

        // Refresh user access and payment list
        if (Get.isRegistered<AuthController>()) {
          unawaited(Get.find<AuthController>().getCurrentUser());
        }
        if (Get.isRegistered<PaymentController>()) {
          unawaited(Get.find<PaymentController>().fetchData());
        }
      } else {
        AppSnackbar.error(
          response.error ??
              (response.message.isNotEmpty
                  ? response.message
                  : AppLocales.payment.iap.verifyFailed.tr),
        );
      }
    } catch (e) {
      debugPrint('🛒 [IAP] Exception verifying purchase: $e');
      AppSnackbar.error(AppLocales.payment.iap.verifyFailed.tr);
    } finally {
      _verifyingTransactionKeys.remove(transactionKey);
      if (_verifyingTransactionKeys.isEmpty) {
        isPurchasing.value = false;
        _currentPurchasingProductId = null;
      }
    }
  }

  /// Initiates an in-app purchase for the given product.
  Future<bool> buyProduct(ProductModel product) async {
    if (isPurchasing.value) return false;

    if (!PaymentConfig.enableInAppPurchases) {
      AppSnackbar.error(AppLocales.payment.iap.disabled.tr);
      return false;
    }
    if (!requireOnline()) return false;

    if (product.recurring &&
        Get.isRegistered<PaymentController>() &&
        Get.find<PaymentController>().hasActiveAccountSubscription) {
      AppSnackbar.info(AppLocales.payment.iap.activeSubscriptionExists.tr);
      return false;
    }

    isPurchasing.value = true;
    _currentPurchasingProductId = product.id;

    try {
      final ready = await ensureStoreInitialized();
      if (!ready) {
        isPurchasing.value = false;
        _currentPurchasingProductId = null;
        AppSnackbar.error(AppLocales.payment.iap.storeUnavailable.tr);
        return false;
      }

      final storeProductId = product.storeId;
      if (storeProductId == null || storeProductId.isEmpty) {
        isPurchasing.value = false;
        _currentPurchasingProductId = null;
        AppSnackbar.error(
          AppLocales.payment.iap.productNotFound.trParams({'id': product.id}),
        );
        return false;
      }

      final response = await _inAppPurchase.queryProductDetails({
        storeProductId,
      });
      if (response.notFoundIDs.contains(storeProductId) ||
          response.productDetails.isEmpty) {
        isPurchasing.value = false;
        _currentPurchasingProductId = null;
        AppSnackbar.error(
          AppLocales.payment.iap.productNotFound.trParams({
            'id': storeProductId,
          }),
        );
        return false;
      }

      final productDetails = response.productDetails.first;
      final purchaseParam = PurchaseParam(
        productDetails: productDetails,
        applicationUserName: _currentApplicationUserName(),
      );

      final bool launched;
      if (!product.recurring && product.consumable) {
        launched = await _inAppPurchase.buyConsumable(
          purchaseParam: purchaseParam,
        );
      } else {
        launched = await _inAppPurchase.buyNonConsumable(
          purchaseParam: purchaseParam,
        );
      }

      if (!launched) {
        isPurchasing.value = false;
        _currentPurchasingProductId = null;
      }
      return launched;
    } catch (e) {
      isPurchasing.value = false;
      _currentPurchasingProductId = null;
      AppSnackbar.error(
        AppLocales.payment.iap.initiateFailed.trParams({
          'error': friendlyNetworkError(e),
        }),
      );
      return false;
    }
  }

  /// Restores previous purchases for the signed-in store account.
  Future<void> restorePurchases() async {
    if (isRestoring.value) return;

    if (!PaymentConfig.enableInAppPurchases) {
      AppSnackbar.error(AppLocales.payment.iap.disabled.tr);
      return;
    }
    if (!requireOnline()) return;

    isRestoring.value = true;
    _restoredReceiptsInSession = 0;

    try {
      final ready = await ensureStoreInitialized();
      if (!ready) {
        AppSnackbar.error(AppLocales.payment.iap.storeUnavailable.tr);
        return;
      }

      await _inAppPurchase.restorePurchases(
        applicationUserName: _currentApplicationUserName(),
      );

      final paymentController = Get.isRegistered<PaymentController>()
          ? Get.find<PaymentController>()
          : null;
      if (_restoredReceiptsInSession == 0 && paymentController != null) {
        final hadAccountSub =
            paymentController.currentAccountSubscription != null;
        await paymentController.fetchData();
        if (paymentController.currentAccountSubscription != null ||
            hadAccountSub) {
          if (Get.isRegistered<AuthController>()) {
            await Get.find<AuthController>().getCurrentUser();
          }
          AppSnackbar.info(AppLocales.payment.iap.accountSubscriptionSynced.tr);
          return;
        }
      }

      AppSnackbar.info(AppLocales.payment.iap.restoringPurchases.tr);
    } catch (e) {
      final paymentController = Get.isRegistered<PaymentController>()
          ? Get.find<PaymentController>()
          : null;
      if (paymentController != null &&
          paymentController.currentAccountSubscription != null) {
        if (Get.isRegistered<AuthController>()) {
          await Get.find<AuthController>().getCurrentUser();
        }
        await paymentController.fetchData();
        AppSnackbar.info(AppLocales.payment.iap.accountSubscriptionSynced.tr);
      } else {
        AppSnackbar.error(
          AppLocales.payment.iap.restoreFailed.trParams({
            'error': friendlyNetworkError(e),
          }),
        );
      }
    } finally {
      isRestoring.value = false;
    }
  }
}
