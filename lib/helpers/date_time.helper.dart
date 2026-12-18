// lib/helpers/date_time.helper.dart
import 'package:flutter/widgets.dart';

class AppDateTime {
  const AppDateTime._();

  static DateTime? fromUtc(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value.toLocal();
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return null;
    final utc = parsed.isUtc
        ? parsed
        : DateTime.utc(
            parsed.year,
            parsed.month,
            parsed.day,
            parsed.hour,
            parsed.minute,
            parsed.second,
            parsed.millisecond,
            parsed.microsecond,
          );
    return utc.toLocal();
  }

  static String? toUtcIso(DateTime? value) => value?.toUtc().toIso8601String();

  static String get timeZoneName => DateTime.now().timeZoneName;

  static String get isoOffset {
    final offset = DateTime.now().timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final minutes = offset.inMinutes.abs();
    final hours = (minutes ~/ 60).toString().padLeft(2, '0');
    final mins = (minutes % 60).toString().padLeft(2, '0');
    return '$sign$hours:$mins';
  }

  static String get utcOffset {
    final offset = DateTime.now().timeZoneOffset;
    if (offset == Duration.zero) return 'UTC';
    final sign = offset.isNegative ? '−' : '+';
    final minutes = offset.inMinutes.abs();
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return 'UTC$sign$hours${remainder == 0 ? '' : ':${remainder.toString().padLeft(2, '0')}'}';
  }

  static String formatLocalDate(dynamic value) {
    final date = fromUtc(value);
    if (date == null) return '-';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  /// Returns whether the device is configured to display 24-hour time.
  static bool use24HourFormat([BuildContext? context]) {
    if (context != null) {
      final media = MediaQuery.maybeAlwaysUse24HourFormatOf(context);
      if (media != null) return media;
    }
    try {
      return WidgetsBinding.instance.platformDispatcher.alwaysUse24HourFormat;
    } catch (_) {
      return false;
    }
  }

  /// Formats a local wall-clock time respecting the device's 12h/24h setting
  /// (`6:30 PM` on 12h devices, `18:30` on 24h devices).
  static String formatLocalTime(
    DateTime value, {
    BuildContext? context,
    bool? alwaysUse24HourFormat,
  }) {
    final local = value.isUtc ? value.toLocal() : value;
    final use24h = alwaysUse24HourFormat ?? use24HourFormat(context);
    final minute = local.minute.toString().padLeft(2, '0');
    if (use24h) {
      final hour = local.hour.toString().padLeft(2, '0');
      return '$hour:$minute';
    }
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  /// Formats a local time range respecting the device's 12h/24h setting
  /// (`7:30 - 8:30 PM` or `11:30 AM - 12:30 PM` on 12h; `19:30 - 20:30` on 24h).
  static String formatLocalTimeRange(
    DateTime start,
    DateTime? end, {
    BuildContext? context,
    bool? alwaysUse24HourFormat,
  }) {
    final localStart = start.isUtc ? start.toLocal() : start;
    final use24h = alwaysUse24HourFormat ?? use24HourFormat(context);
    final startText = formatLocalTime(
      localStart,
      alwaysUse24HourFormat: use24h,
    );
    if (end == null) return startText;
    final localEnd = end.isUtc ? end.toLocal() : end;
    if (!localEnd.isAfter(localStart)) return startText;
    final endText = formatLocalTime(localEnd, alwaysUse24HourFormat: use24h);
    if (!use24h && (localStart.hour >= 12) == (localEnd.hour >= 12)) {
      final startNoPeriod = startText.replaceFirst(RegExp(r'\s*(AM|PM)$'), '');
      return '$startNoPeriod - $endText';
    }
    return '$startText - $endText';
  }
}
