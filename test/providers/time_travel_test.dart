// Wiring tests: picking a date must flow clock → MoonState, and anything
// cached for the old moment (eclipses, moonrise/moonset) must never survive a
// jump. The calculators themselves are validated in the astronomy tests.

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/eclipse_calculator.dart';
import 'package:moongazer/core/astronomy/moon_calculator.dart';
import 'package:moongazer/core/astronomy/rise_set_calculator.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/core/data/cities.dart';
import 'package:moongazer/core/models/hemisphere.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DateTime fakeNow;

  setUp(() {
    // The real "now" for these tests: the instant of the original-EXE
    // screenshot we compared against. Next solar eclipse: 6 Feb 2027 (annular).
    fakeNow = DateTime.utc(2026, 12, 3, 2, 52, 17);
    SharedPreferences.setMockInitialValues({});
  });

  ProviderContainer makeContainer() {
    final c = ProviderContainer(overrides: [
      simulationClockProvider.overrideWith(
        (ref) => SimulationClockNotifier(now: () => fakeNow),
      ),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  // Let queued microtasks (the eclipse search) and the mock preferences load.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 30));

  SimulationClockNotifier clockOf(ProviderContainer c) =>
      c.read(simulationClockProvider.notifier);

  void expectNear(DateTime actual, DateTime expected, Duration tol) {
    expect(actual.difference(expected).abs() <= tol, isTrue,
        reason: 'expected $expected ±${tol.inMinutes}min, got $actual');
  }

  test('stepping a few minutes back across a moonrise shows it again',
      () async {
    final city = kCities.first; // Karachi
    final rise = RiseSetCalculator.next(
            fakeNow, city.latitude, city.longitude)
        .nextRise!;
    fakeNow = rise.add(const Duration(minutes: 2));

    final c = makeContainer();
    c.read(moonStateProvider);
    await c.read(locationProvider.notifier).useCity(city);
    await settle();
    expect(
        c.read(moonStateProvider).nextMoonrise!.isAfter(
            rise.add(const Duration(hours: 1))),
        isTrue,
        reason: 'just after the rise, the next one is about a day away');

    clockOf(c).setOffset(const Duration(minutes: -5));

    expectNear(c.read(moonStateProvider).nextMoonrise!, rise,
        const Duration(minutes: 2));
  });

  group('A picked date drives the whole MoonState', () {
    test('starts live, from the injected real time', () async {
      final c = makeContainer();
      final s = c.read(moonStateProvider);
      expect(s.clockMode, ClockMode.live);
      expect(s.isPinned, isFalse);
      expect(s.displayTime.isAtSameMomentAs(fakeNow), isTrue);
    });

    test('full moon of 6 Jan 2023 23:08 UTC shows a full moon', () async {
      final c = makeContainer();
      c.read(moonStateProvider);
      final when = DateTime.utc(2023, 1, 6, 23, 8);
      clockOf(c).jumpTo(when);

      final s = c.read(moonStateProvider);
      expect(s.isPinned, isTrue);
      expect(s.displayTime.isAtSameMomentAs(when), isTrue);
      expect(s.phase, MoonPhase.fullMoon);
      expect(s.illumination, greaterThan(0.99));
    });

    test('new moon of 8 Apr 2024 18:21 UTC shows a new moon', () async {
      final c = makeContainer();
      c.read(moonStateProvider);
      clockOf(c).jumpTo(DateTime.utc(2024, 4, 8, 18, 21));

      final s = c.read(moonStateProvider);
      expect(s.phase, MoonPhase.newMoon);
      expect(s.illumination, lessThan(0.01));
    });

    test('lunar events and apsides are relative to the picked date', () async {
      final c = makeContainer();
      c.read(moonStateProvider);
      final when = DateTime.utc(1969, 7, 20, 20, 17); // Apollo 11 landing
      clockOf(c).jumpTo(when);

      final s = c.read(moonStateProvider);
      expect(s.lastNewMoon.isBefore(when), isTrue);
      expect(s.nextNewMoon.isAfter(when), isTrue);
      expect(s.nextPerigee.isAfter(when), isTrue);
      expect(s.nextApogee.isAfter(when), isTrue);
      // The lunation that contains the date is the July 1969 one.
      expect(s.lastNewMoon.year, 1969);
      expect(s.lastNewMoon.month, 7);
    });

    test('the hemisphere setting still applies to a pinned date', () async {
      final c = makeContainer();
      c.read(moonStateProvider);
      clockOf(c).jumpTo(DateTime.utc(2024, 4, 1));
      await settle();
      final north = c.read(moonStateProvider).isNorthernHemisphere;
      await c.read(settingsProvider.notifier).setHemisphereMode(
          north ? HemisphereMode.south : HemisphereMode.north);
      expect(c.read(moonStateProvider).isNorthernHemisphere, isNot(north));
    });
  });

  group('Nothing cached for the old date survives a jump', () {
    test('eclipses are cleared at once, then recomputed for the new date',
        () async {
      final c = makeContainer();
      c.read(moonStateProvider);
      await settle();

      // Live: the next solar eclipse is the Feb 2027 annular one.
      final live = c.read(moonStateProvider);
      expect(live.nextSolarEclipse, isNotNull);
      expect(live.nextSolarEclipse!.date.year, 2027);

      clockOf(c).jumpTo(DateTime.utc(2024, 4, 1));

      // Immediately after the jump – before the new search has run – the old
      // (2027) eclipses must be gone, not shown against the wrong date.
      final right = c.read(moonStateProvider);
      expect(right.nextSolarEclipse, isNull);
      expect(right.nextLunarEclipse, isNull);

      await settle();
      final after = c.read(moonStateProvider);
      expect(after.nextSolarEclipse, isNotNull);
      expect(after.nextSolarEclipse!.type, EclipseType.total);
      expectNear(after.nextSolarEclipse!.date,
          DateTime.utc(2024, 4, 8, 18, 17), const Duration(minutes: 10));
      expect(after.nextLunarEclipse, isNotNull);
      expect(after.nextLunarEclipse!.date.isAfter(DateTime.utc(2024, 4, 1)),
          isTrue);
    });

    test('going back to live clears the pinned date\'s eclipses too',
        () async {
      final c = makeContainer();
      c.read(moonStateProvider);
      clockOf(c).jumpTo(DateTime.utc(2024, 4, 1));
      await settle();
      expect(c.read(moonStateProvider).nextSolarEclipse!.date.year, 2024);

      clockOf(c).returnToLive();
      expect(c.read(moonStateProvider).nextSolarEclipse, isNull);
      expect(c.read(moonStateProvider).isPinned, isFalse);

      await settle();
      expect(c.read(moonStateProvider).nextSolarEclipse!.date.year, 2027);
    });

    test('two quick jumps end up with eclipses for the last one', () async {
      final c = makeContainer();
      c.read(moonStateProvider);
      await settle();
      clockOf(c).jumpTo(DateTime.utc(1999, 6, 1));
      clockOf(c).jumpTo(DateTime.utc(2024, 4, 1)); // before any search ran
      await settle();
      final s = c.read(moonStateProvider);
      expect(s.nextSolarEclipse!.date.year, 2024);
      expect(s.displayTime.isAtSameMomentAs(DateTime.utc(2024, 4, 1)), isTrue);
    });

    test('moonrise/moonset are recomputed immediately for the new date',
        () async {
      final c = makeContainer();
      await c.read(locationProvider.notifier).useCity(kCities.first); // Karachi
      c.read(moonStateProvider);
      await settle();

      final live = c.read(moonStateProvider);
      expect(live.nextMoonrise, isNotNull);

      final target = DateTime.utc(2030, 6, 15, 12);
      clockOf(c).jumpTo(target);

      // No await: the values must already belong to the new date.
      final s = c.read(moonStateProvider);
      expect(s.nextMoonrise, isNotNull);
      expect(s.nextMoonset, isNotNull);
      expect(s.nextMoonrise, isNot(equals(live.nextMoonrise)));
      expect(s.nextMoonrise!.isAfter(target), isTrue);
      expect(s.nextMoonrise!.difference(target) < const Duration(days: 3),
          isTrue);
      expect(s.nextMoonset!.isAfter(target), isTrue);
      expect(s.nextMoonset!.difference(target) < const Duration(days: 3),
          isTrue);
    });

    test('a jump back into the past recomputes moonrise too', () async {
      final c = makeContainer();
      await c.read(locationProvider.notifier).useCity(kCities.first);
      c.read(moonStateProvider);
      await settle();

      final target = DateTime.utc(1969, 7, 20, 20, 17);
      clockOf(c).jumpTo(target);
      final s = c.read(moonStateProvider);
      expect(s.nextMoonrise!.isAfter(target), isTrue);
      expect(s.nextMoonrise!.difference(target) < const Duration(days: 3),
          isTrue);
    });
  });

  group('Skip Time and pinned dates together', () {
    test('skipping from a pinned date moves the displayed Moon', () async {
      final c = makeContainer();
      c.read(moonStateProvider);
      final pinned = DateTime.utc(2024, 4, 8, 12);
      clockOf(c).jumpTo(pinned);
      clockOf(c).toggleSkip();
      expect(c.read(moonStateProvider).isSkippingTime, isTrue);

      fakeNow = fakeNow.add(const Duration(seconds: 10));
      clockOf(c).tick();
      final s = c.read(moonStateProvider);
      expect(s.displayTime.isAtSameMomentAs(pinned.add(const Duration(hours: 10))),
          isTrue);
    });
  });

  group('Reminders are isolated from the displayed time', () {
    // Reminders must always be planned from the real clock; a pinned or
    // skipped date must never schedule notifications for the wrong time.
    for (final path in [
      'lib/providers/reminder_providers.dart',
      'lib/services/notification_service.dart',
      'lib/core/notifications/notification_planner.dart',
    ]) {
      test('$path never reads the simulation clock or MoonState', () {
        final src = File(path).readAsStringSync();
        expect(src.contains('simulationClockProvider'), isFalse);
        expect(src.contains('moonStateProvider'), isFalse);
      });
    }

    test('the scheduler plans from DateTime.now()', () {
      final src = File('lib/providers/reminder_providers.dart').readAsStringSync();
      expect(src.contains('DateTime.now()'), isTrue);
    });
  });
}
