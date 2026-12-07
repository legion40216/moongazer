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

    test('changing the rate does not jump the displayed time', () {
      final c = makeClock();
      final start = fakeNow;
      c.toggleSkip();
      expect(c.state.rate, AccelerationRate.hour);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime, start.add(const Duration(hours: 2)));

      final beforeChange = c.state.displayTime;
      c.setAccelerationRate(AccelerationRate.day);
      expect(c.state.displayTime, beforeChange);
      expect(c.state.rate, AccelerationRate.day);

      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      final afterDay = beforeChange.add(const Duration(days: 2));
      expect(c.state.displayTime, afterDay);

      c.setAccelerationRate(AccelerationRate.week);
      expect(c.state.displayTime, afterDay);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime, afterDay.add(const Duration(days: 14)));

      c.setAccelerationRate(AccelerationRate.minute);
      fakeNow = fakeNow.add(const Duration(seconds: 10));
      c.tick();
      expect(c.state.displayTime,
          afterDay.add(const Duration(days: 14, minutes: 10)));
    });

    test('the presets are 1 minute, 1 hour, 1 day and 1 week per second', () {
      expect(AccelerationRate.values.map((r) => r.secondsPerSecond),
          [60, 3600, 86400, 604800]);
      expect(AccelerationRate.standard, AccelerationRate.hour,
          reason: 'the original Skip Time speed');
    });

    test('a rate cannot be chosen unless acceleration is on', () {
      final c = makeClock();
      c.setAccelerationRate(AccelerationRate.week);
      expect(c.state.rate, AccelerationRate.hour);
    });

    test('the chosen rate is remembered after returning to live', () {
      final c = makeClock();
      c.toggleSkip();
      c.setAccelerationRate(AccelerationRate.day);
      c.toggleSkip(); // stop -> live
      expect(c.state.isLive, isTrue);
      c.toggleSkip();
      expect(c.state.rate, AccelerationRate.day);
    });

    test('cancelling after a speed change restores the selected custom date', () {
      final c = makeClock();
      c.jumpTo(DateTime(2024, 4, 8, 12));
      c.toggleSkip();
      c.setAccelerationRate(AccelerationRate.week);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      c.toggleSkip();
      expect(c.state.isPinned, isTrue);
      expect(c.state.isSkipping, isFalse);
      expect(c.state.displayTime, DateTime(2024, 4, 8, 12),
          reason: 'cancelling acceleration restores the selected starting time');
      expect(c.state.rate, AccelerationRate.week);
    });

    test('cancelling acceleration keeps the selected custom date pinned', () {
      final c = makeClock();
      final pinned = DateTime(2024, 4, 8, 12);
      c.jumpTo(pinned);
      c.toggleSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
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
      c.setAccelerationRate(AccelerationRate.week);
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


    test('picking the current minute is an ordinary pick, not a reset', () {
      final c = makeClock();
      c.jumpTo(fakeNow);
      expect(c.state.isPinned, isTrue);
      expect(c.state.displayTime, fakeNow);
      expect(c.state.jumpCount, 1);
      expect(c.isTimerRunning, isFalse, reason: 'a selected time is frozen');
    });

    test('picking the current minute while accelerating keeps the speed', () {
      final c = makeClock();
      c.toggleSkip();
      c.setAccelerationRate(AccelerationRate.day);
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      c.jumpTo(fakeNow);
      expect(c.state.isPinned, isTrue);
      expect(c.state.isSkipping, isTrue);
      expect(c.state.rate, AccelerationRate.day);
      expect(c.state.displayTime, fakeNow);
    });

    test('removing the date while accelerating restarts from the real time', () {
      final c = makeClock();
      c.jumpTo(DateTime(2024, 4, 8, 12));
      c.toggleSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      c.clearCustomDateTime();
      expect(c.state.isPinned, isFalse);
      expect(c.state.isSkipping, isTrue, reason: 'only the date is removed');
      expect(c.state.displayTime, fakeNow);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime,
          fakeNow.subtract(const Duration(seconds: 2)).add(const Duration(hours: 2)));
      // Stop now returns to live (there is no date to go back to).
      c.stopSkip();
      expect(c.state.isLive, isTrue);
    });

    test('returnToLive resets a paused simulation to the current real time', () {
      final c = makeClock();
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 4));
      c.tick();
      final pausedAt = c.state.displayTime;
      c.pauseSkip();

      fakeNow = fakeNow.add(const Duration(minutes: 2));
      c.returnToLive();

      expect(c.state.isLive, isTrue);
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.isAccelerationPaused, isFalse);
      expect(c.state.displayTime, fakeNow);
      expect(c.state.displayTime, isNot(pausedAt));
      expect(c.isTimerRunning, isTrue);
    });

    test('returnToLive clears the date and the acceleration together', () {
      final c = makeClock();
      c.jumpTo(DateTime(2024, 4, 8, 12));
      c.toggleSkip();
      c.returnToLive();
      expect(c.state.isLive, isTrue);
      expect(c.state.displayTime, fakeNow);
      expect(c.isTimerRunning, isTrue);
    });

    test('a week per second cannot pass the end of the range', () {
      final c = makeClock();
      c.jumpTo(DateTime(2100, 12, 1));
      c.toggleSkip();
      c.setAccelerationRate(AccelerationRate.week);
      fakeNow = fakeNow.add(const Duration(seconds: 10));
      c.tick();
      expect(c.state.displayTime.isAtSameMomentAs(ClockRange.last), isTrue);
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
