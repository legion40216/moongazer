import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/rise_set_calculator.dart';
import 'package:moongazer/core/models/next_lunar_event.dart';

void main() {
  group('rise and set look-back', () {
    test('withRecent finds a rise or set from the look-back window', () {
      // Greenwich: consecutive rises and sets are under 20 hours apart.
      final from = DateTime.utc(2023, 1, 6, 20);
      final result = RiseSetCalculator.withRecent(from, 51.48, 0.0,
          lookBack: const Duration(hours: 20));
      final latest = [result.lastRise, result.lastSet].whereType<DateTime>();
      expect(latest, isNotEmpty);
      for (final t in latest) {
        expect(t.isAfter(from), isFalse);
        expect(from.difference(t), lessThanOrEqualTo(const Duration(hours: 20)));
      }
      // The upcoming ones are unchanged by the look-back.
      final plain = RiseSetCalculator.next(from, 51.48, 0.0);
      expect(result.nextRise, plain.nextRise);
      expect(result.nextSet, plain.nextSet);
    });
  });

  group('eventProgress', () {
    final from = DateTime.utc(2023, 1, 6, 20);
    UpcomingLunarEvent at(LunarEventKind k, Duration d) =>
        UpcomingLunarEvent(k, from.add(d));

    test('is 1 when the event arrives and 0 a full gap away', () {
      expect(eventProgress(at(LunarEventKind.moonrise, Duration.zero), from), 1);
      expect(
          eventProgress(
              at(LunarEventKind.moonrise, const Duration(hours: 24, minutes: 50)),
              from),
          0);
    });

    test('is about half way at half the gap', () {
      expect(
          eventProgress(
              at(LunarEventKind.moonset, const Duration(hours: 12, minutes: 25)),
              from),
          closeTo(.5, .001));
      expect(
          eventProgress(
              at(LunarEventKind.solarEclipse, const Duration(days: 30)), from),
          closeTo(.5, .001));
    });

    test('stays between 0 and 1', () {
      expect(
          eventProgress(at(LunarEventKind.apogee, const Duration(days: 90)), from),
          0);
      expect(
          eventProgress(
              at(LunarEventKind.apogee, const Duration(hours: -3)), from),
          1);
    });
  });

  group('phaseElongation', () {
    test('maps each phase and nothing else', () {
      expect(phaseElongation(LunarEventKind.newMoon), 0);
      expect(phaseElongation(LunarEventKind.firstQuarter), 90);
      expect(phaseElongation(LunarEventKind.fullMoon), 180);
      expect(phaseElongation(LunarEventKind.lastQuarter), 270);
      expect(phaseElongation(LunarEventKind.perigee), isNull);
      expect(phaseElongation(LunarEventKind.moonrise), isNull);
    });
  });
}
