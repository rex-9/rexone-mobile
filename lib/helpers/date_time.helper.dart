// lib/helpers/date_time.helper.dart
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:rexone_mobile/locales/app_locales.dart';
import 'package:rexone_mobile/locales/app_translations.dart';
import 'package:timeago/timeago.dart' as timeago;

class AppDateTime {
  const AppDateTime._();

  static bool _timeagoRegistered = false;

  static void _ensureTimeagoRegistered() {
    if (_timeagoRegistered) return;
    timeago.setLocaleMessages('my', timeago.MyMessages());
    _timeagoRegistered = true;
  }

  static String _resolveLocaleCode([String? locale]) {
    final explicit = locale?.trim().toLowerCase();
    if (explicit != null && explicit.isNotEmpty) {
      return explicit.startsWith('my') ? 'my' : 'en';
    }
    final getLang = Get.locale?.languageCode.toLowerCase();
    if (getLang != null && getLang.isNotEmpty) {
      return getLang.startsWith('my') ? 'my' : 'en';
    }
    try {
      final platformLang =
          WidgetsBinding.instance.platformDispatcher.locale.languageCode
              .toLowerCase();
      return platformLang.startsWith('my') ? 'my' : 'en';
    } catch (_) {
      return 'en';
    }
  }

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

  static DateTime? _toLocalDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value.isUtc ? value.toLocal() : value;
    return fromUtc(value);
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

  static String formatShortDate(DateTime value, {bool includeWeekday = true}) {
    final local = value.isUtc ? value.toLocal() : value;
    final date = DateFormat.MMMd().format(local);
    if (!includeWeekday) return date;
    return DateFormat('EEE, MMM d').format(local);
  }

  /// Formats a human-readable calendar date (`Dec 12` or `Jan 16, 2027`).
  static String formatHumanDate(
    dynamic value, {
    DateTime? now,
    String? locale,
    bool alwaysIncludeYear = false,
  }) {
    final local = _toLocalDateTime(value);
    if (local == null) return '-';
    final clock = now != null
        ? (now.isUtc ? now.toLocal() : now)
        : DateTime.now();
    if (!alwaysIncludeYear && local.year == clock.year) {
      return DateFormat.MMMd().format(local);
    }
    return DateFormat.yMMMd().format(local);
  }

  /// Formats a local calendar day relatively (`Today`, `Yesterday`, `Tomorrow`,
  /// `2 days ago`..`6 days ago`, `in 2 days`..`in 6 days`), falling back to
  /// `formatHumanDate` (`Dec 12` / `Jan 16, 2027`) when 7+ days away.
  static String formatRelativeDate(
    dynamic value, {
    DateTime? now,
    String? locale,
  }) {
    final local = _toLocalDateTime(value);
    if (local == null) return '';
    _ensureTimeagoRegistered();
    final lang = _resolveLocaleCode(locale);
    final clock = now != null
        ? (now.isUtc ? now.toLocal() : now)
        : DateTime.now();
    final today = DateTime(clock.year, clock.month, clock.day);
    final target = DateTime(local.year, local.month, local.day);
    final dayDiff = today.difference(target).inDays;

    if (dayDiff == 0) {
      return AppTranslations.translate(
        AppLocales.common.today,
        localeCode: lang,
      );
    }
    if (dayDiff == 1) {
      return AppTranslations.translate(
        AppLocales.common.yesterday,
        localeCode: lang,
      );
    }
    if (dayDiff == -1) {
      return AppTranslations.translate(
        AppLocales.common.tomorrow,
        localeCode: lang,
      );
    }

    final todayMidday = DateTime(today.year, today.month, today.day, 12);
    if (dayDiff >= 2 && dayDiff <= 6) {
      return timeago.format(
        todayMidday.subtract(Duration(days: dayDiff)),
        clock: todayMidday,
        locale: lang,
      );
    }
    if (dayDiff <= -2 && dayDiff >= -6) {
      return AppTranslations.translate(
        AppLocales.common.inDays,
        localeCode: lang,
        params: {'count': '${-dayDiff}'},
      );
    }

    return formatHumanDate(local, now: clock, locale: lang);
  }

  /// Formats a relative calendar date paired with local wall-clock time
  /// (`Today · 5:00 PM`, `Yesterday · 10:30 AM`, `Jan 16, 2027 · 18:30`).
  static String formatRelativeDateTime(
    dynamic value, {
    BuildContext? context,
    bool? alwaysUse24HourFormat,
    DateTime? now,
    String? locale,
  }) {
    final local = _toLocalDateTime(value);
    if (local == null) return '-';
    final datePart = formatRelativeDate(local, now: now, locale: locale);
    final timePart = formatLocalTime(
      local,
      context: context,
      alwaysUse24HourFormat: alwaysUse24HourFormat,
    );
    return '$datePart · $timePart';
  }

  /// Formats a past timestamp using `timeago` for < 7 days (`5 minutes ago`,
  /// `2 hours ago`, `3 days ago`), falling back to `formatRelativeDate` for
  /// older or future timestamps.
  static String formatTimeAgo(
    dynamic value, {
    DateTime? now,
    String? locale,
  }) {
    final local = _toLocalDateTime(value);
    if (local == null) return '';
    _ensureTimeagoRegistered();
    final lang = _resolveLocaleCode(locale);
    final clock = now != null
        ? (now.isUtc ? now.toLocal() : now)
        : DateTime.now();
    final diff = clock.difference(local);
    if (!diff.isNegative && diff.inDays < 7) {
      return timeago.format(local, clock: clock, locale: lang);
    }
    return formatRelativeDate(local, now: clock, locale: lang);
  }

  static String formatLocalDate(
    dynamic value, {
    DateTime? now,
    String? locale,
  }) {
    final local = _toLocalDateTime(value);
    if (local == null) return '-';
    return formatRelativeDate(local, now: now, locale: locale);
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
