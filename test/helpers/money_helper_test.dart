// test/helpers/money_helper_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:rexone_mobile/helpers/helpers.dart';

void main() {
  group('MoneyHelper', () {
    test('normalizes currency codes and resolves decimals and divisors', () {
      expect(MoneyHelper.normalizeCurrency('  USD '), equals('usd'));
      expect(MoneyHelper.normalizeCurrency(''), equals('usd'));
      expect(MoneyHelper.normalizeCurrency('   '), equals('usd'));

      expect(MoneyHelper.isZeroDecimal('mmk'), isTrue);
      expect(MoneyHelper.isZeroDecimal('JPY'), isTrue);
      expect(MoneyHelper.isZeroDecimal('krw'), isTrue);
      expect(MoneyHelper.isZeroDecimal('vnd'), isTrue);
      expect(MoneyHelper.isZeroDecimal('usd'), isFalse);

      expect(MoneyHelper.isThreeDecimal('kwd'), isTrue);
      expect(MoneyHelper.isThreeDecimal('BHD'), isTrue);
      expect(MoneyHelper.isThreeDecimal('usd'), isFalse);

      expect(MoneyHelper.decimalsFor('mmk'), equals(0));
      expect(MoneyHelper.decimalsFor('jpy'), equals(0));
      expect(MoneyHelper.decimalsFor('usd'), equals(2));
      expect(MoneyHelper.decimalsFor('sgd'), equals(2));
      expect(MoneyHelper.decimalsFor('kwd'), equals(3));
      expect(MoneyHelper.decimalsFor('bhd'), equals(3));
      expect(MoneyHelper.decimalsFor('  KWD  '), equals(3));
      expect(MoneyHelper.decimalsFor(''), equals(2));

      expect(MoneyHelper.divisorFor('mmk'), equals(1));
      expect(MoneyHelper.divisorFor('jpy'), equals(1));
      expect(MoneyHelper.divisorFor('usd'), equals(100));
      expect(MoneyHelper.divisorFor('sgd'), equals(100));
      expect(MoneyHelper.divisorFor('kwd'), equals(1000));
      expect(MoneyHelper.divisorFor('bhd'), equals(1000));
    });

    test('resolves clean currency symbols and ISO code fallbacks without trailing spaces', () {
      expect(MoneyHelper.symbolFor('usd'), equals(r'$'));
      expect(MoneyHelper.symbolFor('SGD'), equals(r'S$'));
      expect(MoneyHelper.symbolFor('eur'), equals('€'));
      expect(MoneyHelper.symbolFor('gbp'), equals('£'));
      expect(MoneyHelper.symbolFor('jpy'), equals('¥'));
      expect(MoneyHelper.symbolFor('mmk'), equals('Ks'));
      expect(MoneyHelper.symbolFor('aud'), equals(r'A$'));
      expect(MoneyHelper.symbolFor('cad'), equals(r'C$'));
      expect(MoneyHelper.symbolFor('hkd'), equals(r'HK$'));
      expect(MoneyHelper.symbolFor('thb'), equals('฿'));
      expect(MoneyHelper.symbolFor('inr'), equals('₹'));
      expect(MoneyHelper.symbolFor('krw'), equals('₩'));
      expect(MoneyHelper.symbolFor('vnd'), equals('₫'));
      expect(MoneyHelper.symbolFor('kwd'), equals('KWD'));
      expect(MoneyHelper.symbolFor('  CHF '), equals('CHF'));
    });

    test('resolves subunit names across currencies', () {
      expect(MoneyHelper.subunitNameFor('mmk'), equals('units'));
      expect(MoneyHelper.subunitNameFor('JPY'), equals('units'));
      expect(MoneyHelper.subunitNameFor('gbp'), equals('pence'));
      expect(MoneyHelper.subunitNameFor(' GBP '), equals('pence'));
      expect(MoneyHelper.subunitNameFor('usd'), equals('cents'));
      expect(MoneyHelper.subunitNameFor('sgd'), equals('cents'));
      expect(MoneyHelper.subunitNameFor('kwd'), equals('cents'));
    });

    test('converts minor units to major units cleanly', () {
      expect(MoneyHelper.minorToMajor(1999, 'usd'), closeTo(19.99, 0.00001));
      expect(MoneyHelper.minorToMajor(2500, 'sgd'), closeTo(25.0, 0.00001));
      expect(MoneyHelper.minorToMajor(35000, 'mmk'), closeTo(35000.0, 0.00001));
      expect(MoneyHelper.minorToMajor(500, 'jpy'), closeTo(500.0, 0.00001));
      expect(MoneyHelper.minorToMajor(1500, 'kwd'), closeTo(1.5, 0.00001));
    });

    test('converts major units to minor units without float drift', () {
      expect(MoneyHelper.majorToMinor(19.99, 'usd'), equals(1999));
      expect(MoneyHelper.majorToMinor(1.005, 'usd'), equals(101));
      expect(MoneyHelper.majorToMinor(1.15, 'usd'), equals(115));
      expect(MoneyHelper.majorToMinor(35000, 'mmk'), equals(35000));
      expect(MoneyHelper.majorToMinor(1.5, 'kwd'), equals(1500));
      expect(MoneyHelper.majorToMinor(-19.99, 'usd'), equals(-1999));
      expect(MoneyHelper.majorToMinor(0, 'usd'), equals(0));
      expect(MoneyHelper.majorToMinor(double.nan, 'usd'), equals(0));
      expect(MoneyHelper.majorToMinor(double.infinity, 'usd'), equals(0));
      expect(MoneyHelper.majorToMinor(double.negativeInfinity, 'usd'), equals(0));
    });

    test('calculates percentage discounts safely in minor units', () {
      expect(MoneyHelper.calculatePercentageDiscount(1000, 25), equals(250));
      expect(MoneyHelper.calculatePercentageDiscount(1999, 10), equals(200));
      expect(MoneyHelper.calculatePercentageDiscount(1999, 12.5), equals(250));
      expect(MoneyHelper.calculatePercentageDiscount(1000, 1.15), equals(12));
      expect(MoneyHelper.calculatePercentageDiscount(1000, 100), equals(1000));
      expect(MoneyHelper.calculatePercentageDiscount(1000, 150), equals(1000));
      expect(MoneyHelper.calculatePercentageDiscount(1000, 0), equals(0));
      expect(MoneyHelper.calculatePercentageDiscount(1000, -10), equals(0));
      expect(MoneyHelper.calculatePercentageDiscount(0, 20), equals(0));
      expect(MoneyHelper.calculatePercentageDiscount(-500, 20), equals(0));
      expect(MoneyHelper.calculatePercentageDiscount(1000, double.nan), equals(0));
      expect(MoneyHelper.calculatePercentageDiscount(1000, double.infinity), equals(0));
    });

    test('formats zero-, two-, and three-decimal amounts in symbol style', () {
      expect(MoneyHelper.format(1999, 'usd'), equals(r'$19.99'));
      expect(MoneyHelper.format(129900, 'usd'), equals(r'$1,299.00'));
      expect(MoneyHelper.format(1999, 'sgd'), equals(r'S$19.99'));
      expect(MoneyHelper.format(10000, 'mmk'), equals('Ks 10,000'));
      expect(MoneyHelper.format(3500000, 'mmk'), equals('Ks 3,500,000'));
      expect(MoneyHelper.format(500, 'jpy'), equals('¥500'));
      expect(MoneyHelper.format(12500, 'jpy'), equals('¥12,500'));
      expect(MoneyHelper.format(1500, 'kwd'), equals('KWD 1.500'));
      expect(MoneyHelper.format(1234567, 'kwd'), equals('KWD 1,234.567'));
      expect(MoneyHelper.format(-1999, 'usd'), equals(r'-$19.99'));
      expect(MoneyHelper.format(-10000, 'mmk'), equals('-Ks 10,000'));
      expect(MoneyHelper.format(0, 'usd'), equals(r'$0.00'));
      expect(MoneyHelper.format(0, 'mmk'), equals('Ks 0'));
    });

    test('formats amounts with ISO code prefix when style is code', () {
      expect(
        MoneyHelper.format(1999, 'usd', style: MoneyFormatStyle.code),
        equals('USD 19.99'),
      );
      expect(
        MoneyHelper.format(129900, 'sgd', style: MoneyFormatStyle.code),
        equals('SGD 1,299.00'),
      );
      expect(
        MoneyHelper.format(10000, 'mmk', style: MoneyFormatStyle.code),
        equals('MMK 10,000'),
      );
      expect(
        MoneyHelper.format(500, 'jpy', style: MoneyFormatStyle.code),
        equals('JPY 500'),
      );
      expect(
        MoneyHelper.format(1500, 'kwd', style: MoneyFormatStyle.code),
        equals('KWD 1.500'),
      );
      expect(
        MoneyHelper.format(-1999, 'usd', style: MoneyFormatStyle.code),
        equals('-USD 19.99'),
      );
    });

    test('formats major amounts with custom decimals, negative-zero, and non-finite safety', () {
      expect(MoneyHelper.formatMajor(19.99, 'usd'), equals(r'$19.99'));
      expect(MoneyHelper.formatMajor(1299, 'usd'), equals(r'$1,299.00'));
      expect(
        MoneyHelper.formatMajor(1299, 'usd', style: MoneyFormatStyle.code),
        equals('USD 1,299.00'),
      );
      expect(MoneyHelper.formatMajor(10000, 'mmk'), equals('Ks 10,000'));
      expect(
        MoneyHelper.formatMajor(10000, 'mmk', style: MoneyFormatStyle.code),
        equals('MMK 10,000'),
      );
      expect(MoneyHelper.formatMajor(1.5, 'kwd'), equals('KWD 1.500'));
      expect(
        MoneyHelper.formatMajor(19.995, 'usd', decimals: 3),
        equals(r'$19.995'),
      );
      expect(
        MoneyHelper.formatMajor(19.99, 'usd', decimals: 0),
        equals(r'$20'),
      );
      expect(
        MoneyHelper.formatMajor(19.99, 'usd', decimals: -2),
        equals(r'$20'),
      );
      expect(MoneyHelper.formatMajor(-19.99, 'usd'), equals(r'-$19.99'));
      expect(MoneyHelper.formatMajor(-0.0, 'usd'), equals(r'$0.00'));
      expect(MoneyHelper.formatMajor(-0.001, 'usd'), equals(r'$0.00'));
      expect(MoneyHelper.formatMajor(-0.4, 'mmk'), equals('Ks 0'));
      expect(MoneyHelper.formatMajor(double.nan, 'usd'), equals(r'$0.00'));
      expect(MoneyHelper.formatMajor(double.infinity, 'mmk'), equals('Ks 0'));
      expect(
        MoneyHelper.formatMajor(double.negativeInfinity, 'kwd'),
        equals('KWD 0.000'),
      );
      expect(MoneyHelper.formatMajor(1.005, 'usd'), equals(r'$1.01'));
      expect(MoneyHelper.formatMajor(35.855, 'usd'), equals(r'$35.86'));
    });

    test('parses non-negative minor amounts safely across int, double, string, and invalid payloads', () {
      expect(MoneyHelper.parseNonNegativeMinor(1999), equals(1999));
      expect(MoneyHelper.parseNonNegativeMinor(1999.0), equals(1999));
      expect(MoneyHelper.parseNonNegativeMinor('35000'), equals(35000));
      expect(MoneyHelper.parseNonNegativeMinor(' 1999.0 '), equals(1999));
      expect(MoneyHelper.parseNonNegativeMinor(0), equals(0));
      expect(MoneyHelper.parseNonNegativeMinor(-500), equals(0));
      expect(MoneyHelper.parseNonNegativeMinor(-12.5), equals(0));
      expect(MoneyHelper.parseNonNegativeMinor('-250'), equals(0));
      expect(MoneyHelper.parseNonNegativeMinor(double.nan), equals(0));
      expect(MoneyHelper.parseNonNegativeMinor(double.infinity), equals(0));
      expect(MoneyHelper.parseNonNegativeMinor('invalid'), equals(0));
      expect(MoneyHelper.parseNonNegativeMinor(null), equals(0));
    });
  });
}
