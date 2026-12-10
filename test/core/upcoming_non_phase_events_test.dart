import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/models/next_lunar_event.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  test('returns at most two future non-phase events in time order', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final state = container.read(moonStateProvider);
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

  test('keeps the next lunar phase independent from non-phase events', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final state = container.read(moonStateProvider);
    final phase = nextPhase(state);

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
  });
}
