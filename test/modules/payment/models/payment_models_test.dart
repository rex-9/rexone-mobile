// test/modules/payment/models/payment_models_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:rexone_mobile/modules/payment/models/models.dart';

void main() {
  group('ProductModel', () {
    test('parses free product correctly', () {
      final json = {
        'id': 'prod_free_1',
        'name': 'Free Course',
        'description': 'A free course',
        'price': 'Free',
        'unit_amount': 0,
        'currency': 'usd',
        'interval': null,
        'period_label': 'One-time purchase',
        'recurring': false,
        'active': true,
        'free': true,
      };

      final product = ProductModel.fromJson(json);

      expect(product.id, 'prod_free_1');
      expect(product.name, 'Free Course');
      expect(product.unitAmount, 0);
      expect(product.price, 'Free');
      expect(product.formattedPrice, 'Free');
      expect(product.isFree, true);
      expect(product.recurring, false);
      expect(product.active, true);
    });

    test('parses paid product correctly', () {
      final json = {
        'id': 'prod_paid_1',
        'name': 'Pro Plan',
        'description': 'Monthly subscription',
        'price': 'USD 10.00',
        'unit_amount': 1000,
        'currency': 'usd',
        'interval': 'month',
        'period_label': 'monthly',
        'recurring': true,
        'active': true,
        'free': false,
      };

      final product = ProductModel.fromJson(json);

      expect(product.id, 'prod_paid_1');
      expect(product.unitAmount, 1000);
      expect(product.formattedPrice, r'$10.00');
      expect(product.isFree, false);
      expect(product.recurring, true);
    });
    test('parses omnichannel product correctly across Stripe, Google Play, and App Store', () {
      final json = {
        'id': 'prod_omni_1',
        'name': 'Pro Subscription',
        'description': 'Cross-platform pro access',
        'price': 'USD 9.99',
        'unit_amount': 999,
        'currency': 'usd',
        'interval': 'month',
        'period_label': 'monthly',
        'recurring': true,
        'active': true,
        'free': false,
        'consumable': false,
        'stripe_product_id': 'prod_stripe_1',
        'stripe_price_id': 'price_stripe_1',
        'google_play_product_id': 'com.rex9.rexone.pro_play',
        'app_store_product_id': 'com.rex9.rexone.pro_store',
        'supported_providers': ['stripe', 'google_play', 'app_store'],
      };

      final product = ProductModel.fromJson(json);

      expect(product.id, 'prod_omni_1');
      expect(product.consumable, isFalse);
      expect(product.stripeProductId, 'prod_stripe_1');
      expect(product.stripePriceId, 'price_stripe_1');
      expect(product.googlePlayProductId, 'com.rex9.rexone.pro_play');
      expect(product.appStoreProductId, 'com.rex9.rexone.pro_store');
      expect(product.supportedProviders, containsAll(['stripe', 'google_play', 'app_store']));
      expect(product.supportsStripe, isTrue);
      expect(product.recurring, isTrue);
      expect(product.isFree, isFalse);
    });

    test('parses store-only consumable product and normalizes blank SKU IDs', () {
      final product = ProductModel.fromJson({
        'id': 'prod_store_only_1',
        'name': '100 Credits Pack',
        'description': 'Consumable credits',
        'price': 'USD 4.99',
        'unit_amount': 499,
        'currency': 'usd',
        'period_label': 'One-time purchase',
        'recurring': false,
        'active': true,
        'free': false,
        'consumable': true,
        'stripe_product_id': '   ',
        'stripe_price_id': '',
        'google_play_product_id': 'com.rex9.rexone.credits_100',
        'app_store_product_id': 'com.rex9.rexone.credits_100_ios',
        'supported_providers': ['google_play', 'app_store'],
      });
      expect(product.consumable, isTrue);
      expect(product.stripeProductId, isNull);
      expect(product.stripePriceId, isNull);
      expect(product.supportsStripe, isFalse);
      expect(product.googlePlayProductId, 'com.rex9.rexone.credits_100');
      expect(product.appStoreProductId, 'com.rex9.rexone.credits_100_ios');
    });

    test('formats fallback price via MoneyHelper across zero-, two-, and three-decimal currencies', () {
      final mmkProduct = ProductModel.fromJson({
        'id': 'prod_mmk',
        'name': 'MMK Pack',
        'unit_amount': 35000,
        'currency': 'mmk',
      });
      final kwdProduct = ProductModel.fromJson({
        'id': 'prod_kwd',
        'name': 'KWD Pack',
        'unit_amount': 1500,
        'currency': 'kwd',
      });
      final usdProduct = ProductModel.fromJson({
        'id': 'prod_usd',
        'name': 'USD Pack',
        'unit_amount': 1999,
        'currency': 'usd',
      });

      expect(mmkProduct.price, equals('Ks 35,000'));
      expect(mmkProduct.formattedPrice, equals('Ks 35,000'));
      expect(kwdProduct.price, equals('KWD 1.500'));
      expect(kwdProduct.formattedPrice, equals('KWD 1.500'));
      expect(usdProduct.price, equals(r'$19.99'));
      expect(usdProduct.formattedPrice, equals(r'$19.99'));
    });

    test('clamps negative amounts, parses double payloads, and normalizes currency codes', () {
      final negativeProduct = ProductModel.fromJson({
        'id': 'prod_neg',
        'name': 'Negative Guard',
        'unit_amount': -500,
        'currency': '  USD  ',
      });
      final doubleProduct = ProductModel.fromJson({
        'id': 'prod_double',
        'name': 'Double Minor',
        'unit_amount': 1999.0,
        'currency': '',
      });

      expect(negativeProduct.unitAmount, equals(0));
      expect(negativeProduct.isFree, isTrue);
      expect(negativeProduct.currency, equals('usd'));
      expect(negativeProduct.formattedPrice, equals('Free'));

      expect(doubleProduct.unitAmount, equals(1999));
      expect(doubleProduct.isFree, isFalse);
      expect(doubleProduct.currency, equals('usd'));
      expect(doubleProduct.formattedPrice, equals(r'$19.99'));
    });
  });

  group('PurchaseModel', () {
    test('parses purchase with universal provider fields and formats via MoneyHelper', () {
      final purchase = PurchaseModel.fromJson({
        'id': 'pur_123',
        'product_id': 'prod_play_1',
        'unit_amount': 299,
        'currency': 'usd',
        'paid': true,
        'status': 'succeeded',
        'product_name': 'Gems Pack',
        'created_at': '2026-09-28T00:00:00Z',
        'provider': 'google_play',
        'provider_payment_id': 'GPA.1234-5678-9012',
      });

      expect(purchase.id, 'pur_123');
      expect(purchase.productId, 'prod_play_1');
      expect(purchase.paid, isTrue);
      expect(purchase.provider, 'google_play');
      expect(purchase.providerPaymentId, 'GPA.1234-5678-9012');
      expect(purchase.formattedAmount, r'$2.99');
    });
  });

  group('SubscriptionModel', () {
    test('parses universal provider subscription fields', () {
      final subscription = SubscriptionModel.fromJson({
        'id': 'sub_123',
        'product_id': 'prod_appstore_1',
        'status': 'active',
        'provider': 'app_store',
        'provider_subscription_id': 'sub_ios_999',
        'provider_price_id': 'price_monthly_ios',
        'currency': 'usd',
        'unit_amount': 999,
        'quantity': 1,
        'interval': 'month',
        'interval_count': 1,
        'current_period_start': '2026-09-01T00:00:00Z',
        'current_period_end': '2026-10-01T00:00:00Z',
        'started_at': '2026-09-01T00:00:00Z',
        'active': true,
        'canceled': false,
        'scheduled_for_cancellation': false,
      });

      expect(subscription.provider, 'app_store');
      expect(subscription.providerSubscriptionId, 'sub_ios_999');
      expect(subscription.providerPriceId, 'price_monthly_ios');
      expect(subscription.isActive, isTrue);
      expect(subscription.isAppStore, isTrue);
      expect(subscription.isInApp, isTrue);
      expect(subscription.isStripe, isFalse);
    });

    test('parses the subscription item price snapshot', () {
      final subscription = SubscriptionModel.fromJson({
        'id': 'subscription_1',
        'product_id': 'product_1',
        'status': 'active',
        'provider': 'stripe',
        'provider_subscription_id': 'sub_1',
        'provider_price_id': 'price_1',
        'currency': 'usd',
        'unit_amount': 2500,
        'quantity': 2,
        'interval': 'month',
        'interval_count': 1,
        'current_period_start': '2026-09-01T00:00:00Z',
        'current_period_end': '2026-10-01T00:00:00Z',
        'started_at': '2026-09-01T00:00:00Z',
        'active': true,
        'canceled': false,
        'scheduled_for_cancellation': false,
      });

      expect(subscription.providerSubscriptionId, 'sub_1');
      expect(subscription.providerPriceId, 'price_1');
      expect(subscription.unitAmount, 2500);
      expect(subscription.quantity, 2);
      expect(subscription.interval, 'month');
      expect(subscription.intervalCount, 1);
      expect(subscription.startedAt, '2026-09-01T00:00:00Z');
      expect(subscription.formattedPrice, r'$25.00');
    });

    test('resolves nested product name and zero-decimal formattedPrice', () {
      final subscription = SubscriptionModel.fromJson({
        'id': 'sub_mmk_1',
        'product_id': 'prod_mmk_1',
        'status': 'active',
        'provider': 'stripe',
        'currency': 'mmk',
        'unit_amount': 35000,
        'product': {
          'id': 'prod_mmk_1',
          'name': 'Myanmar Pro',
          'unit_amount': 35000,
          'currency': 'mmk',
        },
      });

      expect(subscription.productName, equals('Myanmar Pro'));
      expect(subscription.product?.name, equals('Myanmar Pro'));
      expect(subscription.formattedPrice, equals('Ks 35,000'));
    });

    test('handles string/negative amounts, invalid counts, and normalizes currency safely', () {
      final subscription = SubscriptionModel.fromJson({
        'id': 'sub_edge_1',
        'product_id': 'prod_1',
        'status': 'active',
        'currency': '  SGD  ',
        'unit_amount': '2500',
        'quantity': '0',
        'interval_count': -2,
      });
      final negativeSub = SubscriptionModel.fromJson({
        'id': 'sub_edge_2',
        'product_id': 'prod_1',
        'status': 'active',
        'currency': '',
        'unit_amount': -999,
      });

      expect(subscription.currency, equals('sgd'));
      expect(subscription.unitAmount, equals(2500));
      expect(subscription.quantity, equals(1));
      expect(subscription.intervalCount, equals(1));
      expect(subscription.formattedPrice, equals(r'S$25.00'));

      expect(negativeSub.currency, equals('usd'));
      expect(negativeSub.unitAmount, equals(0));
      expect(negativeSub.formattedPrice, isEmpty);
    });
  });

  group('AccessModel', () {
    test('parses active access correctly', () {
      final json = {
        'id': 'acc_123',
        'status': 'active',
        'granted_at': '2026-09-01T00:00:00Z',
        'expires_at': null,
        'product_id': 'prod_free_1',
        'product_name': 'Free Course',
        'days_remaining': null,
        'active': true,
      };

      final access = AccessModel.fromJson(json);

      expect(access.id, 'acc_123');
      expect(access.productId, 'prod_free_1');
      expect(access.status, 'active');
      expect(access.active, true);
      expect(access.productName, 'Free Course');
    });

    test('parses revoked access with timestamps', () {
      final json = {
        'id': 'acc_456',
        'status': 'revoked',
        'granted_at': '2026-08-01T00:00:00Z',
        'revoked_at': '2026-08-15T12:00:00Z',
        'expires_at': null,
        'product_id': 'prod_free_1',
        'product_name': 'Free Course',
        'days_remaining': null,
        'active': false,
      };

      final access = AccessModel.fromJson(json);

      expect(access.id, 'acc_456');
      expect(access.status, 'revoked');
      expect(access.active, false);
      expect(access.revokedAt, '2026-08-15T12:00:00Z');
    });
  });
}
