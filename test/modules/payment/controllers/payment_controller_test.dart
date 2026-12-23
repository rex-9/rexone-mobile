// test/modules/payment/controllers/payment_controller_test.dart
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/modules/payment/payment.dart';
import 'package:rexone_mobile/modules/setting/setting.dart';
import 'package:rexone_mobile/services/storage.service.dart';
import '../../../mocks/test_services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePaymentService fakePayment;
  late PaymentController controller;

  setUp(() {
    Get.testMode = true;
    fakePayment = FakePaymentService();
    Get.put<PaymentService>(fakePayment);
    controller = Get.put(PaymentController());
  });

  tearDown(() {
    PaymentConfig.platformOverride = null;
    Get.reset();
  });

  group('PaymentController - Fetch and State', () {
    test(
      'fetchData populates products, subscriptions, purchases, and accesses',
      () async {
        final mockProduct = ProductModel(
          id: 'prod_1',
          name: 'Pro Plan',
          description: 'Pro subscription',
          price: '\$19.99',
          unitAmount: 1999,
          currency: 'USD',
          interval: 'month',
          periodLabel: 'monthly',
          recurring: true,
          active: true,
        );

        final mockAccess = AccessModel(
          id: 'acc_1',
          status: 'active',
          productId: 'prod_1',
          active: true,
        );

        final mockSub = SubscriptionModel(
          id: 'sub_1',
          status: 'active',
          productId: 'prod_1',
          provider: 'stripe',
          providerSubscriptionId: 'sub_1',
          providerPriceId: 'price_1',
          currency: 'usd',
          unitAmount: 1999,
          quantity: 1,
          interval: 'month',
          intervalCount: 1,
          active: true,
          canceled: false,
          scheduledForCancellation: false,
        );

        final mockPurchase = PurchaseModel(
          id: 'pur_1',
          productId: 'prod_1',
          unitAmount: 1999,
          currency: 'USD',
          paid: true,
          status: 'succeeded',
        );

        fakePayment.productsResponse = PaginatedResponse<ProductModel>(
          records: [mockProduct],
          message: 'OK',
          statusCode: 200,
          success: true,
        );

        fakePayment.accessesResponse = PaginatedResponse<AccessModel>(
          records: [mockAccess],
          message: 'OK',
          statusCode: 200,
          success: true,
        );

        fakePayment.subscriptionsResponse =
            PaginatedResponse<SubscriptionModel>(
              records: [mockSub],
              message: 'OK',
              statusCode: 200,
              success: true,
            );

        fakePayment.purchasesResponse = PaginatedResponse<PurchaseModel>(
          records: [mockPurchase],
          message: 'OK',
          statusCode: 200,
          success: true,
        );

        await controller.fetchData();

        expect(controller.products.length, equals(1));
        expect(controller.products.first.id, equals('prod_1'));
        expect(controller.accesses.length, equals(1));
        expect(controller.subscriptions.length, equals(1));
        expect(controller.purchases.length, equals(1));

        expect(controller.hasActiveAccess('prod_1'), isTrue);
        expect(controller.hasActiveAccess('prod_unknown'), isFalse);
        expect(controller.getActiveSubscription('prod_1'), isNotNull);
        expect(controller.getPurchaseCount('prod_1'), equals(1));
      },
    );
  });

  group('PaymentController - Actions and Socket Events', () {
    test('cancelSubscription calls service and triggers data reload', () async {
      fakePayment.cancelResponse = ApiResponse.success(
        message: 'Canceled successfully',
        statusCode: 200,
      );

      await controller.cancelSubscription('sub_1');
      expect(controller.subscriptions, isEmpty);
    });

    test('resumeSubscription calls service and triggers data reload', () async {
      fakePayment.resumeResponse = ApiResponse.success(
        message: 'Resumed successfully',
        statusCode: 200,
      );

      await controller.resumeSubscription('sub_1');
      expect(controller.subscriptions, isEmpty);
    });

    test('onSocketEvent refreshes data on paymentSuccess', () async {
      final mockProduct = ProductModel(
        id: 'prod_premium',
        name: 'Premium',
        description: 'Yearly access',
        price: '\$49.99',
        unitAmount: 4999,
        currency: 'USD',
        interval: 'year',
        periodLabel: 'yearly',
        recurring: true,
        active: true,
      );

      fakePayment.productsResponse = PaginatedResponse<ProductModel>(
        records: [mockProduct],
        message: 'OK',
        statusCode: 200,
        success: true,
      );

      await controller.onSocketEvent(EWsEventType.paymentSuccess, 'Success!');

      expect(controller.products.any((p) => p.id == 'prod_premium'), isTrue);
    });
  });

  group('PaymentController - Coupons', () {
    test('applyCoupon succeeds with valid code', () async {
      fakePayment.validateCouponResponse = ApiResponse.success(
        message: 'Coupon is valid',
        statusCode: 200,
        data: const CouponValidationModel(
          valid: true,
          discountAmount: 200,
          finalAmount: 800,
          originalAmount: 1000,
          currency: 'usd',
          coupon: CouponModel(
            id: 'c-test-1',
            title: 'Test Coupon',
            code: 'SAVE20',
            couponType: CouponTypes.fixed,
            amount: 200,
            currency: 'usd',
            maxUsage: 100,
            maxUsagePerUser: 1,
            usedCount: 0,
            targetRoleIds: [],
            targetUserIds: [],
            targetProductIds: [],
            active: true,
            exhausted: false,
            expired: false,
          ),
        ),
      );

      final result = await controller.applyCoupon('SAVE20', 'prod_1');
      expect(result, isTrue);
      expect(controller.appliedCoupon.value, isNotNull);
      expect(controller.appliedCoupon.value!.discountAmount, equals(200));
      expect(controller.couponError.value, isEmpty);
    });

    test('applyCoupon rejects code shorter than 6 characters', () async {
      final result = await controller.applyCoupon('ABC', 'prod_1');
      expect(result, isFalse);
      expect(
        controller.couponError.value,
        equals('Coupon code must be at least 6 alphanumeric characters'),
      );
    });

    test('applyCoupon handles failure and extracts cooldown from meta', () async {
      fakePayment.validateCouponResponse = ApiResponse.error(
        message: 'Too many attempts',
        statusCode: 429,
        error: 'Too many invalid coupon attempts. Please wait 30 seconds before trying again.',
        meta: {
          PaymentKeys.remainingAttempts: 0,
          PaymentKeys.cooldownRemaining: 30,
        },
      );

      final result = await controller.applyCoupon('BADCODE', 'prod_1');
      expect(result, isFalse);
      expect(controller.appliedCoupon.value, isNull);
      expect(controller.couponError.value, contains('Too many invalid coupon attempts'));
      expect(controller.couponCooldownSecondsLeft.value, equals(30));
      expect(controller.couponCooldownSecondsLeft.value > 0, isTrue);
    });
  });

  group('PaymentController - Pagy, Search and Filter', () {
    test('onSearchChanged triggers fetch with search parameter', () async {
      controller.onSearchChanged('membership');
      await Future.delayed(const Duration(milliseconds: 400));

      expect(controller.searchQuery.value, equals('membership'));
      expect(fakePayment.lastGetProductsSearch, equals('membership'));
    });

    test('selectFilterId with filterSubscription passes recurring=true to service', () async {
      controller.selectFilterId(PaymentController.filterSubscription);
      await Future.delayed(const Duration(milliseconds: 50));

      expect(controller.activeFilters[PaymentKeys.recurring], isTrue);
      expect(fakePayment.lastGetProductsRecurring, isTrue);
    });

    test('selectFilterId with filterOneTime passes recurring=false to service', () async {
      controller.selectFilterId(PaymentController.filterOneTime);
      await Future.delayed(const Duration(milliseconds: 50));

      expect(controller.activeFilters[PaymentKeys.recurring], isFalse);
      expect(fakePayment.lastGetProductsRecurring, isFalse);
    });

    test('loadMore requests next page and appends products', () async {
      final page1Product = ProductModel(
        id: 'prod_1',
        name: 'Product 1',
        description: 'First product',
        price: '\$10',
        unitAmount: 1000,
        currency: 'USD',
        periodLabel: 'one-time',
        recurring: false,
        active: true,
      );
      final page2Product = ProductModel(
        id: 'prod_2',
        name: 'Product 2',
        description: 'Second product',
        price: '\$20',
        unitAmount: 2000,
        currency: 'USD',
        periodLabel: 'one-time',
        recurring: false,
        active: true,
      );

      fakePayment.productsResponse = PaginatedResponse<ProductModel>(
        records: [page1Product],
        message: 'OK',
        statusCode: 200,
        success: true,
        pagination: const PaginationMeta(
          currentPage: 1,
          limit: 10,
          totalCount: 2,
          totalPages: 2,
          nextPage: 2,
          prevPage: null,
        ),
      );

      await controller.refreshList();
      expect(controller.products.length, equals(1));
      expect(controller.hasMore, isTrue);

      fakePayment.productsResponse = PaginatedResponse<ProductModel>(
        records: [page2Product],
        message: 'OK',
        statusCode: 200,
        success: true,
        pagination: const PaginationMeta(
          currentPage: 2,
          limit: 10,
          totalCount: 2,
          totalPages: 2,
          nextPage: null,
          prevPage: 1,
        ),
      );

      await controller.loadMore();
      expect(fakePayment.lastGetProductsPage, equals(2));
      expect(controller.products.length, equals(2));
      expect(controller.products.map((p) => p.id), containsAll(['prod_1', 'prod_2']));
      expect(controller.hasMore, isFalse);
    });
  });

  group('PaymentController - Stripe Checkout & Return Flow', () {
    test('startCheckout omits explicit return URLs and launches in-app browser when available', () async {
      Uri? launchedUri;
      controller.launchCheckoutUrl = (uri) async {
        launchedUri = uri;
        return true;
      };

      await controller.startCheckout('prod_1');

      expect(
        launchedUri?.toString(),
        equals('https://checkout.stripe.com/test_session'),
      );
      expect(fakePayment.lastCheckoutRequest?.productId, equals('prod_1'));
      expect(fakePayment.lastCheckoutRequest?.successUrl, isNull);
      expect(fakePayment.lastCheckoutRequest?.cancelUrl, isNull);
    });

    test('handleCheckoutReturn verifies session once and skips duplicate calls for the same session', () async {
      await controller.handleCheckoutReturn(
        status: 'success',
        sessionId: 'cs_live_once',
      );
      expect(fakePayment.lastSessionStatusId, equals('cs_live_once'));

      fakePayment.lastSessionStatusId = null;
      await controller.handleCheckoutReturn(
        status: 'success',
        sessionId: 'cs_live_once',
      );
      expect(fakePayment.lastSessionStatusId, isNull);
    });

    test('onSocketEvent paymentFailed refreshes payment data without closing in-app browser', () async {
      var closedBrowser = false;
      controller.closeCheckoutBrowser = () async {
        closedBrowser = true;
      };

      await controller.onSocketEvent(
        EWsEventType.paymentFailed,
        'Your card was declined.',
      );

      expect(closedBrowser, isFalse);
    });

    test('startCheckout guards against concurrent double-taps and resets state on completion and error', () async {
      final gate = Completer<void>();
      fakePayment.createCheckoutCompleter = gate;
      controller.launchCheckoutUrl = (uri) async => true;

      final first = controller.startCheckout('prod_1');
      expect(controller.isStartingCheckout.value, isTrue);

      final second = controller.startCheckout('prod_1');
      await second;
      expect(fakePayment.createCheckoutCalls, equals(1));

      gate.complete();
      await first;
      expect(controller.isStartingCheckout.value, isFalse);
      expect(fakePayment.createCheckoutCalls, equals(1));

      // Verify state resets cleanly even when createCheckout throws.
      fakePayment.createCheckoutCompleter = null;
      fakePayment.createCheckoutError = Exception('network timeout');
      await controller.startCheckout('prod_1');
      expect(controller.isStartingCheckout.value, isFalse);
      expect(fakePayment.createCheckoutCalls, equals(2));
    });

    test('cancelSubscription and resumeSubscription deduplicate concurrent taps per subscription ID', () async {
      final cancelGate = Completer<void>();
      fakePayment.cancelSubscriptionCompleter = cancelGate;

      final cancel1 = controller.cancelSubscription('sub_1');
      expect(controller.isMutatingSubscription('sub_1'), isTrue);

      // Duplicate tap on same subscription ID is ignored while in flight.
      await controller.cancelSubscription('sub_1');
      expect(fakePayment.cancelSubscriptionCalls, equals(1));

      // Distinct subscription ID is not blocked.
      final cancel2 = controller.cancelSubscription('sub_2');
      expect(fakePayment.cancelSubscriptionCalls, equals(2));

      cancelGate.complete();
      await Future.wait([cancel1, cancel2]);
      expect(controller.mutatingSubscriptionIds, isEmpty);

      final resumeGate = Completer<void>();
      fakePayment.resumeSubscriptionCompleter = resumeGate;

      final resume1 = controller.resumeSubscription('sub_1');
      expect(controller.isMutatingSubscription('sub_1'), isTrue);
      await controller.resumeSubscription('sub_1');
      expect(fakePayment.resumeSubscriptionCalls, equals(1));

      fakePayment.resumeSubscriptionError = Exception('temporary error');
      resumeGate.complete();
      await resume1;
      expect(controller.mutatingSubscriptionIds, isEmpty);
    });
  });

  group('PaymentController - Platform Provider Filtering & Store Catalog', () {
    late SettingController settings;

    setUp(() {
      Get.put<StorageService>(FakeStorageService());
      settings = Get.put(SettingController());
    });

    test('passes provider=app_store strictly on iOS when IAP is enabled and stripe when disabled', () async {
      PaymentConfig.platformOverride = PaymentPlatform.ios;
      settings.applyPublicSettings({
        PaymentKeys.iapIosEnabled: true,
        PaymentKeys.iapAndroidEnabled: false,
      });

      expect(PaymentConfig.isPlatformIapOnly, isTrue);
      expect(controller.isStrictlyInAppOnly, isTrue);
      await controller.refreshList();
      expect(fakePayment.lastGetProductsProvider, equals(PaymentProviders.appStore));

      settings.applyPublicSettings({
        PaymentKeys.iapIosEnabled: false,
      });
      expect(PaymentConfig.isPlatformIapOnly, isFalse);
      expect(controller.isStrictlyInAppOnly, isFalse);
      await controller.refreshList();
      expect(fakePayment.lastGetProductsProvider, equals(PaymentProviders.stripe));
    });

    test('passes provider=google_play strictly on Android when IAP is enabled and stripe when disabled', () async {
      PaymentConfig.platformOverride = PaymentPlatform.android;
      settings.applyPublicSettings({
        PaymentKeys.iapIosEnabled: false,
        PaymentKeys.iapAndroidEnabled: true,
      });

      expect(PaymentConfig.isPlatformIapOnly, isTrue);
      expect(controller.isStrictlyInAppOnly, isTrue);
      await controller.refreshList();
      expect(fakePayment.lastGetProductsProvider, equals(PaymentProviders.googlePlay));

      settings.applyPublicSettings({
        PaymentKeys.iapAndroidEnabled: false,
      });
      expect(PaymentConfig.isPlatformIapOnly, isFalse);
      expect(controller.isStrictlyInAppOnly, isFalse);
      await controller.refreshList();
      expect(fakePayment.lastGetProductsProvider, equals(PaymentProviders.stripe));
    });

    test('isPlatformIapOnly is false on non-mobile platforms even when mobile IAP flags are enabled', () {
      PaymentConfig.platformOverride = PaymentPlatform.other;
      settings.applyPublicSettings({
        PaymentKeys.iapIosEnabled: true,
        PaymentKeys.iapAndroidEnabled: true,
      });

      expect(PaymentConfig.isPlatformIapOnly, isFalse);
      expect(controller.activeProviderFilter, equals(PaymentProviders.stripe));
    });

    test('renders live store price and hides unconfigured SKUs in strictly IAP-only mode', () async {
      PaymentConfig.platformOverride = PaymentPlatform.ios;
      settings.applyPublicSettings({
        PaymentKeys.iapIosEnabled: true,
      });

      final configured = ProductModel(
        id: 'prod_valid',
        name: 'Pro Monthly',
        description: 'Configured on App Store',
        price: 'USD 9.99',
        unitAmount: 999,
        currency: 'usd',
        interval: 'month',
        periodLabel: 'monthly',
        recurring: true,
        active: true,
        appStoreProductId: 'com.rex9.rexone.pro_monthly',
      );
      final missing = ProductModel(
        id: 'prod_missing',
        name: 'Draft Tier',
        description: 'Unconfigured SKU',
        price: 'USD 19.99',
        unitAmount: 1999,
        currency: 'usd',
        interval: 'month',
        periodLabel: 'monthly',
        recurring: true,
        active: true,
        appStoreProductId: 'com.rex9.rexone.unconfigured',
      );

      controller.products.assignAll([configured, missing]);
      controller.storeProductDetails.assignAll({
        'com.rex9.rexone.pro_monthly': ProductDetails(
          id: 'com.rex9.rexone.pro_monthly',
          title: 'Pro Monthly',
          description: 'Configured on App Store',
          price: 'MMK 29,900',
          rawPrice: 29900,
          currencyCode: 'MMK',
        ),
      });
      controller.storeCatalogLoaded.value = true;

      expect(controller.displayPriceFor(configured), equals('MMK 29,900'));
      expect(controller.displayPriceFor(missing), equals(r'$19.99'));
      expect(controller.visibleProducts.map((p) => p.id), equals(['prod_valid']));
    });

    test('openStoreSubscriptionManagement launches Apple and Google Play subscription URLs', () async {
      final launched = <String>[];
      controller.launchExternalUrl = (uri) async {
        launched.add(uri.toString());
        return true;
      };

      final appleSub = SubscriptionModel.fromJson({
        'id': 'sub_apple',
        'product_id': 'prod_1',
        'status': 'active',
        'provider': PaymentProviders.appStore,
      });
      final playSub = SubscriptionModel.fromJson({
        'id': 'sub_play',
        'product_id': 'prod_1',
        'status': 'active',
        'provider': PaymentProviders.googlePlay,
      });

      await controller.openStoreSubscriptionManagement(appleSub);
      await controller.openStoreSubscriptionManagement(playSub);

      expect(
        launched,
        equals([
          PaymentConfig.appleSubscriptionsUrl,
          PaymentConfig.googlePlaySubscriptionsUrl,
        ]),
      );
    });

    test('tracks account-wide Web Stripe subscription across providers and product IDs', () {
      final webStripeSub = SubscriptionModel(
        id: 'sub_web_stripe_1',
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
      final iosRecurringSku = ProductModel(
        id: 'prod_ios_monthly',
        name: 'Pro iOS Monthly',
        description: 'App Store monthly plan',
        price: 'USD 19.99',
        unitAmount: 1999,
        currency: 'usd',
        interval: 'month',
        periodLabel: 'monthly',
        recurring: true,
        active: true,
        appStoreProductId: 'com.rex9.rexone.pro_monthly',
      );
      final consumablePack = ProductModel(
        id: 'prod_pack_1',
        name: 'Extra Pack',
        description: 'Consumable add-on',
        price: 'USD 4.99',
        unitAmount: 499,
        currency: 'usd',
        periodLabel: 'one-time',
        recurring: false,
        consumable: true,
        active: true,
        appStoreProductId: 'com.rex9.rexone.extra_pack',
      );

      controller.products.assignAll([iosRecurringSku, consumablePack]);
      controller.subscriptions.assignAll([webStripeSub]);

      expect(controller.activeAccountSubscription?.id, equals('sub_web_stripe_1'));
      expect(controller.currentAccountSubscription?.id, equals('sub_web_stripe_1'));
      expect(controller.hasActiveAccountSubscription, isTrue);
      expect(controller.isSubscribedOnAnotherProduct(iosRecurringSku), isTrue);
      expect(controller.isSubscribedOnAnotherProduct(consumablePack), isFalse);
      expect(controller.hasActiveSubscriptionOutsideCatalog, isTrue);
    });
  });
}
