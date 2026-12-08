import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/moon_calculator.dart';
import 'package:moongazer/core/astronomy/phase_calendar.dart';

void main() {
  // Principal phases from an independent ephemeris (Astronomy Engine), UTC.
  const reference = <String, List<(PhaseEventType, String)>>{
    '2026-12': [
      (PhaseEventType.lastQuarter, '2026-12-01T06:09:14Z'),
      (PhaseEventType.newMoon, '2026-12-09T00:52:31Z'),
      (PhaseEventType.firstQuarter, '2026-12-17T05:43:14Z'),
      (PhaseEventType.fullMoon, '2026-12-24T01:28:45Z'),
      (PhaseEventType.lastQuarter, '2026-12-30T19:00:07Z'),
    ],
    '2024-04': [
      (PhaseEventType.lastQuarter, '2024-04-02T03:15:19Z'),
      (PhaseEventType.newMoon, '2024-04-08T18:21:25Z'),
      (PhaseEventType.firstQuarter, '2024-04-15T19:13:45Z'),
      (PhaseEventType.fullMoon, '2024-04-23T23:49:38Z'),
    ],
    '1969-07': [
      (PhaseEventType.lastQuarter, '1969-07-06T13:17:29Z'),
      (PhaseEventType.newMoon, '1969-07-14T14:12:02Z'),
      (PhaseEventType.firstQuarter, '1969-07-22T12:10:06Z'),
      (PhaseEventType.fullMoon, '1969-07-29T02:45:35Z'),
    ],
  };

  group('Principal phases land on the right day and moment', () {
    reference.forEach((key, expected) {
      test(key, () {
        final parts = key.split('-');
        final days = PhaseCalendar.month(int.parse(parts[0]), int.parse(parts[1]));
        final found = [for (final d in days) if (d.event != null) d];

        expect(found.length, expected.length, reason: 'events in $key');
        for (var i = 0; i < expected.length; i++) {
          final (type, iso) = expected[i];
          final want = DateTime.parse(iso);
          expect(found[i].event, type, reason: 'event $i of $key');
          final off = found[i].eventTime!.difference(want).abs();
          expect(off <= const Duration(minutes: 6), isTrue,
              reason: '$type: off by ${off.inSeconds}s');
          // The calendar day is the local day of the exact moment.
          expect(found[i].date.day, found[i].eventTime!.day);
          expect(found[i].date.month, found[i].eventTime!.month);
        }
      });
    });
  });

  group('Every day of a month', () {
    test('has the right number of days, in order', () {
      expect(PhaseCalendar.month(2026, 12).length, 31);
      expect(PhaseCalendar.month(2026, 2).length, 28);
      expect(PhaseCalendar.month(2024, 2).length, 29);
      expect(PhaseCalendar.month(2100, 2).length, 28); // 2100 is not a leap year
      expect(PhaseCalendar.month(1900, 2).length, 28);
      final days = PhaseCalendar.month(2026, 12);
      for (var i = 0; i < days.length; i++) {
        expect(days[i].date, DateTime(2026, 12, i + 1));
      }
    });

    test('the Moon advances about 8-18 degrees per 24 hours', () {
      final days = PhaseCalendar.month(2026, 12);

      // Ordinary days are sampled at local noon, while principal phase days
      // are sampled at the exact event time. Compare angular movement over
      // the actual elapsed time so a phase shortly after midnight is not
      // incorrectly treated as a full 24-hour interval.
      DateTime sampleTime(CalendarDay day) =>
          day.eventTime ?? DateTime(day.date.year, day.date.month, day.date.day, 12);

      for (var i = 1; i < days.length; i++) {
        final elapsed = sampleTime(days[i]).difference(sampleTime(days[i - 1]));
        final step = (days[i].elongation - days[i - 1].elongation + 360) % 360;
        final degreesPer24Hours =
            step * Duration(hours: 24).inMicroseconds / elapsed.inMicroseconds;
        expect(degreesPer24Hours, inInclusiveRange(8, 18),
            reason: 'day ${i + 1}: $step degrees over $elapsed '
                '($degreesPer24Hours degrees per 24 hours)');
      }
    });

    test('event days show the exact shape of that phase', () {
      for (final d in PhaseCalendar.month(2026, 12)) {
        switch (d.event) {
          case PhaseEventType.newMoon:
            expect(d.illumination, lessThan(0.01));
          case PhaseEventType.fullMoon:
            expect(d.illumination, greaterThan(0.99));
          case PhaseEventType.firstQuarter:
          case PhaseEventType.lastQuarter:
            expect(d.illumination, inInclusiveRange(0.45, 0.55));
          case null:
            break;
        }
      }
    });

    test('phase names agree with the illumination', () {
      for (final d in PhaseCalendar.month(2026, 12)) {
        if (d.phase == MoonPhase.waxingCrescent ||
            d.phase == MoonPhase.waningCrescent) {
          expect(d.illumination, lessThan(0.5), reason: '${d.date}');
        }
        if (d.phase == MoonPhase.waxingGibbous ||
            d.phase == MoonPhase.waningGibbous) {
          expect(d.illumination, greaterThan(0.5), reason: '${d.date}');
        }
      }
    });
  });

  test('the ends of the supported range work', () {
    expect(PhaseCalendar.month(1900, 1).length, 31);
    expect(PhaseCalendar.month(2100, 12).length, 31);
    expect(PhaseCalendar.month(1900, 1).any((d) => d.event != null), isTrue);
    expect(PhaseCalendar.month(2100, 12).any((d) => d.event != null), isTrue);
  });
}
