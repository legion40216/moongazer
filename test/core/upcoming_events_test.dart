import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/eclipse_calculator.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/core/data/cities.dart';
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

  EclipseEvent solarIn(MoonState s, Duration d) => EclipseEvent(
        date: s.displayTime.add(d),
        isSolar: true,
        type: EclipseType.total,
      );

  Set<LunarEventKind> kinds(List<UpcomingLunarEvent> events) =>
      events.map((e) => e.kind).toSet();

  const phaseKinds = {
    LunarEventKind.newMoon,
    LunarEventKind.firstQuarter,
    LunarEventKind.fullMoon,
    LunarEventKind.lastQuarter,
  };

  group('upcomingEvents', () {
    test('without a location or a near eclipse, lists only the next apsis', () {
      final state = baseState();
      final events = upcomingEvents(state);

      expect(events.map((e) => e.kind), [LunarEventKind.apogee]);
      expect(events.single.time, state.nextApogee);
    });

    test('never lists a phase', () {
      final state = baseState().copyWith(
        nextSolarEclipse: solarIn(baseState(), const Duration(days: 3)),
      );
      expect(kinds(upcomingEvents(state)).intersection(phaseKinds), isEmpty);
    });

    test('lists an eclipse within 60 days, in time order with the apsis', () {
      final base = baseState();
      final state = base.copyWith(
          nextSolarEclipse: solarIn(base, const Duration(hours: 3)));
      final events = upcomingEvents(state);

      expect(events.map((e) => e.kind),
          [LunarEventKind.solarEclipse, LunarEventKind.apogee]);
      for (var i = 1; i < events.length; i++) {
        expect(events[i - 1].time.isBefore(events[i].time), isTrue);
      }
    });

    test('leaves out an eclipse more than 60 days away', () {
      final base = baseState();
      final far = base.copyWith(
          nextSolarEclipse: solarIn(base, const Duration(days: 61)));
      final edge = base.copyWith(
          nextSolarEclipse: solarIn(base, const Duration(days: 60)));

      expect(kinds(upcomingEvents(far)), isNot(contains(LunarEventKind.solarEclipse)));
      expect(kinds(upcomingEvents(edge)), contains(LunarEventKind.solarEclipse));
    });

    test('picks the sooner of a solar and a lunar eclipse', () {
      final base = baseState();
      final state = base.copyWith(
        nextSolarEclipse: solarIn(base, const Duration(days: 20)),
        nextLunarEclipse: EclipseEvent(
          date: base.displayTime.add(const Duration(days: 10)),
          isSolar: false,
          type: EclipseType.total,
        ),
      );
      expect(nextEclipse(state)!.kind, LunarEventKind.lunarEclipse);
      expect(kinds(upcomingEvents(state)).where((k) =>
          k == LunarEventKind.solarEclipse || k == LunarEventKind.lunarEclipse),
          hasLength(1));
    });

    test('an eclipse at the full moon instant is not the phase', () {
      final base = baseState();
      final state = base.copyWith(
        nextSolarEclipse: EclipseEvent(
          date: base.fullMoon,
          isSolar: true,
          type: EclipseType.total,
        ),
      );
      expect(nextPhase(state)!.kind, LunarEventKind.fullMoon);
      expect(kinds(upcomingEvents(state)), contains(LunarEventKind.solarEclipse));
      expect(kinds(upcomingEvents(state)), isNot(contains(LunarEventKind.fullMoon)));
    });

    test('adds the next moonrise or moonset once a location is set', () async {
      SharedPreferences.setMockInitialValues(
          {'location': kCities.first.toLocation().encode()});
      final c = makeContainer();
      final state = c.read(moonStateProvider)
          .copyWith(location: kCities.first.toLocation(),
              nextMoonrise: DateTime.utc(2023, 1, 6, 22),
              nextMoonset: DateTime.utc(2023, 1, 7, 9));
      final events = upcomingEvents(state);

      expect(events.first.kind, LunarEventKind.moonrise);
      expect(events.first.time, DateTime.utc(2023, 1, 6, 22));
      expect(events.length, 2);
      await Future<void>.delayed(const Duration(milliseconds: 30));
    });

    test('shows at most kMaxUpcomingRows', () {
      final base = baseState();
      final state = base.copyWith(
        nextMoonrise: DateTime.utc(2023, 1, 6, 22),
        nextSolarEclipse: solarIn(base, const Duration(days: 2)),
      );
      expect(upcomingEvents(state).length, lessThanOrEqualTo(kMaxUpcomingRows));
      expect(upcomingEvents(state).length, 3);
    });
  });

  group('eventEmphasis', () {
    UpcomingLunarEvent eclipseIn(Duration d) => UpcomingLunarEvent(
        LunarEventKind.solarEclipse, DateTime.utc(2023, 1, 6, 20).add(d));
    final from = DateTime.utc(2023, 1, 6, 20);

    test('is normal beyond a week', () {
      expect(eventEmphasis(eclipseIn(const Duration(days: 30)), from),
          EventEmphasis.normal);
      expect(eventEmphasis(eclipseIn(const Duration(days: 7, minutes: 1)), from),
          EventEmphasis.normal);
    });

    test('is soon within a week', () {
      expect(eventEmphasis(eclipseIn(const Duration(days: 7)), from),
          EventEmphasis.soon);
      expect(eventEmphasis(eclipseIn(const Duration(hours: 25)), from),
          EventEmphasis.soon);
    });

    test('is imminent within 24 hours', () {
      expect(eventEmphasis(eclipseIn(const Duration(hours: 24)), from),
          EventEmphasis.imminent);
      expect(eventEmphasis(eclipseIn(const Duration(minutes: 5)), from),
          EventEmphasis.imminent);
    });

    test('is always normal for events that are not eclipses', () {
      final apogee = UpcomingLunarEvent(
          LunarEventKind.apogee, from.add(const Duration(hours: 2)));
      expect(eventEmphasis(apogee, from), EventEmphasis.normal);
    });
  });
}
