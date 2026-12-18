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

    test('the speeds are 1x, then 1 minute, hour, day and week per second', () {
      expect(AccelerationRate.values.map((r) => r.secondsPerSecond),
          [1, 60, 3600, 86400, 604800]);
      expect(AccelerationRate.standard, AccelerationRate.hour,
          reason: 'the original Skip Time speed');
    });

    test('a rate cannot be chosen while live', () {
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
      expect(c.state.rate, AccelerationRate.real,
          reason: 'back on the date, Resume is normal speed again');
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

    test('choosing another date drops the earlier session', () {
      final c = makeClock();
      c.jumpTo(DateTime(2030, 6, 1, 9));
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();

      final second = DateTime(2031, 7, 2, 14);
      c.jumpTo(second);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();

      expect(c.state.displayTime, second);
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

    test('picking a date while time is running stops there', () {
      final c = makeClock();
      c.toggleSkip();
      c.setAccelerationRate(AccelerationRate.day);
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      c.jumpTo(fakeNow);
      expect(c.state.mode, ClockMode.pinned);
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.rate, AccelerationRate.real);
      expect(c.state.displayTime, fakeNow);
      expect(c.isTimerRunning, isFalse);
    });

    test('clearing a date during Skip cancels acceleration and returns to Live', () {
      final c = makeClock();
      c.jumpTo(DateTime(2024, 4, 8, 12));
      c.toggleSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      c.returnToLive();
      expect(c.state.isPinned, isFalse);
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.isLive, isTrue);
      expect(c.state.displayTime, fakeNow);
      expect(c.isTimerRunning, isTrue);
    });

    test('Pause and Play control normal Live playback', () {
      final c = makeClock();
      final start = fakeNow;
      c.pause();
      expect(c.state.isLivePaused, isTrue);
      expect(c.state.displayTime, start);
      expect(c.isTimerRunning, isFalse);
      fakeNow = fakeNow.add(const Duration(minutes: 2));
      c.tick();
      expect(c.state.displayTime, start);
      c.play();
      expect(c.state.isLivePlayback, isTrue);
      expect(c.state.displayTime, start,
          reason: 'Play resumes from the frozen moment, not current real time');
      expect(c.isTimerRunning, isTrue);
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      c.tick();
      expect(c.state.displayTime, start.add(const Duration(seconds: 5)));
      c.pause();
      expect(c.state.isLivePaused, isTrue);
      expect(c.state.displayTime, start.add(const Duration(seconds: 5)));
    });

    test('Stop after Skip from Live Paused restores the frozen moment', () {
      final c = makeClock();
      final frozen = fakeNow;
      c.pause();
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      c.tick();
      expect(c.state.displayTime, frozen.add(const Duration(hours: 5)));
      c.stopSkip();
      expect(c.state.isLivePaused, isTrue);
      expect(c.state.displayTime, frozen);
      expect(c.isTimerRunning, isFalse);
    });

    test('backgrounding pauses Skip without losing its rollback origin', () {
      final c = makeClock();
      final origin = fakeNow;
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 4));
      c.tick();
      final pausedAt = origin.add(const Duration(hours: 4));
      c.onBackground();
      expect(c.state.isAccelerationPaused, isTrue);
      expect(c.state.displayTime, pausedAt);
      fakeNow = fakeNow.add(const Duration(minutes: 1));
      c.onForeground();
      expect(c.state.displayTime, pausedAt);
      c.stopSkip();
      expect(c.state.isLive, isTrue);
      expect(c.state.displayTime, fakeNow);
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

    test('Skip from normal-speed playback stops at its saved origin', () {
      final c = makeClock();
      final origin = fakeNow;
      c.pause();
      c.play();
      fakeNow = fakeNow.add(const Duration(seconds: 10));
      c.tick();
      final skipOrigin = origin.add(const Duration(seconds: 10));
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      c.stopSkip();
      expect(c.state.isLivePaused, isTrue);
      expect(c.state.displayTime, skipOrigin);
      expect(c.isTimerRunning, isFalse);
    });

    test('returnToLive resets normal live playback to actual current time', () {
      final c = makeClock();
      final frozen = fakeNow;
      c.pause();
      fakeNow = fakeNow.add(const Duration(minutes: 2));
      c.play();
      expect(c.state.isLivePlayback, isTrue);
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      c.tick();
      expect(c.state.displayTime, frozen.add(const Duration(seconds: 5)));
      c.returnToLive();
      expect(c.state.isLive, isTrue);
      expect(c.state.displayTime, fakeNow);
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

  group('startSkipAt', () {
    test('starts Skip Time at the chosen rate from live', () {
      final c = makeClock();
      c.startSkipAt(AccelerationRate.day);
      expect(c.state.isFast, isTrue);
      expect(c.state.isSkipping, isTrue);
      expect(c.state.rate, AccelerationRate.day);

      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime,
          DateTime(2026, 12, 3, 10, 30).add(const Duration(days: 2)));
    });

    test('starts from the selected date and keeps it as the restore point', () {
      final c = makeClock();
      final selected = DateTime(2024, 4, 8, 12);
      c.jumpTo(selected);
      c.startSkipAt(AccelerationRate.minute);
      expect(c.state.isFast, isTrue);
      expect(c.state.isPinned, isTrue);
      expect(c.state.rate, AccelerationRate.minute);

      c.stopSkip();
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.isPinned, isTrue);
    });

    test('changes the rate while running without moving the time', () {
      final c = makeClock();
      c.startSkipAt(AccelerationRate.hour);
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      final before = c.state.displayTime;

      c.startSkipAt(AccelerationRate.week);
      expect(c.state.rate, AccelerationRate.week);
      expect(c.state.isSkipping, isTrue);
      expect(c.state.displayTime, before);
    });

    test('resumes a paused run at the chosen rate', () {
      final c = makeClock();
      c.startSkipAt(AccelerationRate.hour);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      c.pauseSkip();
      expect(c.state.isAccelerationPaused, isTrue);

      c.startSkipAt(AccelerationRate.day);
      expect(c.state.isAccelerationPaused, isFalse);
      expect(c.state.isSkipping, isTrue);
      expect(c.state.rate, AccelerationRate.day);
    });

    test('normal speed is not a Skip speed', () {
      final c = makeClock();
      c.startSkipAt(AccelerationRate.real);
      expect(c.state.isFast, isFalse);
      expect(c.state.hasAcceleration, isFalse);
    });
  });

  group('Standard speed', () {
    test('live time already runs at standard speed', () {
      final c = makeClock();
      expect(c.state.isStandardSpeed, isTrue);
      c.playAtStandard();
      expect(c.state.isLive, isTrue);
      expect(c.state.hasAcceleration, isFalse);
    });

    test('a picked date plays forward at 1x and stays picked', () {
      final c = makeClock();
      final picked = DateTime(2024, 4, 8, 12);
      c.jumpTo(picked);
      expect(c.state.isStandardSpeed, isFalse, reason: 'held still');

      c.playAtStandard();
      expect(c.state.isStandardSpeed, isTrue);
      expect(c.state.isLivePlayback, isTrue);
      expect(c.state.isPinned, isTrue);
      expect(c.state.selectedMoment, picked);

      fakeNow = fakeNow.add(const Duration(seconds: 90));
      c.tick();
      expect(c.state.displayTime, picked.add(const Duration(seconds: 90)));
    });

    test('a future date runs at 1x the same way', () {
      final c = makeClock();
      final picked = DateTime(2031, 7, 1, 9);
      c.jumpTo(picked);
      c.playAtStandard();
      fakeNow = fakeNow.add(const Duration(minutes: 5));
      c.tick();
      expect(c.state.displayTime, picked.add(const Duration(minutes: 5)));
    });

    test('from a Skip session it keeps the moment and drops to 1x', () {
      final c = makeClock();
      final picked = DateTime(2024, 4, 8, 12);
      c.jumpTo(picked);
      c.startSkipAt(AccelerationRate.hour);
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      final atSwitch = picked.add(const Duration(hours: 3));
      expect(c.state.displayTime, atSwitch);

      c.playAtStandard();
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.isFast, isFalse);
      expect(c.state.isStandardSpeed, isTrue);
      expect(c.state.isPinned, isTrue);
      expect(c.state.selectedMoment, picked);
      expect(c.state.displayTime, atSwitch, reason: 'the time does not jump');

      fakeNow = fakeNow.add(const Duration(seconds: 10));
      c.tick();
      expect(c.state.displayTime, atSwitch.add(const Duration(seconds: 10)));
    });

    test('from a Skip session that began live it does not return to now', () {
      final c = makeClock();
      c.startSkipAt(AccelerationRate.day);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      final atSwitch = c.state.displayTime;
      expect(atSwitch.isAfter(fakeNow), isTrue);

      c.playAtStandard();
      expect(c.state.isLive, isFalse);
      expect(c.state.isLivePlayback, isTrue);
      expect(c.state.displayTime, atSwitch);
    });

    test('Stop still rolls back where Standard does not', () {
      final stopped = makeClock();
      final picked = DateTime(2024, 4, 8, 12);
      stopped.jumpTo(picked);
      stopped.startSkipAt(AccelerationRate.hour);
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      stopped.tick();
      stopped.stopSkip();
      expect(stopped.state.displayTime, picked,
          reason: 'Stop goes back to where the skip began');

      final standard = makeClock();
      standard.jumpTo(picked);
      standard.startSkipAt(AccelerationRate.hour);
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      standard.tick();
      standard.playAtStandard();
      expect(standard.state.displayTime, picked.add(const Duration(hours: 3)));
    });

    test('a paused Skip session runs at standard speed from where it froze',
        () {
      final c = makeClock();
      final picked = DateTime(2024, 4, 8, 12);
      c.jumpTo(picked);
      c.startSkipAt(AccelerationRate.hour);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      c.pauseSkip();
      final frozen = c.state.displayTime;

      c.playAtStandard();
      expect(c.state.isStandardSpeed, isTrue);
      expect(c.state.displayTime, frozen);
      fakeNow = fakeNow.add(const Duration(seconds: 4));
      c.tick();
      expect(c.state.displayTime, frozen.add(const Duration(seconds: 4)));
    });

    test('a paused moment runs at standard speed from where it froze', () {
      final c = makeClock();
      c.pause();
      final frozen = c.state.displayTime;
      expect(c.state.isStandardSpeed, isFalse);

      fakeNow = fakeNow.add(const Duration(minutes: 5));
      c.playAtStandard();
      expect(c.state.isStandardSpeed, isTrue);
      expect(c.state.displayTime, frozen);
    });

    test('the offset survives the switch to standard speed', () {
      final c = makeClock();
      c.startSkipAt(AccelerationRate.hour);
      c.setOffset(const Duration(hours: 2));
      c.playAtStandard();
      expect(c.state.offset, const Duration(hours: 2));
    });

    test('setSpeed routes Standard to playback and the rest to Skip Time', () {
      final c = makeClock();
      c.setSpeed(AccelerationRate.week);
      expect(c.state.isFast, isTrue);
      expect(c.state.rate, AccelerationRate.week);

      c.setSpeed(AccelerationRate.real);
      expect(c.state.isFast, isFalse);
      expect(c.state.isStandardSpeed, isTrue);
    });
  });

  group('resetTimeControls', () {
    const h = Duration(hours: 1);

    test('clears an offset on live time', () {
      final c = makeClock();
      c.setOffset(h * 2);
      c.resetTimeControls();
      expect(c.state.offset, Duration.zero);
      expect(c.state.isLive, isTrue);
    });

    test('drops a Skip session to Standard and clears the offset, keeping '
        'a picked date', () {
      final c = makeClock();
      final picked = DateTime(2024, 4, 8, 12);
      c.jumpTo(picked);
      c.setOffset(h * 2);
      c.startSkipAt(AccelerationRate.hour);
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();

      c.resetTimeControls();
      expect(c.state.isFast, isFalse);
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.isStandardSpeed, isTrue);
      expect(c.state.offset, Duration.zero);
      expect(c.state.isPinned, isTrue);
      expect(c.state.selectedMoment, picked);
    });

    test('does not start a held picked date and does not go live', () {
      final c = makeClock();
      c.jumpTo(DateTime(2024, 4, 8, 12));
      c.resetTimeControls();
      expect(c.state.isPinned, isTrue);
      expect(c.state.isStandardSpeed, isFalse);
      expect(c.state.isLivePlayback, isFalse);
    });

    test('does not roll a Skip session back (that is Stop)', () {
      final c = makeClock();
      final picked = DateTime(2024, 4, 8, 12);
      c.jumpTo(picked);
      c.startSkipAt(AccelerationRate.hour);
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      c.resetTimeControls();
      expect(c.state.displayTime, picked.add(const Duration(hours: 3)));
    });

    test('is a no-op on plain live time', () {
      final c = makeClock();
      c.resetTimeControls();
      expect(c.state.isLive, isTrue);
      expect(c.state.hasOffset, isFalse);
    });
  });

  group('the shown moment survives Reset and the slider', () {
    const h = Duration(hours: 1);

    test('Reset leaves a paused Skip session paused', () {
      final c = makeClock();
      c.jumpTo(DateTime(2024, 4, 8, 12));
      c.startSkipAt(AccelerationRate.hour);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      c.pauseSkip();
      final frozen = c.state.displayTime;

      c.resetTimeControls();
      expect(c.state.isFast, isFalse);
      expect(c.state.isLivePaused, isTrue);
      expect(c.isTimerRunning, isFalse);
      expect(c.state.displayTime, frozen);

      c.play();
      fakeNow = fakeNow.add(const Duration(seconds: 4));
      c.tick();
      expect(c.state.displayTime, frozen.add(const Duration(seconds: 4)));
    });

    test('Reset after Standard only takes the shift off the skipped time', () {
      final c = makeClock();
      c.startSkipAt(AccelerationRate.day);
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      c.setOffset(h * 2);
      c.playAtStandard();
      final shown = c.state.displayTime;

      c.resetTimeControls();
      expect(c.state.offset, Duration.zero);
      expect(c.state.displayTime, shown.subtract(h * 2));
      expect(c.state.isLivePlayback, isTrue);
    });

    test('the slider moves a paused clock from its frozen moment', () {
      final c = makeClock();
      c.pause();
      final frozen = c.state.displayTime;
      fakeNow = fakeNow.add(const Duration(minutes: 30));

      c.setOffset(h);
      expect(c.state.displayTime, frozen.add(h));
      expect(c.state.isLivePaused, isTrue);
      expect(c.isTimerRunning, isFalse);
    });

    test('the slider moves a resumed clock without losing its lag', () {
      final c = makeClock();
      c.pause();
      fakeNow = fakeNow.add(const Duration(minutes: 30));
      c.play();
      final shown = c.state.displayTime;

      c.setOffset(h);
      expect(c.state.displayTime, shown.add(h));
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      c.tick();
      expect(c.state.displayTime,
          shown.add(h).add(const Duration(seconds: 5)));
    });
  });

  group('the offset stays with the shifted moment', () {
    const h = Duration(hours: 1);
    final picked = DateTime(2024, 4, 8, 12);

    test('Play on a shifted picked date keeps the offset', () {
      final c = makeClock();
      c.jumpTo(picked);
      c.setOffset(h * 2);
      c.play();
      expect(c.state.offset, h * 2);
      expect(c.state.displayTime, picked.add(h * 2));
    });

    test('Stop restores the offset on a picked date', () {
      final c = makeClock();
      c.jumpTo(picked);
      c.setOffset(h * 2);
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      c.stopSkip();
      expect(c.state.offset, h * 2);
      expect(c.state.displayTime, picked.add(h * 2));
    });

    test('Stop puts back the offset Skip began with, not a later one', () {
      for (final from in ['live', 'picked', 'paused', 'playing']) {
        final c = makeClock();
        if (from == 'picked') c.jumpTo(picked);
        if (from == 'paused' || from == 'playing') c.pause();
        if (from == 'playing') c.play();
        c.setOffset(h * 2);
        final start = c.state.displayTime;
        c.startSkip();
        c.pauseSkip();
        c.setOffset(-h);
        c.resumeSkip();
        c.setAccelerationRate(AccelerationRate.day);
        fakeNow = fakeNow.add(const Duration(seconds: 3));
        c.tick();
        c.stopSkip();
        expect(c.state.offset, h * 2, reason: from);
        expect(c.state.displayTime,
            from == 'live' ? fakeNow.add(h * 2) : start,
            reason: from);
      }
    });
  });

  group('Resume on a selected date', () {
    final sputnik = DateTime.utc(1957, 10, 4, 19, 28).toLocal();

    test('Play runs at normal speed without activating Skip Time', () {
      final c = makeClock();
      c.jumpTo(sputnik);
      expect(c.state.rate, AccelerationRate.real);

      c.play();
      expect(c.state.isLivePlayback, isTrue);
      expect(c.state.isSkipping, isFalse);
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.isFast, isFalse);
      expect(c.isTimerRunning, isTrue);
      fakeNow = fakeNow.add(const Duration(seconds: 10));
      c.tick();
      expect(c.state.displayTime, sputnik.add(const Duration(seconds: 10)));

      c.pause();
      expect(c.state.isLivePaused, isTrue);
      expect(c.state.isPinned, isTrue);
      expect(c.state.hasAcceleration, isFalse);
      fakeNow = fakeNow.add(const Duration(minutes: 1));
      c.play();
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      c.tick();
      expect(c.state.displayTime, sputnik.add(const Duration(seconds: 15)));
      expect(c.state.hasAcceleration, isFalse);
    });

    test('Play remains 1x; acceleration is started only by Skip Time', () {
      final c = makeClock();
      c.jumpTo(sputnik);
      c.setAccelerationRate(AccelerationRate.day);
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.displayTime, sputnik);
      expect(c.isTimerRunning, isFalse);

      c.play();
      expect(c.state.hasAcceleration, isFalse);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime, sputnik.add(const Duration(seconds: 2)));

      c.startSkip();
      expect(c.state.hasAcceleration, isTrue);
      expect(c.state.isFast, isTrue);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime, sputnik.add(const Duration(seconds: 2, days: 2)));
    });

    test('Stop after Skip returns to where Skip began, not the picked date', () {
      final c = makeClock();
      c.jumpTo(sputnik);
      c.play();
      fakeNow = fakeNow.add(const Duration(minutes: 5));
      c.startSkip();
      expect(c.state.rate, AccelerationRate.hour);
      expect(c.state.displayTime, sputnik.add(const Duration(minutes: 5)));

      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      expect(c.state.displayTime,
          sputnik.add(const Duration(minutes: 5, hours: 3)));

      c.stopSkip();
      expect(c.state.displayTime, sputnik.add(const Duration(minutes: 5)));
      expect(c.state.isPinned, isTrue);
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.rate, AccelerationRate.real);
      expect(c.isTimerRunning, isFalse);
    });

    test('Skip from paused normal playback also begins from that moment', () {
      final c = makeClock();
      c.jumpTo(sputnik);
      c.play();
      fakeNow = fakeNow.add(const Duration(minutes: 5));
      c.pause();
      fakeNow = fakeNow.add(const Duration(minutes: 20));
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();

      c.stopSkip();
      expect(c.state.displayTime, sputnik.add(const Duration(minutes: 5)));
    });

    test('Skip straight from a picked date still returns to that date', () {
      final c = makeClock();
      c.jumpTo(sputnik);
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 4));
      c.tick();

      c.stopSkip();
      expect(c.state.displayTime, sputnik);
    });

    test('changing speed or pausing keeps the same Skip restore point', () {
      final c = makeClock();
      c.jumpTo(sputnik);
      c.play();
      fakeNow = fakeNow.add(const Duration(minutes: 5));
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 1));
      c.setAccelerationRate(AccelerationRate.day);
      fakeNow = fakeNow.add(const Duration(seconds: 1));
      c.pauseSkip();
      fakeNow = fakeNow.add(const Duration(minutes: 3));
      c.resumeSkip();

      c.stopSkip();
      expect(c.state.displayTime, sputnik.add(const Duration(minutes: 5)));
    });

    test('the picked moment is remembered while time plays and skips', () {
      final c = makeClock();
      expect(c.state.selectedMoment, isNull);

      c.jumpTo(sputnik);
      expect(c.state.selectedMoment, sputnik);

      c.play();
      fakeNow = fakeNow.add(const Duration(minutes: 5));
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.setAccelerationRate(AccelerationRate.day);
      c.pauseSkip();
      expect(c.state.selectedMoment, sputnik);
      c.resumeSkip();
      c.stopSkip();
      expect(c.state.selectedMoment, sputnik);
      expect(c.state.displayTime, sputnik.add(const Duration(minutes: 5)));
    });

    test('Back to selected date returns to the pick, stopped', () {
      final c = makeClock();
      c.jumpTo(sputnik);
      c.play();
      fakeNow = fakeNow.add(const Duration(minutes: 5));
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      c.setAccelerationRate(AccelerationRate.week);

      c.returnToSelectedDate();
      expect(c.state.displayTime, sputnik);
      expect(c.state.isPinned, isTrue);
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.rate, AccelerationRate.real);
      expect(c.isTimerRunning, isFalse);
      expect(c.state.selectedMoment, sputnik);

      // A fresh Skip from here restores here, not the earlier moment.
      c.play();
      fakeNow = fakeNow.add(const Duration(minutes: 1));
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 1));
      c.tick();
      c.stopSkip();
      expect(c.state.displayTime, sputnik.add(const Duration(minutes: 1)));
    });

    test('the picked moment is forgotten when the date is cleared', () {
      final c = makeClock();
      c.jumpTo(sputnik);
      c.play();
      fakeNow = fakeNow.add(const Duration(minutes: 5));
      c.returnToLive();
      expect(c.state.selectedMoment, isNull);
      c.returnToSelectedDate();
      expect(c.state.isLive, isTrue, reason: 'nothing to go back to');

      c.jumpTo(sputnik);
      c.returnToLive();
      expect(c.state.selectedMoment, isNull);
    });

    test('picking another date replaces the remembered one', () {
      final c = makeClock();
      c.jumpTo(sputnik);
      c.play();
      fakeNow = fakeNow.add(const Duration(minutes: 5));
      final other = DateTime(2024, 4, 8, 12);
      c.jumpTo(other);
      expect(c.state.selectedMoment, other);
      c.returnToSelectedDate();
      expect(c.state.displayTime, other);
    });

    test('play does nothing while live', () {
      final c = makeClock();
      c.play();
      expect(c.state.isLive, isTrue);
    });
  });

  group('Time offset', () {
    const h = Duration(hours: 1);
    final sputnik = DateTime.utc(1957, 10, 4, 19, 28).toLocal();

    test('starts with no offset', () {
      final c = makeClock();
      expect(c.state.offset, Duration.zero);
      expect(c.state.hasOffset, isFalse);
    });

    test('shifts live time and keeps following the real clock', () {
      final c = makeClock();
      c.setOffset(h * 2);
      expect(c.state.offset, h * 2);
      expect(c.state.displayTime, fakeNow.add(h * 2));
      expect(c.state.isLive, isTrue, reason: 'an offset is not a clock mode');
      expect(c.state.mode, ClockMode.live);
      expect(c.isTimerRunning, isTrue);
      expect(c.state.jumpCount, 0,
          reason: 'a small shift must not discard the time caches');

      fakeNow = fakeNow.add(const Duration(seconds: 10));
      c.tick();
      expect(c.state.displayTime, fakeNow.add(h * 2));
    });

    test('works backwards, and zero is plain live time again', () {
      final c = makeClock();
      c.setOffset(-h * 3);
      expect(c.state.displayTime, fakeNow.subtract(h * 3));
      c.setOffset(Duration.zero);
      expect(c.state.hasOffset, isFalse);
      expect(c.state.displayTime, fakeNow);
    });

    test('is limited to six hours either way', () {
      final c = makeClock();
      c.setOffset(h * 10);
      expect(c.state.offset, h * 6);
      c.setOffset(-h * 10);
      expect(c.state.offset, -h * 6);

      c.setOffset(h * 6);
      final atLimit = c.state;
      c.nudgeOffset(h);
      expect(identical(c.state, atLimit), isTrue, reason: 'nothing changes');
    });

    test('nudging moves it by the step', () {
      final c = makeClock();
      c.nudgeOffset(h);
      c.nudgeOffset(h);
      expect(c.state.offset, h * 2);
      c.nudgeOffset(-h * 3);
      expect(c.state.offset, -h);
      expect(c.state.displayTime, fakeNow.subtract(h));
    });

    test('Pause freezes the shifted moment; Play continues from live plus it', () {
      final c = makeClock();
      c.setOffset(h * 2);
      final frozen = fakeNow.add(h * 2);

      c.pause();
      expect(c.state.isLivePaused, isTrue);
      expect(c.state.displayTime, frozen);
      expect(c.state.offset, h * 2);
      expect(c.isTimerRunning, isFalse);

      fakeNow = fakeNow.add(h);
      c.tick();
      expect(c.state.displayTime, frozen);

      c.play();
      expect(c.state.isLivePlayback, isTrue);
      expect(c.state.offset, h * 2);
      expect(c.state.displayTime, frozen,
          reason: 'resumes from the frozen shifted moment');
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      c.tick();
      expect(c.state.displayTime, frozen.add(const Duration(seconds: 5)));
      expect(c.isTimerRunning, isTrue);
    });

    test('changing the offset while paused moves the frozen moment only', () {
      final c = makeClock();
      c.setOffset(h * 2);
      c.pause();
      c.setOffset(-h);
      expect(c.state.isLivePaused, isTrue);
      expect(c.state.displayTime, fakeNow.subtract(h));
      expect(c.isTimerRunning, isFalse);

      c.play();
      expect(c.state.displayTime, fakeNow.subtract(h));
      expect(c.state.offset, -h);
    });

    test('an offset changed during playback survives the next tick', () {
      final c = makeClock();
      c.pause();
      c.play();
      expect(c.state.isLivePlayback, isTrue);

      for (final offset in [h * 2, -h, Duration.zero]) {
        c.setOffset(offset);
        expect(c.state.displayTime, fakeNow.add(offset));

        fakeNow = fakeNow.add(const Duration(seconds: 1));
        c.tick();
        expect(c.state.displayTime, fakeNow.add(offset));
        expect(c.state.offset, offset);
        expect(c.state.isLivePlayback, isTrue);
      }
    });

    test('Skip from live plus an offset starts there; Stop returns to it', () {
      final c = makeClock();
      c.setOffset(h * 2);
      final start = fakeNow;

      c.startSkip();
      expect(c.state.hasAcceleration, isTrue);
      expect(c.state.rate, AccelerationRate.hour);
      expect(c.state.displayTime, start.add(h * 2));

      fakeNow = fakeNow.add(const Duration(seconds: 3));
      c.tick();
      expect(c.state.displayTime, start.add(h * 2 + h * 3));

      c.stopSkip();
      expect(c.state.isLive, isTrue);
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.offset, h * 2);
      expect(c.state.displayTime, fakeNow.add(h * 2));
      expect(c.isTimerRunning, isTrue);
    });

    test('pausing, resuming, speed changes and backgrounding keep the offset', () {
      final c = makeClock();
      c.setOffset(h * 2);
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 1));
      c.pauseSkip();
      expect(c.state.offset, h * 2);
      c.resumeSkip();
      c.setAccelerationRate(AccelerationRate.day);
      expect(c.state.offset, h * 2);
      c.onBackground();
      expect(c.state.isAccelerationPaused, isTrue);
      expect(c.state.offset, h * 2);

      c.stopSkip();
      expect(c.state.isLive, isTrue);
      expect(c.state.offset, h * 2);
      expect(c.state.displayTime, fakeNow.add(h * 2));
    });

    test('Skip from a paused, shifted clock stops back at that moment', () {
      final c = makeClock();
      c.setOffset(h * 2);
      c.pause();
      final frozen = c.state.displayTime;

      c.startSkip();
      expect(c.state.displayTime, frozen);
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();

      c.stopSkip();
      expect(c.state.isLivePaused, isTrue);
      expect(c.state.hasAcceleration, isFalse);
      expect(c.state.displayTime, frozen);
      expect(c.state.offset, h * 2);

      c.play();
      expect(c.state.displayTime, frozen,
          reason: 'Play resumes from the frozen shifted moment, not real now');
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime, frozen.add(const Duration(seconds: 2)));
    });

    test('shifts a running Skip session and keeps it running', () {
      final c = makeClock();
      c.startSkip();
      final before = c.state.displayTime;
      c.setOffset(h * 3);
      expect(c.state.offset, h * 3);
      expect(c.state.displayTime, before.add(h * 3));
      expect(c.state.isSkipping, isTrue);

      // Time carries on from the shifted moment.
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      c.tick();
      expect(c.state.displayTime.isAfter(before.add(h * 3)), isTrue);
    });

    test('shifts a paused Skip session and leaves it paused', () {
      final c = makeClock();
      c.startSkip();
      c.pauseSkip();
      final frozen = c.state.displayTime;
      c.setOffset(-h);
      expect(c.state.displayTime, frozen.subtract(h));
      expect(c.state.isAccelerationPaused, isTrue);
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      c.tick();
      expect(c.state.displayTime, frozen.subtract(h));
    });

    test('picking a date clears it, then shifts from that date', () {
      final c = makeClock();
      c.setOffset(h * 2);
      c.jumpTo(sputnik);
      expect(c.state.offset, Duration.zero);
      expect(c.state.hasOffset, isFalse);
      expect(c.state.selectedMoment, sputnik);
      expect(c.state.displayTime, sputnik);

      c.setOffset(h * 3);
      expect(c.state.offset, h * 3);
      expect(c.state.displayTime, sputnik.add(h * 3));
      expect(c.state.isPinned, isTrue);
      expect(c.state.selectedMoment, sputnik,
          reason: 'the picked moment itself is not rewritten');

      c.setOffset(Duration.zero);
      expect(c.state.displayTime, sputnik);
    });

    test('picking another date resets a shift on the first one', () {
      final c = makeClock();
      c.jumpTo(sputnik);
      c.nudgeOffset(h * 2);
      c.jumpTo(sputnik.add(const Duration(days: 1)));
      expect(c.state.offset, Duration.zero);
      expect(c.state.displayTime, sputnik.add(const Duration(days: 1)));
    });

    test('playing, skipping and going back to a picked date ignore the old offset', () {
      final c = makeClock();
      c.setOffset(h * 2);
      c.jumpTo(sputnik);
      c.play();
      fakeNow = fakeNow.add(const Duration(minutes: 5));
      c.startSkip();
      fakeNow = fakeNow.add(const Duration(seconds: 1));
      c.tick();
      c.stopSkip();
      expect(c.state.displayTime, sputnik.add(const Duration(minutes: 5)));
      expect(c.state.offset, Duration.zero);

      c.returnToSelectedDate();
      expect(c.state.displayTime, sputnik);
      expect(c.state.offset, Duration.zero);
    });

    test('returning to live after a picked date has no earlier offset', () {
      final c = makeClock();
      c.setOffset(h * 2);
      c.jumpTo(sputnik);
      c.returnToLive();
      expect(c.state.isLive, isTrue);
      expect(c.state.hasOffset, isFalse);
      expect(c.state.displayTime, fakeNow);
    });

    test('returning to live drops the offset', () {
      final c = makeClock();
      c.setOffset(-h * 4);
      c.returnToLive();
      expect(c.state.isLive, isTrue);
      expect(c.state.hasOffset, isFalse);
      expect(c.state.displayTime, fakeNow);

      final plain = c.state;
      c.returnToLive();
      expect(identical(c.state, plain), isTrue, reason: 'already on real time');
    });

    test('the one reset returns to playing live time from every state', () {
      final states = <String, void Function(SimulationClockNotifier)>{
        'offset': (c) => c.setOffset(h * 2),
        'paused offset': (c) {
          c.setOffset(h * 2);
          c.pause();
        },
        'skip from offset': (c) {
          c.setOffset(h * 2);
          c.startSkip();
        },
        'paused skip from offset': (c) {
          c.setOffset(-h);
          c.startSkip();
          c.pauseSkip();
        },
        'picked date': (c) => c.jumpTo(sputnik),
        'picked date, played on': (c) {
          c.jumpTo(sputnik);
          c.play();
        },
        'picked date, skipping': (c) {
          c.jumpTo(sputnik);
          c.startSkip();
        },
      };
      for (final entry in states.entries) {
        final c = makeClock();
        entry.value(c);
        fakeNow = fakeNow.add(const Duration(minutes: 3));
        c.returnToLive();
        final reason = entry.key;
        expect(c.state.isLive, isTrue, reason: reason);
        expect(c.state.hasOffset, isFalse, reason: reason);
        expect(c.state.isPinned, isFalse, reason: reason);
        expect(c.state.selectedMoment, isNull, reason: reason);
        expect(c.state.hasAcceleration, isFalse, reason: reason);
        expect(c.state.displayTime, fakeNow, reason: reason);
        expect(c.isTimerRunning, isTrue, reason: reason);
      }
    });

    test('crossing midnight moves to the next day, month, year and leap day', () {
      for (final start in [
        DateTime(2026, 12, 3, 23, 0),
        DateTime(2026, 12, 31, 23, 0),
        DateTime(2028, 2, 28, 23, 0),
      ]) {
        fakeNow = start;
        final c = makeClock();
        c.setOffset(h * 3);
        final shown = c.state.displayTime;
        expect(shown, start.add(h * 3));
        expect(shown.day != start.day, isTrue);

        // It keeps following the real clock, and works backwards too.
        fakeNow = fakeNow.add(h);
        c.tick();
        expect(c.state.displayTime, fakeNow.add(h * 3));
        c.setOffset(-h * 6);
        expect(c.state.displayTime, fakeNow.subtract(h * 6));
      }
    });

    test('coming back to the app refreshes a shifted clock', () {
      final c = makeClock();
      c.setOffset(h * 2);
      fakeNow = fakeNow.add(const Duration(minutes: 30));
      c.onForeground();
      expect(c.state.displayTime, fakeNow.add(h * 2));
    });

    test('a new clock never starts shifted', () {
      final first = makeClock();
      first.setOffset(h * 5);
      final second = makeClock();
      expect(second.state.offset, Duration.zero);
      expect(second.state.displayTime, fakeNow);
    });
  });
}
