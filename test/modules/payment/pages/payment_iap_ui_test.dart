// test/modules/payment/pages/payment_iap_ui_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/locales/app_translations.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/modules/payment/payment.dart';
import 'package:rexone_mobile/modules/setting/setting.dart';
import 'package:rexone_mobile/services/storage.service.dart';
import '../../../mocks/test_services.dart';

Widget _wrapApp(Widget home) {
  return GetMaterialApp(
    translations: AppTranslations(),
    locale: const Locale('en', 'US'),
    theme: Design.theme.light,
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePaymentService fakePayment;
  late SettingController settings;
  late PaymentController controller;

  setUp(() {
    Get.testMode = true;
    PaymentConfig.platformOverride = null;
    Get.put<StorageService>(FakeStorageService());
    fakePayment = FakePaymentService();
    Get.put<PaymentService>(fakePayment);
    Get.put<InAppPurchaseService>(InAppPurchaseService());
    settings = Get.put(SettingController());
    controller = Get.put(PaymentController());
  });

  tearDown(() {
    PaymentConfig.platformOverride = null;
    Get.reset();
  });

  group('CheckoutBottomSheet - Strict OS IAP-Only UI', () {
    testWidgets(
      'iOS IAP-only renders only Pay with App Store with live price and hides Stripe & coupon input',
      (tester) async {
        PaymentConfig.platformOverride = PaymentPlatform.ios;
        settings.applyPublicSettings({
          PaymentKeys.iapIosEnabled: true,
        });

        final product = ProductModel(
          id: 'prod_ios_1',
          name: 'Pro Monthly',
          description: 'Full pro access',
          price: 'USD 9.99',
          unitAmount: 999,
          currency: 'usd',
          interval: 'month',
          periodLabel: 'monthly',
          recurring: true,
          active: true,
          stripePriceId: 'price_stripe_1',
          appStoreProductId: 'com.rex9.rexone.pro_monthly',
          supportedProviders: const ['stripe', 'app_store'],
        );

        controller.storeProductDetails['com.rex9.rexone.pro_monthly'] =
            ProductDetails(
              id: 'com.rex9.rexone.pro_monthly',
              title: 'Pro Monthly',
              description: 'Full pro access',
              price: '\$11.99',
              rawPrice: 11.99,
              currencyCode: 'USD',
            );

        await tester.pumpWidget(
          _wrapApp(Scaffold(body: CheckoutBottomSheet(product: product))),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pay with App Store'), findsOneWidget);
        expect(find.text('\$11.99'), findsWidgets);
        expect(find.text('Proceed to Checkout'), findsNothing);
        expect(find.text('Pay with Card / Web Checkout'), findsNothing);
        expect(find.text('e.g. SAVE20'), findsNothing);
      },
    );

    testWidgets(
      'Android IAP-only renders only Pay with Google Play and hides Stripe & coupon input',
      (tester) async {
        PaymentConfig.platformOverride = PaymentPlatform.android;
        settings.applyPublicSettings({
          PaymentKeys.iapAndroidEnabled: true,
        });

        final product = ProductModel(
          id: 'prod_android_1',
          name: 'Pro Monthly',
          description: 'Full pro access',
          price: 'USD 9.99',
          unitAmount: 999,
          currency: 'usd',
          interval: 'month',
          periodLabel: 'monthly',
          recurring: true,
          active: true,
          stripePriceId: 'price_stripe_1',
          googlePlayProductId: 'com.rex9.rexone.pro_play',
          supportedProviders: const ['stripe', 'google_play'],
        );

        controller.storeProductDetails['com.rex9.rexone.pro_play'] =
            ProductDetails(
              id: 'com.rex9.rexone.pro_play',
              title: 'Pro Monthly',
              description: 'Full pro access',
              price: 'MMK 29,900',
              rawPrice: 29900,
              currencyCode: 'MMK',
            );

        await tester.pumpWidget(
          _wrapApp(Scaffold(body: CheckoutBottomSheet(product: product))),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pay with Google Play'), findsOneWidget);
        expect(find.text('MMK 29,900'), findsWidgets);
        expect(find.text('e.g. SAVE20'), findsNothing);
        expect(find.text('Proceed to Checkout'), findsNothing);
        expect(find.text('Pay with Card / Web Checkout'), findsNothing);
      },
    );

    testWidgets(
      'disables primary checkout button while isStartingCheckout or IAP isPurchasing is active',
      (tester) async {
        PaymentConfig.platformOverride = PaymentPlatform.other;
        final stripeProduct = ProductModel(
          id: 'prod_stripe_1',
          name: 'Pro Monthly',
          description: 'Full pro access',
          price: 'USD 9.99',
          unitAmount: 999,
          currency: 'usd',
          interval: 'month',
          periodLabel: 'monthly',
          recurring: true,
          active: true,
        );

        await tester.pumpWidget(
          _wrapApp(Scaffold(body: CheckoutBottomSheet(product: stripeProduct))),
        );
        await tester.pumpAndSettle();

        AppButton proceedButton() => tester.widget<AppButton>(
          find.widgetWithText(AppButton, 'Proceed to Checkout'),
        );

        expect(proceedButton().onPressed, isNotNull);

        controller.isStartingCheckout.value = true;
        await tester.pump();
        expect(proceedButton().onPressed, isNull);

        controller.isStartingCheckout.value = false;
        await tester.pump();
        expect(proceedButton().onPressed, isNotNull);

        // IAP mode reacts to InAppPurchaseService.isPurchasing as well.
        PaymentConfig.platformOverride = PaymentPlatform.ios;
        settings.applyPublicSettings({PaymentKeys.iapIosEnabled: true});
        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: CheckoutBottomSheet(
                product: ProductModel(
                  id: 'prod_ios_busy',
                  name: 'Pro iOS',
                  description: 'iOS plan',
                  price: 'USD 9.99',
                  unitAmount: 999,
                  currency: 'usd',
                  interval: 'month',
                  periodLabel: 'monthly',
                  recurring: true,
                  active: true,
                  appStoreProductId: 'com.rex9.rexone.pro_monthly',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        AppButton iapButton() => tester.widget<AppButton>(
          find.widgetWithText(AppButton, 'Pay with App Store'),
        );

        expect(iapButton().onPressed, isNotNull);
        Get.find<InAppPurchaseService>().isPurchasing.value = true;
        await tester.pump();
        expect(iapButton().onPressed, isNull);
      },
    );
  });

  group('PaymentPage - Restore Purchases & Cross-Platform Entitlement Parity', () {
    testWidgets(
      'shows Restore Purchases button when IAP enabled and renders store management link for App Store sub',
      (tester) async {
        PaymentConfig.platformOverride = PaymentPlatform.ios;
        settings.applyPublicSettings({
          PaymentKeys.iapIosEnabled: true,
        });

        final product = ProductModel(
          id: 'prod_sub_1',
          name: 'Pro Monthly',
          description: 'Recurring pro plan',
          price: 'USD 9.99',
          unitAmount: 999,
          currency: 'usd',
          interval: 'month',
          periodLabel: 'monthly',
          recurring: true,
          active: true,
          appStoreProductId: 'com.rex9.rexone.pro_monthly',
          supportedProviders: const ['app_store'],
        );

        final appStoreSub = SubscriptionModel(
          id: 'sub_apple_1',
          status: 'active',
          productId: 'prod_sub_1',
          provider: PaymentProviders.appStore,
          currency: 'usd',
          unitAmount: 999,
          quantity: 1,
          interval: 'month',
          intervalCount: 1,
          active: true,
          canceled: false,
          scheduledForCancellation: false,
        );

        fakePayment.productsResponse = PaginatedResponse<ProductModel>(
          records: [product],
          message: 'OK',
          statusCode: 200,
          success: true,
        );
        fakePayment.subscriptionsResponse =
            PaginatedResponse<SubscriptionModel>(
              records: [appStoreSub],
              message: 'OK',
              statusCode: 200,
              success: true,
            );

        controller.products.assignAll([product]);
        controller.subscriptions.assignAll([appStoreSub]);

        await tester.pumpWidget(_wrapApp(const PaymentPage()));
        await tester.pumpAndSettle();

        expect(find.text('Restore Purchases'), findsOneWidget);
        expect(find.text('Cancel Subscription'), findsNothing);
        expect(
          find.text('Manage renewal in App Store settings.'),
          findsOneWidget,
        );
        expect(find.text('Manage in App Store'), findsOneWidget);
      },
    );

    testWidgets(
      'active Web Stripe subscription renders Active Plan Banner, disables recurring IAP Subscribe, keeps consumable purchasable, and keeps non-consumable Unlocked',
      (tester) async {
        PaymentConfig.platformOverride = PaymentPlatform.ios;
        settings.applyPublicSettings({
          PaymentKeys.iapIosEnabled: true,
        });

        final iosRecurringSku = ProductModel(
          id: 'prod_ios_monthly',
          name: 'Pro iOS Monthly',
          description: 'App Store recurring plan',
          price: 'USD 19.99',
          unitAmount: 1999,
          currency: 'usd',
          interval: 'month',
          periodLabel: 'monthly',
          recurring: true,
          active: true,
          appStoreProductId: 'com.rex9.rexone.pro_monthly',
          supportedProviders: const ['app_store'],
        );

        final consumablePack = ProductModel(
          id: 'prod_credits_pack',
          name: 'Boost Pack',
          description: 'Consumable one-time add-on',
          price: 'USD 4.99',
          unitAmount: 499,
          currency: 'usd',
          periodLabel: 'one-time',
          recurring: false,
          consumable: true,
          active: true,
          appStoreProductId: 'com.rex9.rexone.boost_pack',
          supportedProviders: const ['app_store'],
        );

        final lifetimeNonConsumable = ProductModel(
          id: 'prod_lifetime_guide',
          name: 'Founder Guide',
          description: 'One-time non-consumable unlock',
          price: 'USD 29.99',
          unitAmount: 2999,
          currency: 'usd',
          periodLabel: 'one-time',
          recurring: false,
          consumable: false,
          active: true,
          appStoreProductId: 'com.rex9.rexone.founder_guide',
          supportedProviders: const ['app_store'],
        );

        final webStripeSub = SubscriptionModel(
          id: 'sub_web_stripe_1',
          status: SubscriptionStatuses.active,
          productId: 'prod_web_stripe_only',
          provider: PaymentProviders.stripe,
          currency: 'usd',
          unitAmount: 1999,
          quantity: 1,
          interval: 'month',
          intervalCount: 1,
          currentPeriodEnd: '2027-01-15T00:00:00Z',
          active: true,
          canceled: false,
          scheduledForCancellation: false,
          productName: 'Pro Web Special',
          price: r'$19.99',
          periodLabel: 'monthly',
        );

        final unlockedAccess = AccessModel(
          id: 'acc_lifetime_1',
          status: 'active',
          productId: 'prod_lifetime_guide',
          active: true,
        );

        fakePayment.productsResponse = PaginatedResponse<ProductModel>(
          records: [iosRecurringSku, consumablePack, lifetimeNonConsumable],
          message: 'OK',
          statusCode: 200,
          success: true,
        );
        fakePayment.subscriptionsResponse = PaginatedResponse<SubscriptionModel>(
          records: [webStripeSub],
          message: 'OK',
          statusCode: 200,
          success: true,
        );
        fakePayment.accessesResponse = PaginatedResponse<AccessModel>(
          records: [unlockedAccess],
          message: 'OK',
          statusCode: 200,
          success: true,
        );

        controller.products.assignAll([
          iosRecurringSku,
          consumablePack,
          lifetimeNonConsumable,
        ]);
        controller.subscriptions.assignAll([webStripeSub]);
        controller.accesses.assignAll([unlockedAccess]);

        await tester.pumpWidget(_wrapApp(const PaymentPage()));
        await tester.pumpAndSettle();

        // Active Account Plan Banner at top of PaymentPage
        expect(find.text('Pro Web Special'), findsOneWidget);
        expect(find.text('Subscribed via Web'), findsOneWidget);
        expect(find.text('Cancel auto-renewal'), findsOneWidget);

        // Recurring App Store SKU must NOT show Subscribe Now
        await tester.scrollUntilVisible(
          find.text('Pro iOS Monthly'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Included in your active plan'), findsOneWidget);
        expect(find.text('Subscribe Now'), findsNothing);

        // Consumable one-time pack remains cleanly purchasable
        await tester.scrollUntilVisible(
          find.text('Boost Pack'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Buy Now'), findsOneWidget);

        // Non-consumable one-time unlock shows Unlocked with zero Buy Again prompt
        await tester.scrollUntilVisible(
          find.text('Founder Guide'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Unlocked'), findsOneWidget);
        expect(find.text('Buy Again'), findsNothing);
      },
    );
  });
}
