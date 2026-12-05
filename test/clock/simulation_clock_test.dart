import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';

void main() {
  late DateTime fakeNow;

  setUp(() {
    fakeNow = DateTime(2026, 12, 3, 10, 30); // local
  });

  SimulationClockNotifier makeClock() {
    final c = SimulationClockNotifier(now: () => fakeNow);
    addTearDown(c.dispose);
    return c;
  }

  group('Live mode', () {
    test('starts live at the injected real time, with the timer running', () {
      final c = makeClock();
      expect(c.state.mode, ClockMode.live);
      expect(c.state.displayTime, fakeNow);
      expect(c.state.jumpCount, 0);
      expect(c.isTimerRunning, isTrue);
    });

    test('a tick follows the real clock', () {
      final c = makeClock();
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      c.tick();
      expect(c.state.displayTime, fakeNow);
      expect(c.state.mode, ClockMode.live);
    });
  });

  group('jumpTo (pinned)', () {
    test('shows exactly the chosen time and stops the timer', () {
      final c = makeClock();
      final target = DateTime(2024, 4, 8, 18, 17);
      c.jumpTo(target);
      expect(c.state.mode, ClockMode.pinned);
      expect(c.state.isPinned, isTrue);
      expect(c.state.displayTime, target);
      expect(c.state.jumpCount, 1);
      expect(c.isTimerRunning, isFalse,
          reason: 'a pinned time never moves, so no timer should run');
    });

    test('a pinned time does not move when the real clock does', () {
      final c = makeClock();
      final target = DateTime(2024, 4, 8, 18, 17);
      c.jumpTo(target);
      fakeNow = fakeNow.add(const Duration(days: 3));
      c.tick();
      expect(c.state.displayTime, target);
    });

    test('every jump bumps the jump count', () {
      final c = makeClock();
      c.jumpTo(DateTime(2030, 1, 1));
      c.jumpTo(DateTime(1999, 12, 31));
      expect(c.state.jumpCount, 2);
    });

    test('times before 1900 are clamped to the start of the range', () {
      final c = makeClock();
      c.jumpTo(DateTime.utc(1800, 1, 1));
      expect(c.state.displayTime.isAtSameMomentAs(ClockRange.first), isTrue);
    });

    test('times after 2100 are clamped to the end of the range', () {
      final c = makeClock();
      c.jumpTo(DateTime.utc(2200, 6, 1));
      expect(c.state.displayTime.isAtSameMomentAs(ClockRange.last), isTrue);
    });

    test('both ends of the range are accepted as they are', () {
      final c = makeClock();
      final early = DateTime.utc(1900, 1, 2);
      final late = DateTime.utc(2100, 12, 30);
      c.jumpTo(early);
      expect(c.state.displayTime.isAtSameMomentAs(early), isTrue);
      c.jumpTo(late);
      expect(c.state.displayTime.isAtSameMomentAs(late), isTrue);
    });
  });

  group('returnToLive', () {
    test('goes back to the real time and restarts the timer', () {
      final c = makeClock();
      c.jumpTo(DateTime(2024, 4, 8, 18, 17));
      fakeNow = fakeNow.add(const Duration(hours: 2));
      c.returnToLive();
      expect(c.state.mode, ClockMode.live);
      expect(c.state.displayTime, fakeNow);
      expect(c.state.jumpCount, 2, reason: 'pin (1) + return (2)');
      expect(c.isTimerRunning, isTrue);
    });

    test('does nothing when already live', () {
      final c = makeClock();
      final before = c.state;
      c.returnToLive();
      expect(identical(c.state, before), isTrue);
      expect(c.state.jumpCount, 0);
    });
  });

  group('Skip Time', () {
    test('from live, starts at the real time and runs 3600x', () {
      final c = makeClock();
      final start = fakeNow;
      c.toggleSkip();
      expect(c.state.mode, ClockMode.skip);
      expect(c.state.displayTime, start);
      expect(c.state.jumpCount, 0, reason: 'continuous, not a jump');

      fakeNow = fakeNow.add(const Duration(seconds: 10));
      c.tick();
      expect(c.state.displayTime, start.add(const Duration(hours: 10)));
    });

    test('from a pinned date, fast-forwards from that date', () {
      final c = makeClock();
      final pinned = DateTime(2024, 4, 8, 12);
      c.jumpTo(pinned);
      c.toggleSkip();
      expect(c.state.mode, ClockMode.skipPinned);
      expect(c.state.isPinned, isTrue);
      expect(c.state.isSkipping, isTrue);
      expect(c.state.displayTime, pinned);
      expect(c.state.jumpCount, 1, reason: 'continuous, not a jump');
      expect(c.isTimerRunning, isTrue);

      fakeNow = fakeNow.add(const Duration(seconds: 10));
      c.tick();
      expect(c.state.displayTime, pinned.add(const Duration(hours: 10)));
    });

    test('2× and 3× change the rate without jumping the displayed time', () {
      final c = makeClock();
      final start = fakeNow;
      c.toggleSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime, start.add(const Duration(hours: 2)));

      final beforeChange = c.state.displayTime;
      c.setAccelerationMultiplier(2);
      expect(c.state.displayTime, beforeChange);
      expect(c.state.accelerationMultiplier, 2);

      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime, beforeChange.add(const Duration(hours: 4)));

      c.setAccelerationMultiplier(3);
      expect(c.state.displayTime, beforeChange.add(const Duration(hours: 4)));
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime, beforeChange.add(const Duration(hours: 10)));
    });

    test('acceleration speed is retained when paused on a custom date', () {
      final c = makeClock();
      c.jumpTo(DateTime(2024, 4, 8, 12));
      c.toggleSkip();
      c.setAccelerationMultiplier(3);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      final acceleratedMoment = DateTime(2024, 4, 8, 18);

      c.toggleSkip();
      expect(c.state.isPinned, isTrue);
      expect(c.state.isSkipping, isFalse);
      expect(c.state.displayTime, DateTime(2024, 4, 8, 12),
          reason: 'cancelling acceleration restores the selected starting time');
      expect(c.state.accelerationMultiplier, 3);
    });

    test('pausing acceleration keeps the selected custom date', () {
      final c = makeClock();
      final pinned = DateTime(2024, 4, 8, 12);
      c.jumpTo(pinned);
      c.toggleSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      final acceleratedMoment = pinned.add(const Duration(hours: 3));

      c.toggleSkip();
      expect(c.state.mode, ClockMode.pinned);
      expect(c.state.isPinned, isTrue);
      expect(c.state.isSkipping, isFalse);
      expect(c.state.displayTime, pinned,
          reason: 'cancelling acceleration restores the selected starting time');
      expect(c.isTimerRunning, isFalse);
    });

    test('pause freezes skip-only time and resume continues from that moment', () {
      final c = makeClock();
      final start = fakeNow;
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 4));
      c.tick();
      final pausedAt = start.add(const Duration(hours: 4));

      c.pauseSkip();
      expect(c.state.isAccelerationPaused, isTrue);
      expect(c.state.mode, ClockMode.paused);
      expect(c.state.hasAcceleration, isTrue);
      expect(c.state.displayTime, pausedAt);
      expect(c.isTimerRunning, isFalse);

      fakeNow = fakeNow.add(const Duration(minutes: 5));
      c.tick();
      expect(c.state.displayTime, pausedAt);

      c.resumeSkip();
      expect(c.state.isSkipping, isTrue);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime, pausedAt.add(const Duration(hours: 2)));
    });

    test('pause and resume preserve a selected custom date', () {
      final c = makeClock();
      final selected = DateTime(2024, 4, 8, 12);
      c.jumpTo(selected);
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      final pausedAt = selected.add(const Duration(hours: 3));

      c.pauseSkip();
      expect(c.state.mode, ClockMode.pausedPinned);
      expect(c.state.isPinned, isTrue);
      expect(c.state.displayTime, pausedAt);

      fakeNow = fakeNow.add(const Duration(minutes: 1));
      c.tick();
      expect(c.state.displayTime, pausedAt);

      c.resumeSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime, pausedAt.add(const Duration(hours: 2)));

      c.stopSkip();
      expect(c.state.mode, ClockMode.pinned);
      expect(c.state.displayTime, selected,
          reason: 'pause and resume do not change the rollback point');
    });


    test('cancelling after changing speed restores the original session start', () {
      final c = makeClock();
      final selected = DateTime(2030, 6, 1, 9);
      c.jumpTo(selected);
      c.startSkip();

      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      c.setAccelerationMultiplier(3);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();

      c.stopSkip();
      expect(c.state.displayTime, selected);
      expect(c.state.isPinned, isTrue);
      expect(c.state.hasAcceleration, isFalse);
    });

    test('changing the custom date during acceleration changes the rollback point', () {
      final c = makeClock();
      final firstSelection = DateTime(2030, 6, 1, 9);
      final secondSelection = DateTime(2031, 7, 2, 14);
      c.jumpTo(firstSelection);
      c.startSkip();

      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      c.jumpTo(secondSelection);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();

      c.stopSkip();
      expect(c.state.displayTime, secondSelection);
      expect(c.state.isPinned, isTrue);
      expect(c.state.hasAcceleration, isFalse);
    });

    test('stop after a skip-only simulation returns to live time', () {
      final c = makeClock();
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      c.stopSkip();
      expect(c.state.mode, ClockMode.live);
      expect(c.state.displayTime, fakeNow);
    });

    test('stop preserves a separately selected custom date', () {
      final c = makeClock();
      final selected = DateTime(2024, 4, 8, 12);
      c.jumpTo(selected);
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      c.stopSkip();
      expect(c.state.mode, ClockMode.pinned);
      expect(c.state.displayTime, selected);
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.jumpCount, 2,
          reason: 'pinning and rolling back are both time discontinuities');
    });

    test('toggling off returns to the real time as a jump', () {
      final c = makeClock();
      c.toggleSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 30));
      c.tick();
      c.toggleSkip();
      expect(c.state.mode, ClockMode.live);
      expect(c.state.displayTime, fakeNow);
      expect(c.state.jumpCount, 1);
    });


    test('selecting the current minute while pinned clears the custom date', () {
      final c = makeClock();
      c.jumpTo(DateTime(2024, 4, 8, 12));
      c.jumpTo(fakeNow);
      expect(c.state.mode, ClockMode.live);
      expect(c.state.isPinned, isFalse);
      expect(c.state.displayTime, fakeNow);
      expect(c.state.jumpCount, 2);
      expect(c.isTimerRunning, isTrue);
    });

    test('selecting the current minute while skipping clears the pin but keeps acceleration', () {
      final c = makeClock();
      c.jumpTo(DateTime(2024, 4, 8, 12));
      c.toggleSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      c.jumpTo(fakeNow);
      expect(c.state.mode, ClockMode.skip);
      expect(c.state.isPinned, isFalse);
      expect(c.state.isSkipping, isTrue);
      expect(c.state.displayTime, fakeNow);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime, fakeNow.subtract(const Duration(seconds: 2)).add(const Duration(hours: 2)));
    });

    test('selecting the current minute while already live is a no-op', () {
      final c = makeClock();
      final before = c.state;
      c.jumpTo(fakeNow);
      expect(identical(c.state, before), isTrue);
      expect(c.state.jumpCount, 0);
    });

    test('cannot run past the end of the supported range', () {
      final c = makeClock();
      c.jumpTo(DateTime(2100, 12, 31, 12));
      c.toggleSkip();
      fakeNow = fakeNow.add(const Duration(hours: 1)); // 3600 simulated hours
      c.tick();
      expect(c.state.displayTime.isAtSameMomentAs(ClockRange.last), isTrue);
    });
  });
}
