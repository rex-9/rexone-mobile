// test/modules/payment/services/iap_service_test.dart
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/modules/auth/auth.dart';
import 'package:rexone_mobile/modules/payment/payment.dart';
import 'package:rexone_mobile/modules/setting/setting.dart';
import 'package:rexone_mobile/services/analytics.service.dart';
import 'package:rexone_mobile/services/push_notification.service.dart';
import 'package:rexone_mobile/services/socket.service.dart';
import 'package:rexone_mobile/services/storage.service.dart';
import '../../../mocks/test_services.dart';

class _FakeInAppPurchase implements InAppPurchase {
  bool available = true;
  ProductDetailsResponse detailsResponse = ProductDetailsResponse(
    productDetails: const [],
    notFoundIDs: const [],
  );
  final StreamController<List<PurchaseDetails>> streamController =
      StreamController<List<PurchaseDetails>>.broadcast();

  final List<Set<String>> queriedSets = [];
  PurchaseParam? lastPurchaseParam;
  bool buyConsumableCalled = false;
  bool buyNonConsumableCalled = false;
  int buyConsumableCalls = 0;
  int buyNonConsumableCalls = 0;
  bool buyResult = true;
  Completer<void>? queryCompleter;
  bool restoreCalled = false;
  String? lastRestoreApplicationUserName;
  final List<PurchaseDetails> completedPurchases = [];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => streamController.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    queriedSets.add(Set<String>.from(identifiers));
    final pending = queryCompleter;
    if (pending != null && !pending.isCompleted) {
      await pending.future;
    }
    return detailsResponse;
  }

  @override
  Future<bool> buyConsumable({
    required PurchaseParam purchaseParam,
    bool autoConsume = true,
  }) async {
    buyConsumableCalled = true;
    buyConsumableCalls++;
    lastPurchaseParam = purchaseParam;
    return buyResult;
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    buyNonConsumableCalled = true;
    buyNonConsumableCalls++;
    lastPurchaseParam = purchaseParam;
    return buyResult;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completedPurchases.add(purchase);
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    restoreCalled = true;
    lastRestoreApplicationUserName = applicationUserName;
  }

  @override
  Future<String> countryCode() async => 'US';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  Future<void> dispose() async {
    await streamController.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePaymentService fakePayment;
  late InAppPurchaseService iapService;
  late _FakeInAppPurchase fakeStore;

  setUp(() {
    Get.testMode = true;
    PaymentConfig.platformOverride = null;
    fakePayment = FakePaymentService();
    fakeStore = _FakeInAppPurchase();
    Get.put<PaymentService>(fakePayment);
    iapService = Get.put(InAppPurchaseService());
    iapService.setInAppPurchaseInstance(fakeStore);
  });

  tearDown(() async {
    PaymentConfig.platformOverride = null;
    await fakeStore.dispose();
    Get.reset();
  });

  group('InAppPurchaseService - Silent Mode (Default)', () {
    test('defaults to disabled when public settings have not enabled IAP', () {
      expect(PaymentConfig.enableInAppPurchases, isFalse);
      expect(iapService.isStoreAvailable.value, isFalse);
      expect(iapService.isPurchasing.value, isFalse);
    });

    test('buyProduct safely returns false when disabled', () async {
      final product = ProductModel(
        id: 'prod_iap_1',
        name: 'Gems Pack',
        description: '100 gems',
        price: 'USD 2.99',
        unitAmount: 299,
        currency: 'usd',
        periodLabel: 'one-time',
        recurring: false,
        consumable: true,
        active: true,
        googlePlayProductId: 'com.rex9.rexone.gems_100',
      );

      final result = await iapService.buyProduct(product);
      expect(result, isFalse);
      expect(iapService.isPurchasing.value, isFalse);
    });

    test('restorePurchases safely executes without error when disabled', () async {
      await iapService.restorePurchases();
      expect(iapService.isRestoring.value, isFalse);
      expect(fakeStore.restoreCalled, isFalse);
    });
  });

  group('InAppPurchaseService - Runtime Enabled Flows', () {
    late SettingController settings;
    late AuthController auth;

    setUp(() {
      Get.put<StorageService>(FakeStorageService());
      Get.put<SocketService>(FakeSocketService());
      Get.put<AnalyticsService>(FakeAnalyticsService());
      Get.put<PushNotificationService>(FakePushNotificationService());
      Get.put<AuthService>(FakeAuthService());
      settings = Get.put(SettingController());
      auth = Get.put(AuthController());
      auth.currentUser.value = UserModel(
        id: 'user-uuid-42',
        email: 'member@example.com',
      );
    });

    test('buyProduct calls buyConsumable for consumable one-time pack and passes applicationUserName', () async {
      PaymentConfig.platformOverride = PaymentPlatform.android;
      settings.applyPublicSettings({
        PaymentKeys.iapAndroidEnabled: true,
      });

      final sku = 'com.rex9.rexone.credits_100';
      fakeStore.detailsResponse = ProductDetailsResponse(
        productDetails: [
          ProductDetails(
            id: sku,
            title: '100 Credits',
            description: 'Consumable credits',
            price: 'MMK 9,900',
            rawPrice: 9900,
            currencyCode: 'MMK',
          ),
        ],
        notFoundIDs: const [],
      );

      final product = ProductModel(
        id: 'prod_credits_1',
        name: '100 Credits',
        description: 'Consumable credits',
        price: 'USD 2.99',
        unitAmount: 299,
        currency: 'usd',
        periodLabel: 'one-time',
        recurring: false,
        consumable: true,
        active: true,
        googlePlayProductId: sku,
      );

      final started = await iapService.buyProduct(product);
      expect(started, isTrue);
      expect(fakeStore.buyConsumableCalled, isTrue);
      expect(fakeStore.buyNonConsumableCalled, isFalse);
      expect(fakeStore.lastPurchaseParam?.applicationUserName, equals('user-uuid-42'));
    });

    test('buyProduct calls buyNonConsumable for one-time lifetime non-consumable unlock', () async {
      PaymentConfig.platformOverride = PaymentPlatform.ios;
      settings.applyPublicSettings({
        PaymentKeys.iapIosEnabled: true,
      });

      final sku = 'com.rex9.rexone.lifetime_pro';
      fakeStore.detailsResponse = ProductDetailsResponse(
        productDetails: [
          ProductDetails(
            id: sku,
            title: 'Lifetime Pro',
            description: 'Permanent unlock',
            price: '\$49.99',
            rawPrice: 49.99,
            currencyCode: 'USD',
          ),
        ],
        notFoundIDs: const [],
      );

      final product = ProductModel(
        id: 'prod_lifetime_1',
        name: 'Lifetime Pro',
        description: 'Permanent unlock',
        price: 'USD 49.99',
        unitAmount: 4999,
        currency: 'usd',
        periodLabel: 'one-time',
        recurring: false,
        consumable: false,
        active: true,
        appStoreProductId: sku,
      );

      final started = await iapService.buyProduct(product);
      expect(started, isTrue);
      expect(fakeStore.buyNonConsumableCalled, isTrue);
      expect(fakeStore.buyConsumableCalled, isFalse);
      expect(fakeStore.lastPurchaseParam?.applicationUserName, equals('user-uuid-42'));
    });

    test('restorePurchases sends store_product_id without product_id so Core resolves SKU without 404', () async {
      PaymentConfig.platformOverride = PaymentPlatform.ios;
      settings.applyPublicSettings({
        PaymentKeys.iapIosEnabled: true,
      });

      await iapService.restorePurchases();
      expect(fakeStore.restoreCalled, isTrue);
      expect(fakeStore.lastRestoreApplicationUserName, equals('user-uuid-42'));

      final restored = PurchaseDetails(
        purchaseID: 'tx_apple_restore_1',
        productID: 'com.rex9.rexone.pro_monthly',
        verificationData: PurchaseVerificationData(
          localVerificationData: 'local_jws',
          serverVerificationData: 'server_jws_receipt',
          source: 'app_store',
        ),
        transactionDate: '1700000000000',
        status: PurchaseStatus.restored,
      )..pendingCompletePurchase = true;

      fakeStore.streamController.add([restored]);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(fakePayment.lastVerifyBody, isNotNull);
      expect(fakePayment.lastVerifyBody![PaymentKeys.provider], equals(PaymentProviders.appStore));
      expect(
        fakePayment.lastVerifyBody![PaymentKeys.storeProductId],
        equals('com.rex9.rexone.pro_monthly'),
      );
      expect(fakePayment.lastVerifyBody!.containsKey(PaymentKeys.productId), isFalse);
      expect(fakePayment.lastVerifyBody!.containsKey(PaymentKeys.couponCode), isFalse);
      expect(fakePayment.lastVerifyBody![PaymentKeys.receiptData], equals('server_jws_receipt'));
      expect(fakeStore.completedPurchases.length, equals(1));
    });

    test('foreground purchase verification includes both product_id and store_product_id without coupon_code', () async {
      PaymentConfig.platformOverride = PaymentPlatform.android;
      settings.applyPublicSettings({
        PaymentKeys.iapAndroidEnabled: true,
      });

      final sku = 'com.rex9.rexone.pro_play';
      fakeStore.detailsResponse = ProductDetailsResponse(
        productDetails: [
          ProductDetails(
            id: sku,
            title: 'Pro Monthly',
            description: 'Monthly plan',
            price: '\$9.99',
            rawPrice: 9.99,
            currencyCode: 'USD',
          ),
        ],
        notFoundIDs: const [],
      );

      final product = ProductModel(
        id: 'uuid-pro-1',
        name: 'Pro Monthly',
        description: 'Monthly plan',
        price: 'USD 9.99',
        unitAmount: 999,
        currency: 'usd',
        interval: 'month',
        periodLabel: 'monthly',
        recurring: true,
        active: true,
        googlePlayProductId: sku,
      );

      await iapService.buyProduct(product);

      final purchased = PurchaseDetails(
        purchaseID: 'GPA.1234-5678',
        productID: sku,
        verificationData: PurchaseVerificationData(
          localVerificationData: 'local_token',
          serverVerificationData: 'google_purchase_token_123',
          source: 'google_play',
        ),
        transactionDate: '1700000000000',
        status: PurchaseStatus.purchased,
      )..pendingCompletePurchase = true;

      fakeStore.streamController.add([purchased]);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(fakePayment.lastVerifyBody, isNotNull);
      expect(fakePayment.lastVerifyBody![PaymentKeys.provider], equals(PaymentProviders.googlePlay));
      expect(fakePayment.lastVerifyBody![PaymentKeys.productId], equals('uuid-pro-1'));
      expect(fakePayment.lastVerifyBody![PaymentKeys.storeProductId], equals(sku));
      expect(
        fakePayment.lastVerifyBody![PaymentKeys.purchaseToken],
        equals('google_purchase_token_123'),
      );
      expect(
        fakePayment.lastVerifyBody!.containsKey(PaymentKeys.packageName),
        isTrue,
      );
      expect(fakePayment.lastVerifyBody!.containsKey(PaymentKeys.couponCode), isFalse);
    });

    test('buyProduct blocks duplicate recurring purchase when account already has active Web Stripe subscription but allows consumable pack', () async {
      PaymentConfig.platformOverride = PaymentPlatform.ios;
      settings.applyPublicSettings({
        PaymentKeys.iapIosEnabled: true,
      });

      final paymentController = Get.put(PaymentController());
      final webStripeSub = SubscriptionModel(
        id: 'sub_web_1',
        status: SubscriptionStatuses.active,
        productId: 'prod_web_only',
        provider: PaymentProviders.stripe,
        currency: 'usd',
        unitAmount: 1999,
        quantity: 1,
        interval: 'month',
        intervalCount: 1,
        active: true,
        canceled: false,
        scheduledForCancellation: false,
        productName: 'Pro Web Plan',
      );
      paymentController.subscriptions.assignAll([webStripeSub]);

      final iosRecurring = ProductModel(
        id: 'prod_ios_monthly',
        name: 'Pro iOS Monthly',
        description: 'Recurring iOS SKU',
        price: 'USD 19.99',
        unitAmount: 1999,
        currency: 'usd',
        interval: 'month',
        periodLabel: 'monthly',
        recurring: true,
        active: true,
        appStoreProductId: 'com.rex9.rexone.pro_monthly',
      );

      final blocked = await iapService.buyProduct(iosRecurring);
      expect(blocked, isFalse);
      expect(fakeStore.buyNonConsumableCalled, isFalse);
      expect(fakeStore.queriedSets, isEmpty);

      final packSku = 'com.rex9.rexone.boost_pack';
      fakeStore.detailsResponse = ProductDetailsResponse(
        productDetails: [
          ProductDetails(
            id: packSku,
            title: 'Boost Pack',
            description: 'Consumable add-on',
            price: r'$4.99',
            rawPrice: 4.99,
            currencyCode: 'USD',
          ),
        ],
        notFoundIDs: const [],
      );
      final consumablePack = ProductModel(
        id: 'prod_pack_1',
        name: 'Boost Pack',
        description: 'Consumable add-on',
        price: 'USD 4.99',
        unitAmount: 499,
        currency: 'usd',
        periodLabel: 'one-time',
        recurring: false,
        consumable: true,
        active: true,
        appStoreProductId: packSku,
      );

      final allowed = await iapService.buyProduct(consumablePack);
      expect(allowed, isTrue);
      expect(fakeStore.buyConsumableCalled, isTrue);
    });

    test('restorePurchases keeps Web Stripe subscription intact and synced when store returns zero receipts', () async {
      PaymentConfig.platformOverride = PaymentPlatform.ios;
      settings.applyPublicSettings({
        PaymentKeys.iapIosEnabled: true,
      });

      final webStripeSub = SubscriptionModel(
        id: 'sub_web_1',
        status: SubscriptionStatuses.active,
        productId: 'prod_web_only',
        provider: PaymentProviders.stripe,
        currency: 'usd',
        unitAmount: 1999,
        quantity: 1,
        interval: 'month',
        intervalCount: 1,
        active: true,
        canceled: false,
        scheduledForCancellation: false,
        productName: 'Pro Web Plan',
      );
      fakePayment.subscriptionsResponse = PaginatedResponse<SubscriptionModel>(
        records: [webStripeSub],
        message: 'OK',
        statusCode: 200,
        success: true,
      );

      final paymentController = Get.put(PaymentController());
      paymentController.subscriptions.assignAll([webStripeSub]);

      await iapService.restorePurchases();

      expect(fakeStore.restoreCalled, isTrue);
      expect(iapService.isRestoring.value, isFalse);
      expect(paymentController.currentAccountSubscription?.id, equals('sub_web_1'));
      expect(paymentController.currentAccountSubscription?.isStripe, isTrue);
    });

    test('buyProduct blocks concurrent double-taps and resets isPurchasing when store declines launch', () async {
      PaymentConfig.platformOverride = PaymentPlatform.android;
      settings.applyPublicSettings({
        PaymentKeys.iapAndroidEnabled: true,
      });

      final sku = 'com.rex9.rexone.credits_100';
      fakeStore.detailsResponse = ProductDetailsResponse(
        productDetails: [
          ProductDetails(
            id: sku,
            title: '100 Credits',
            description: 'Consumable credits',
            price: r'$2.99',
            rawPrice: 2.99,
            currencyCode: 'USD',
          ),
        ],
        notFoundIDs: const [],
      );

      final product = ProductModel(
        id: 'prod_credits_1',
        name: '100 Credits',
        description: 'Consumable credits',
        price: 'USD 2.99',
        unitAmount: 299,
        currency: 'usd',
        periodLabel: 'one-time',
        recurring: false,
        consumable: true,
        active: true,
        googlePlayProductId: sku,
      );

      final queryGate = Completer<void>();
      fakeStore.queryCompleter = queryGate;

      final first = iapService.buyProduct(product);
      expect(iapService.isPurchasing.value, isTrue);

      final secondResult = await iapService.buyProduct(product);
      expect(secondResult, isFalse);

      queryGate.complete();
      expect(await first, isTrue);
      expect(fakeStore.queriedSets.length, equals(1));
      expect(fakeStore.buyConsumableCalls, equals(1));

      // Cancel stream resets purchasing flag; store returning false also resets it.
      fakeStore.streamController.add([
        PurchaseDetails(
          purchaseID: 'tx_cancel_1',
          productID: sku,
          verificationData: PurchaseVerificationData(
            localVerificationData: '',
            serverVerificationData: '',
            source: 'google_play',
          ),
          transactionDate: '1700000000000',
          status: PurchaseStatus.canceled,
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(iapService.isPurchasing.value, isFalse);

      fakeStore.queryCompleter = null;
      fakeStore.buyResult = false;
      expect(await iapService.buyProduct(product), isFalse);
      expect(iapService.isPurchasing.value, isFalse);
    });

    test('purchase stream deduplicates concurrent verification for identical transaction events and clears key in finally', () async {
      PaymentConfig.platformOverride = PaymentPlatform.ios;
      settings.applyPublicSettings({
        PaymentKeys.iapIosEnabled: true,
      });
      await iapService.ensureStoreInitialized();

      final verifyGate = Completer<void>();
      fakePayment.verifyCompleter = verifyGate;

      final duplicatePurchase = PurchaseDetails(
        purchaseID: 'tx_apple_dup_1',
        productID: 'com.rex9.rexone.pro_monthly',
        verificationData: PurchaseVerificationData(
          localVerificationData: 'local_jws',
          serverVerificationData: 'server_jws_receipt',
          source: 'app_store',
        ),
        transactionDate: '1700000000000',
        status: PurchaseStatus.purchased,
      )..pendingCompletePurchase = true;

      // Emit the same transaction twice while verification is still in flight.
      fakeStore.streamController.add([duplicatePurchase]);
      fakeStore.streamController.add([duplicatePurchase]);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(fakePayment.verifyInAppPurchaseCalls, equals(1));

      verifyGate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(fakePayment.verifyInAppPurchaseCalls, equals(1));
      expect(fakeStore.completedPurchases.length, equals(1));
      expect(iapService.isPurchasing.value, isFalse);

      // Verify fallback key when purchaseID is null/empty and key cleanup allows retry.
      final fallbackGate = Completer<void>();
      fakePayment.verifyCompleter = fallbackGate;
      fakePayment.verifyResponse = ApiResponse.error(
        message: 'Temporary error',
        statusCode: 500,
      );

      final noIdPurchase = PurchaseDetails(
        purchaseID: null,
        productID: 'com.rex9.rexone.pro_monthly',
        verificationData: PurchaseVerificationData(
          localVerificationData: 'local_jws',
          serverVerificationData: 'fallback_receipt_token',
          source: 'app_store',
        ),
        transactionDate: '1700000000000',
        status: PurchaseStatus.purchased,
      )..pendingCompletePurchase = true;

      fakeStore.streamController.add([noIdPurchase]);
      fakeStore.streamController.add([noIdPurchase]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(fakePayment.verifyInAppPurchaseCalls, equals(2));

      fallbackGate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      // After failure finishes, key was removed in finally so a subsequent retry is allowed.
      fakePayment.verifyCompleter = null;
      fakePayment.verifyResponse = ApiResponse.success(
        message: 'Verified on retry',
        statusCode: 200,
        data: const {'verified': true},
      );
      fakeStore.streamController.add([noIdPurchase]);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(fakePayment.verifyInAppPurchaseCalls, equals(3));
      expect(fakeStore.completedPurchases.length, equals(2));
    });
  });

  group('PaymentController - In-App Purchase Delegation', () {
    late PaymentController controller;

    setUp(() {
      controller = Get.put(PaymentController());
    });

    test('buyWithInApp safely handles disabled IAP call', () async {
      final product = ProductModel(
        id: 'prod_iap_1',
        name: 'Gems Pack',
        description: '100 gems',
        price: 'USD 2.99',
        unitAmount: 299,
        currency: 'usd',
        periodLabel: 'one-time',
        recurring: false,
        consumable: true,
        active: true,
        googlePlayProductId: 'com.rex9.rexone.gems_100',
      );

      final result = await controller.buyWithInApp(product);
      expect(result, isFalse);
    });

    test('restorePurchases safely delegates to IAP service', () async {
      await controller.restorePurchases();
      expect(iapService.isRestoring.value, isFalse);
    });
  });
}
