import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/eclipse_calculator.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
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

  test('returns only future non-phase, non-rise/set events in time order', () {
    final state = makeContainer().read(moonStateProvider);
    final events = upcomingNonPhaseEvents(state);

    expect(events.length, lessThanOrEqualTo(2));
    for (var i = 0; i < events.length; i++) {
      expect(events[i].time.isAfter(state.displayTime), isTrue);
      expect(
        events[i].kind,
        isNot(anyOf(
          LunarEventKind.newMoon,
          LunarEventKind.firstQuarter,
          LunarEventKind.fullMoon,
          LunarEventKind.lastQuarter,
          LunarEventKind.moonrise,
          LunarEventKind.moonset,
        )),
      );
      if (i > 0) {
        expect(events[i - 1].time.isBefore(events[i].time), isTrue);
      }
    }
  });

  test('keeps the next phase independent from non-phase events', () {
    final state = makeContainer().read(moonStateProvider);
    final phase = nextPhase(state);
    final upcoming = upcomingNonPhaseEvents(state);

    expect(phase, isNotNull);
    expect(
      phase!.kind,
      anyOf(
        LunarEventKind.newMoon,
        LunarEventKind.firstQuarter,
        LunarEventKind.fullMoon,
        LunarEventKind.lastQuarter,
      ),
    );
    expect(
      upcoming.every((event) => !{
        LunarEventKind.newMoon,
        LunarEventKind.firstQuarter,
        LunarEventKind.fullMoon,
        LunarEventKind.lastQuarter,
      }.contains(event.kind)),
      isTrue,
    );
  });

  test('an eclipse at the full-moon instant appears in both concepts', () {
    final base = makeContainer().read(moonStateProvider);
    final fullMoon = base.fullMoon;
    final state = base.copyWith(
      nextSolarEclipse: EclipseEvent(
        date: fullMoon,
        isSolar: true,
        type: EclipseType.total,
      ),
      // Keep the eclipse among the two earliest non-phase events.
      nextPerigee: fullMoon.add(const Duration(days: 2)),
      nextApogee: fullMoon.add(const Duration(days: 3)),
    );

    final phase = nextPhase(state)!;
    final upcoming = upcomingNonPhaseEvents(state);

    expect(phase.kind, LunarEventKind.fullMoon);
    expect(phase.time, fullMoon);
    expect(
      upcoming,
      contains(
        isA<UpcomingLunarEvent>()
            .having((event) => event.kind, 'kind', LunarEventKind.solarEclipse)
            .having((event) => event.time, 'time', fullMoon),
      ),
    );
    expect(
      upcoming.any((event) => event.kind == LunarEventKind.fullMoon),
      isFalse,
      reason: 'the eclipse is a separate event even when it coincides with a phase',
    );
  });
}
