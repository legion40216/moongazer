import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/services/time_zone_service.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  group('localDayBounds', () {
    test('returns plain UTC DateTimes that compare equal both ways', () {
      final b = TimeZoneService.localDayBounds(
          DateTime.utc(2026, 10, 8, 12), 'Asia/Karachi');
      final expected = DateTime.utc(2026, 10, 7, 19);
      expect(b.startUtc, isNot(isA<tz.TZDateTime>()));
      expect(b.endUtc, isNot(isA<tz.TZDateTime>()));
      expect(b.startUtc.isUtc, isTrue);
      expect(b.startUtc == expected, isTrue);
      expect(expected == b.startUtc, isTrue);
    });

    test('an ordinary day is 24 h from local midnight to local midnight', () {
      // Karachi is UTC+5 all year.
      final b = TimeZoneService.localDayBounds(
          DateTime.utc(2026, 10, 8, 12), 'Asia/Karachi');
      expect(b.startUtc, DateTime.utc(2026, 10, 7, 19));
      expect(b.endUtc, DateTime.utc(2026, 10, 8, 19));
    });

    test('the day rolls over at local midnight, not UTC midnight', () {
      // 20:00Z is already 01:00 on the 9th in Karachi.
      final b = TimeZoneService.localDayBounds(
          DateTime.utc(2026, 10, 8, 20), 'Asia/Karachi');
      expect(b.startUtc, DateTime.utc(2026, 10, 8, 19));
      expect(b.endUtc, DateTime.utc(2026, 10, 9, 19));
    });

    test('spring-forward day is 23 h', () {
      // London, 29 Mar 2026: clocks go forward at 01:00Z.
      final b = TimeZoneService.localDayBounds(
          DateTime.utc(2026, 3, 29, 12), 'Europe/London');
      expect(b.startUtc, DateTime.utc(2026, 3, 29));
      expect(b.endUtc, DateTime.utc(2026, 3, 29, 23));
      expect(b.endUtc.difference(b.startUtc), const Duration(hours: 23));
    });

    test('fall-back day is 25 h', () {
      // London, 25 Oct 2026: clocks go back at 01:00Z.
      final b = TimeZoneService.localDayBounds(
          DateTime.utc(2026, 10, 25, 12), 'Europe/London');
      expect(b.startUtc, DateTime.utc(2026, 10, 24, 23));
      expect(b.endUtc, DateTime.utc(2026, 10, 26));
      expect(b.endUtc.difference(b.startUtc), const Duration(hours: 25));
    });

    test('an unknown zone name falls back to the device zone', () {
      final t = DateTime.utc(2026, 10, 8, 12);
      final unknown = TimeZoneService.localDayBounds(t, 'Not/AZone');
      final device = TimeZoneService.localDayBounds(t, null);
      expect(unknown.startUtc, device.startUtc);
      expect(unknown.endUtc, device.endUtc);
    });

    test('the window always contains the instant it was asked about', () {
      for (final zone in [null, 'Asia/Karachi', 'Pacific/Auckland', 'America/St_Johns']) {
        final t = DateTime.utc(2026, 6, 15, 23, 30);
        final b = TimeZoneService.localDayBounds(t, zone);
        expect(b.startUtc.isAfter(t), isFalse, reason: '$zone');
        expect(b.endUtc.isAfter(t), isTrue, reason: '$zone');
      }
    });
  });
}
