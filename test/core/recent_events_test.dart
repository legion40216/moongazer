import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/eclipse_calculator.dart';
import 'package:moongazer/core/astronomy/periapsis_calculator.dart';
import 'package:moongazer/core/astronomy/rise_set_calculator.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/core/models/moon_state.dart';
import 'package:moongazer/core/models/next_lunar_event.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  var now = DateTime.utc(2023, 1, 6, 20);

  ProviderContainer makeContainer() {
    final container = ProviderContainer(
      overrides: [
        simulationClockProvider.overrideWith(
          (ref) => SimulationClockNotifier(now: () => now),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime.utc(2023, 1, 6, 20);
  });

  MoonState baseState() => makeContainer().read(moonStateProvider);

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 30));

  group('previousPhase', () {
    test('is the phase that passed within a day', () async {
      final base = baseState();
      final state =
          base.copyWith(displayTime: base.fullMoon.add(const Duration(hours: 2)));
      final phase = previousPhase(state)!;

      expect(phase.kind, LunarEventKind.fullMoon);
      expect(phase.time, base.fullMoon);
      await settle();
    });

    test('is gone after 24 hours', () async {
      final base = baseState();
      final state = base.copyWith(
          displayTime: base.fullMoon.add(const Duration(hours: 24, minutes: 1)));
      expect(previousPhase(state), isNull);
      await settle();
    });

    test('is not a phase that is still ahead', () async {
      // 20:00 on 6 Jan: the full moon is three hours away.
      expect(previousPhase(baseState())?.kind, isNot(LunarEventKind.fullMoon));
      await settle();
    });
  });

  group('previousApsis', () {
    test('is the apogee of a few hours ago', () async {
      final apogee = PeriapsisCalculator.nextApogee(DateTime.utc(2023, 1, 7));
      final state = baseState()
          .copyWith(displayTime: apogee.add(const Duration(hours: 3)));
      final event = previousApsis(state)!;

      expect(event.kind, LunarEventKind.apogee);
      expect(event.time, apogee);
      await settle();
    });

    test('is gone after 24 hours', () async {
      final apogee = PeriapsisCalculator.nextApogee(DateTime.utc(2023, 1, 7));
      final state = baseState()
          .copyWith(displayTime: apogee.add(const Duration(hours: 25)));
      expect(previousApsis(state), isNull);
      await settle();
    });

    test('previousPerigee is before, and the next one after, the query', () {
      final at = DateTime.utc(2023, 3, 15, 12);
      final before = PeriapsisCalculator.previousPerigee(at);
      expect(before.isAfter(at), isFalse);
      expect(PeriapsisCalculator.nextPerigee(at).isAfter(at), isTrue);
      expect(at.difference(before).inDays, lessThan(29));
    });
  });

  group('previousEclipse', () {
    test('is the eclipse of a day ago, then gone after three days', () async {
      final eclipse = EclipseCalculator.nextSolarEclipse(DateTime.utc(2023, 4, 1))!;
      final base = baseState();

      final soon = previousEclipse(
          base.copyWith(displayTime: eclipse.date.add(const Duration(days: 1))))!;
      expect(soon.kind, LunarEventKind.solarEclipse);
      expect(soon.time, eclipse.date);

      expect(
          previousEclipse(base.copyWith(
              displayTime: eclipse.date.add(const Duration(days: 4)))),
          isNull);
      await settle();
    });

    test('is not an eclipse that has not happened yet', () async {
      final eclipse = EclipseCalculator.nextSolarEclipse(DateTime.utc(2023, 4, 1))!;
      final state = baseState()
          .copyWith(displayTime: eclipse.date.subtract(const Duration(hours: 1)));
      expect(previousEclipse(state), isNull);
      await settle();
    });
  });

  group('previousRiseOrSet', () {
    test('picks the later of the last rise and the last set', () async {
      final t = DateTime.utc(2023, 1, 6, 20);
      final state = baseState().copyWith(
        lastMoonrise: t.subtract(const Duration(hours: 1)),
        lastMoonset: t.subtract(const Duration(hours: 5)),
      );
      expect(previousRiseOrSet(state)!.kind, LunarEventKind.moonrise);
      await settle();
    });

    test('is gone after six hours', () async {
      final t = DateTime.utc(2023, 1, 6, 20);
      final state = baseState().copyWith(
        lastMoonrise: t.subtract(const Duration(hours: 6, minutes: 1)),
      );
      expect(previousRiseOrSet(state), isNull);
      await settle();
    });

    test('is null without a location', () async {
      expect(previousRiseOrSet(baseState()), isNull);
      await settle();
    });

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

  group('recentEvents', () {
    test('is empty when nothing happened lately', () async {
      expect(recentEvents(baseState()), isEmpty);
      await settle();
    });

    test('lists newest first and at most two', () async {
      final eclipse = EclipseCalculator.nextSolarEclipse(DateTime.utc(2023, 4, 1))!;
      final c = makeContainer();
      c
          .read(simulationClockProvider.notifier)
          .jumpTo(eclipse.date.add(const Duration(hours: 2)));
      final at = c.read(moonStateProvider).displayTime;
      final state = c.read(moonStateProvider).copyWith(
            lastMoonrise: at.subtract(const Duration(hours: 1)),
          );

      final events = recentEvents(state);
      expect(events.length, kMaxRecentRows);
      expect(events.first.kind, LunarEventKind.moonrise);
      expect(events[0].time.isAfter(events[1].time), isTrue);
      await settle();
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
