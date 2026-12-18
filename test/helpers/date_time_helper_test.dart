import 'package:flutter_test/flutter_test.dart';
import 'package:rexone_mobile/helpers/date_time.helper.dart';

void main() {
  group('AppDateTime', () {
    test('treats zone-less API timestamps as UTC before local display', () {
      final actual = AppDateTime.fromUtc('2026-09-02T14:30:00');

      expect(actual, isNotNull);
      expect(actual!.toUtc(), DateTime.utc(2026, 9, 2, 14, 30));
    });

    test('serializes local values as UTC ISO 8601', () {
      final local = DateTime(2026, 9, 2, 14, 30);

      expect(AppDateTime.toUtcIso(local), local.toUtc().toIso8601String());
    });

    test('exposes the device timezone and UTC offset', () {
      expect(AppDateTime.timeZoneName, isNotEmpty);
      expect(AppDateTime.utcOffset, startsWith('UTC'));
    });

    test('formats local wall-clock times and ranges in both 12h and 24h systems', () {
      final morning = DateTime(2026, 12, 18, 10, 0);
      final morningEnd = DateTime(2026, 12, 18, 11, 0);
      final crossStart = DateTime(2026, 12, 18, 11, 30);
      final crossEnd = DateTime(2026, 12, 18, 13, 0);
      final evening = DateTime(2026, 12, 18, 19, 30);
      final midnight = DateTime(2026, 12, 18, 0, 5);
      final noon = DateTime(2026, 12, 18, 12, 15);

      expect(
        AppDateTime.formatLocalTime(morning, alwaysUse24HourFormat: true),
        '10:00',
      );
      expect(
        AppDateTime.formatLocalTime(morning, alwaysUse24HourFormat: false),
        '10:00 AM',
      );
      expect(
        AppDateTime.formatLocalTime(evening, alwaysUse24HourFormat: false),
        '7:30 PM',
      );
      expect(
        AppDateTime.formatLocalTime(midnight, alwaysUse24HourFormat: false),
        '12:05 AM',
      );
      expect(
        AppDateTime.formatLocalTime(noon, alwaysUse24HourFormat: false),
        '12:15 PM',
      );
      expect(
        AppDateTime.formatLocalTimeRange(
          morning,
          morningEnd,
          alwaysUse24HourFormat: false,
        ),
        '10:00 - 11:00 AM',
      );
      expect(
        AppDateTime.formatLocalTimeRange(
          crossStart,
          crossEnd,
          alwaysUse24HourFormat: false,
        ),
        '11:30 AM - 1:00 PM',
      );
      expect(
        AppDateTime.formatLocalTimeRange(
          morning,
          morningEnd,
          alwaysUse24HourFormat: true,
        ),
        '10:00 - 11:00',
      );
    });
  });
}
