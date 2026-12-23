// lib/helpers/money.helper.dart
import '../constants/payment.constants.dart';

/// Display prefix style for formatted monetary amounts.
enum MoneyFormatStyle { symbol, code }

/// Single source of truth for currency precision, symbols, and money formatting.
class MoneyHelper {
  const MoneyHelper._();

  static const Set<String> zeroDecimalCurrencies = {
    'bif',
    'clp',
    'djf',
    'gnf',
    'jpy',
    'kmf',
    'krw',
    'mga',
    'mmk',
    'pyg',
    'rwf',
    'ugx',
    'vnd',
    'vuv',
    'xaf',
    'xof',
    'xpf',
  };

  static const Set<String> threeDecimalCurrencies = {
    'bhd',
    'jod',
    'kwd',
    'omr',
    'tnd',
  };

  static const Map<String, String> _symbols = {
    'usd': r'$',
    'sgd': r'S$',
    'eur': '€',
    'gbp': '£',
    'jpy': '¥',
    'mmk': 'Ks',
    'aud': r'A$',
    'cad': r'C$',
    'hkd': r'HK$',
    'thb': '฿',
    'inr': '₹',
    'krw': '₩',
    'vnd': '₫',
  };

  static final RegExp _trailingAsciiLetter = RegExp(r'[A-Za-z]$');
  static final RegExp _nonZeroDigit = RegExp(r'[1-9]');

  /// Normalizes an ISO currency code to trimmed lowercase (defaults to `'usd'`).
  static String normalizeCurrency(String currency) {
    final normalized = currency.trim().toLowerCase();
    return normalized.isEmpty ? PaymentCurrencies.usd : normalized;
  }

  /// Returns true when [currency] has no fractional minor units (e.g. MMK, JPY).
  static bool isZeroDecimal(String currency) =>
      zeroDecimalCurrencies.contains(normalizeCurrency(currency));

  /// Returns true when [currency] uses 3 decimal places (e.g. KWD, BHD).
  static bool isThreeDecimal(String currency) =>
      threeDecimalCurrencies.contains(normalizeCurrency(currency));

  /// Returns the decimal precision (`0`, `2`, or `3`) for [currency].
  static int decimalsFor(String currency) {
    final code = normalizeCurrency(currency);
    if (zeroDecimalCurrencies.contains(code)) return 0;
    if (threeDecimalCurrencies.contains(code)) return 3;
    return 2;
  }

  /// Returns the minor-unit divisor (`1`, `100`, or `1000`) for [currency].
  static int divisorFor(String currency) {
    switch (decimalsFor(currency)) {
      case 0:
        return 1;
      case 3:
        return 1000;
      default:
        return 100;
    }
  }

  /// Returns the clean display symbol for [currency] without trailing spaces,
  /// falling back to the uppercase ISO code (e.g. `'KWD'`).
  static String symbolFor(String currency) {
    final code = normalizeCurrency(currency);
    return _symbols[code] ?? code.toUpperCase();
  }

  /// Returns the subunit label for [currency] (`'units'`, `'pence'`, or `'cents'`).
  static String subunitNameFor(String currency) {
    final code = normalizeCurrency(currency);
    if (zeroDecimalCurrencies.contains(code)) return 'units';
    if (code == 'gbp') return 'pence';
    return 'cents';
  }

  /// Converts an integer amount in smallest/minor units into major currency units.
  static double minorToMajor(int amountMinor, String currency) {
    final divisor = divisorFor(currency);
    if (divisor == 1) return amountMinor.toDouble();
    return amountMinor / divisor;
  }

  /// Converts a major currency amount into smallest/minor integer units.
  static int majorToMinor(num amountMajor, String currency) {
    if (!amountMajor.isFinite || amountMajor == 0) return 0;
    final scaled = amountMajor * divisorFor(currency);
    if (!scaled.isFinite) return 0;
    return double.parse(scaled.toStringAsFixed(6)).round();
  }

  /// Parses a JSON monetary amount in minor units into a non-negative integer.
  /// Handles integer, finite floating-point, and numeric string payloads safely.
  static int parseNonNegativeMinor(Object? value) {
    if (value is int) return value < 0 ? 0 : value;
    if (value is num) {
      if (!value.isFinite || value <= 0) return 0;
      return double.parse(value.toStringAsFixed(6)).round();
    }
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) return 0;
    final asInt = int.tryParse(text);
    if (asInt != null) return asInt < 0 ? 0 : asInt;
    final asDouble = double.tryParse(text);
    if (asDouble == null || !asDouble.isFinite || asDouble <= 0) return 0;
    return double.parse(asDouble.toStringAsFixed(6)).round();
  }

  /// Calculates a percentage discount in minor units, clamped to `[0, amountMinor]`.
  static int calculatePercentageDiscount(int amountMinor, num percent) {
    if (amountMinor <= 0 || !percent.isFinite || percent <= 0) return 0;
    if (percent >= 100) return amountMinor;
    final rawDiscount = amountMinor * percent / 100;
    return double.parse(
      rawDiscount.toStringAsFixed(6),
    ).round().clamp(0, amountMinor);
  }

  /// Formats a whole integer with ASCII comma thousands separators (`9900` -> `'9,900'`).
  static String withThousandsSeparator(int value) {
    final negative = value < 0;
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
    }
    return '${negative ? '-' : ''}$buffer';
  }

  static String _prefixFor(String code, MoneyFormatStyle style) {
    if (style == MoneyFormatStyle.code) {
      return '${code.toUpperCase()} ';
    }
    final symbol = symbolFor(code);
    final separator = _trailingAsciiLetter.hasMatch(symbol) ? ' ' : '';
    return '$symbol$separator';
  }

  /// Formats [amountMinor] (in smallest currency units) for display.
  ///
  /// Uses integer division and remainder so precision never drifts for
  /// zero-, two-, or three-decimal currencies.
  static String format(
    int amountMinor,
    String currency, {
    MoneyFormatStyle style = MoneyFormatStyle.symbol,
  }) {
    final code = normalizeCurrency(currency);
    final decimals = decimalsFor(code);
    final isNegative = amountMinor < 0;
    final absoluteMinor = amountMinor.abs();

    final String formattedNumber;
    if (decimals == 0) {
      formattedNumber = withThousandsSeparator(absoluteMinor);
    } else {
      final divisor = divisorFor(code);
      final wholePart = absoluteMinor ~/ divisor;
      final fractionPart = (absoluteMinor % divisor).toString().padLeft(
        decimals,
        '0',
      );
      formattedNumber = '${withThousandsSeparator(wholePart)}.$fractionPart';
    }

    final prefix = _prefixFor(code, style);
    return '${isNegative ? '-' : ''}$prefix$formattedNumber';
  }

  /// Formats [amountMajor] (in major currency units) for display.
  ///
  /// Treats non-finite values as zero and suppresses negative signs when
  /// the rounded output displays all zero digits (preventing `-$0.00`).
  static String formatMajor(
    num amountMajor,
    String currency, {
    MoneyFormatStyle style = MoneyFormatStyle.symbol,
    int? decimals,
  }) {
    final safeAmount = amountMajor.isFinite ? amountMajor : 0;
    final code = normalizeCurrency(currency);
    final resolvedDecimals = (decimals ?? decimalsFor(code)).clamp(0, 20);
    if (resolvedDecimals <= 6 && safeAmount.abs() <= 1e12) {
      var scale = 1;
      for (var i = 0; i < resolvedDecimals; i++) {
        scale *= 10;
      }
      final scaled = safeAmount * scale;
      final roundedUnits = double.parse(scaled.toStringAsFixed(6)).round();
      final isNegative = roundedUnits < 0;
      final absoluteUnits = roundedUnits.abs();
      final String formattedNumber;
      if (resolvedDecimals == 0) {
        formattedNumber = withThousandsSeparator(absoluteUnits);
      } else {
        final wholePart = absoluteUnits ~/ scale;
        final fractionPart = (absoluteUnits % scale).toString().padLeft(
          resolvedDecimals,
          '0',
        );
        formattedNumber = '${withThousandsSeparator(wholePart)}.$fractionPart';
      }
      final prefix = _prefixFor(code, style);
      return '${isNegative ? '-' : ''}$prefix$formattedNumber';
    }
    final fixed = safeAmount.abs().toStringAsFixed(resolvedDecimals);
    final parts = fixed.split('.');
    final wholeDigits = parts[0];
    final fractionDigits = parts.length > 1 ? parts[1] : null;
    final wholeInteger = int.tryParse(wholeDigits);
    final formattedWhole = wholeInteger != null
        ? withThousandsSeparator(wholeInteger)
        : wholeDigits;
    final formattedNumber = fractionDigits != null
        ? '$formattedWhole.$fractionDigits'
        : formattedWhole;
    final isZeroDisplay = !_nonZeroDigit.hasMatch(fixed);
    final isNegative = safeAmount < 0 && !isZeroDisplay;
    final prefix = _prefixFor(code, style);
    return '${isNegative ? '-' : ''}$prefix$formattedNumber';
  }
}
