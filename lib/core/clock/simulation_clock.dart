import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------

/// A one-word summary of [ClockState], *derived* from its modifiers and the
/// paused flag (it is never stored, so it cannot disagree with them).
///  * [live]   – the real clock, ticking once a second.
///  * [skip]   – simulated time running fast (Skip Time).
///  * [pinned] – a date/time the user picked; nothing moves until they leave.
///  * the combined values are a pinned date with acceleration running/paused.
enum ClockMode { live, skip, pinned, skipPinned, paused, pausedPinned }

/// Source of the real current time. Injectable so tests are deterministic.
typedef NowFn = DateTime Function();

/// The range the date picker (and [SimulationClockNotifier.jumpTo]) allows.
///
/// The astronomy code assumes a constant TT−UT of 69 s (the 2020s). Across
/// 1900–2100 that is wrong by at most ~2 minutes, which is invisible at the
/// app's minute resolution; outside this range the error grows quickly (about
/// 25 minutes by the year 1000), so the range is enforced rather than hoped.
class ClockRange {
  ClockRange._();

  static final DateTime first = DateTime.utc(1900, 1, 1);
  static final DateTime last = DateTime.utc(2100, 12, 31, 23, 59, 59);

  /// [t] limited to [first]..[last] (comparison is by instant, so local and
  /// UTC values compare correctly).
  static DateTime clamp(DateTime t) {
    if (t.isBefore(first)) return first.toLocal();
    if (t.isAfter(last)) return last.toLocal();
    return t;
  }
}

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------

/// How fast simulated time runs while acceleration is on.
enum AccelerationRate {
  /// Normal speed: what Resume uses on a freshly selected date.
  real(1, '1x'),
  minute(60, '1 min/s'),
  hour(3600, '1 hour/s'),
  day(86400, '1 day/s'),
  week(604800, '1 week/s');

  /// Simulated seconds that pass per real second.
  final int secondsPerSecond;
  final String label;
  const AccelerationRate(this.secondsPerSecond, this.label);

  /// The speed the original MnGazer's "Skip Time" used.
  static const AccelerationRate standard = AccelerationRate.hour;
}

/// How far the live clock can be shifted either way (the time offset).
const Duration kMaxTimeOffset = Duration(hours: 6);

/// [d] limited to [-kMaxTimeOffset]..[kMaxTimeOffset].
Duration clampTimeOffset(Duration d) =>
    d > kMaxTimeOffset ? kMaxTimeOffset : (d < -kMaxTimeOffset ? -kMaxTimeOffset : d);

/// Independent modifiers can be combined. Add new modifier types here as
/// the simulation grows; the clock state stores a set rather than a single mode.
enum ClockModifier { customDateTime, timeAcceleration, livePaused, livePlayback }

class ClockState {
  final DateTime displayTime;
  final Set<ClockModifier> modifiers;

  /// Bumped on discontinuities so time-dependent caches are discarded.
  final int jumpCount;

  /// How fast simulated time runs while acceleration is on.
  final AccelerationRate rate;
  final bool isAccelerationPaused;

  final DateTime _refReal;
  final DateTime _refSim;

  /// The simulated moment to restore when this acceleration session is cancelled.
  /// Unlike [_refSim], this does not move when the speed changes or acceleration
  /// is paused and resumed.
  final DateTime? _accelerationOrigin;

  /// The slider shift that was part of [_accelerationOrigin], restored with it.
  final Duration _originOffset;

  /// The moment the person picked. It stays put while time plays, skips or is
  /// paused, so they can return to it; it is forgotten when the date is cleared
  /// or the clock goes back to live.
  final DateTime? _selectedMoment;

  /// The shift the time slider has applied. On plain live time the screen
  /// shows real now plus this. Once the clock has left live time (paused,
  /// playing, skipping or on a picked date) it is already part of the moment
  /// on screen, and moving the slider adds or removes only the difference.
  /// It is zero for a freshly picked date and is never saved.
  final Duration offset;

  ClockState._({
    required Set<ClockModifier> modifiers,
    required this.displayTime,
    required this.jumpCount,
    required this.rate,
    this.isAccelerationPaused = false,
    required DateTime refReal,
    required DateTime refSim,
    DateTime? accelerationOrigin,
    DateTime? selectedMoment,
    this.offset = Duration.zero,
    Duration originOffset = Duration.zero,
  })  : _originOffset = originOffset,
        modifiers = Set.unmodifiable(modifiers),
        _refReal = refReal,
        _refSim = refSim,
        _accelerationOrigin = accelerationOrigin,
        _selectedMoment = selectedMoment;

  /// Following the real clock, with or without a time offset.
  bool get isLive => modifiers.isEmpty;
  bool get hasOffset => offset != Duration.zero;

  bool get isLivePaused => modifiers.contains(ClockModifier.livePaused);
  /// Playing forward from a frozen live-clock moment, not following real now.
  bool get isLivePlayback => modifiers.contains(ClockModifier.livePlayback);
  bool get hasAcceleration => modifiers.contains(ClockModifier.timeAcceleration);
  bool get isSkipping => hasAcceleration && !isAccelerationPaused;
  bool get isPinned => modifiers.contains(ClockModifier.customDateTime);

  /// The picked moment while a date is selected, wherever the clock has moved.
  DateTime? get selectedMoment => isPinned ? _selectedMoment : null;

  /// A Skip Time session faster than normal speed (running or paused).
  bool get isFast => hasAcceleration && rate != AccelerationRate.real;

  /// Running at normal speed: the live clock, or playback from a picked or
  /// frozen moment. A paused or stopped moment is not running, and neither is
  /// a Skip session.
  bool get isStandardSpeed =>
      !hasAcceleration && !isLivePaused && (isLive || isLivePlayback);

  /// Compatibility view for consumers that need a single display mode.
  /// The actual state is the independent [modifiers] set above.
  ClockMode get mode {
    if (isAccelerationPaused || (isLivePaused && !isSkipping)) {
      return isPinned ? ClockMode.pausedPinned : ClockMode.paused;
    }
    if (isPinned && isSkipping) return ClockMode.skipPinned;
    if (isPinned) return ClockMode.pinned;
    if (isSkipping) return ClockMode.skip;
    return ClockMode.live;
  }

  factory ClockState.live(
    DateTime now, {
    int jumpCount = 0,
    AccelerationRate rate = AccelerationRate.standard,
    Duration offset = Duration.zero,
  }) =>
      ClockState._(
        modifiers: const {},
        displayTime: now.add(offset),
        jumpCount: jumpCount,
        rate: rate,
        refReal: now,
        refSim: now,
        offset: offset,
      );

  /// Enable acceleration without removing an already selected custom date.
  ClockState startSkip(DateTime now, {AccelerationRate? rate}) {
    final from = isLive ? now.add(offset) : displayTime;
    final resuming = hasAcceleration && isFast;
    return ClockState._(
        selectedMoment: _selectedMoment,
        offset: offset,
      modifiers: {...modifiers, ClockModifier.timeAcceleration},
      displayTime: from,
      jumpCount: jumpCount,
      rate: rate ?? this.rate,
      isAccelerationPaused: false,
      refReal: now,
      refSim: from,
      // A fast session being resumed keeps its restore point. Starting Skip
      // from anything else, including normal-speed playback of a selected
      // date, saves the moment on screen as the new restore point.
      accelerationOrigin: resuming ? (_accelerationOrigin ?? from) : from,
      originOffset: resuming ? _originOffset : offset,
    );
  }

  /// Select a custom moment. It is always held still, even if time was running,
  /// so the Moon at that moment can be read. Normal speed is preselected for
  /// when the person resumes.
  ClockState pinnedAt(DateTime when) {
    final t = ClockRange.clamp(when);
    return ClockState._(
        selectedMoment: t,
      modifiers: const {ClockModifier.customDateTime},
      displayTime: t,
      jumpCount: jumpCount + 1,
      rate: AccelerationRate.real,
      refReal: t,
      refSim: t,
    );
  }

  /// Change acceleration without causing a discontinuity in displayed time.
  /// The current simulated moment becomes the new reference point.
  /// On a stopped custom date this only chooses the speed Resume will use.
  ClockState withRate(AccelerationRate newRate, DateTime now) {
    if (newRate == rate) return this;
    if (!hasAcceleration) {
      if (!isPinned) return this;
      return ClockState._(
        selectedMoment: _selectedMoment,
        offset: offset,
        modifiers: modifiers,
        displayTime: displayTime,
        jumpCount: jumpCount,
        rate: newRate,
        refReal: _refReal,
        refSim: _refSim,
      );
    }
    final current = tick(now);
    return ClockState._(
        selectedMoment: _selectedMoment,
        offset: offset,
      modifiers: current.modifiers,
      displayTime: current.displayTime,
      jumpCount: current.jumpCount,
      rate: newRate,
      isAccelerationPaused: current.isAccelerationPaused,
      refReal: now,
      refSim: current.displayTime,
      accelerationOrigin: current._accelerationOrigin,
      originOffset: current._originOffset,
    );
  }

  /// Freeze the moment on screen. Play resumes from this exact moment.
  ClockState pauseLive(DateTime now) => ClockState._(
        modifiers: const {ClockModifier.livePaused},
        displayTime: now.add(offset),
        jumpCount: jumpCount,
        rate: rate,
        refReal: now,
        refSim: now.add(offset),
        offset: offset,
      );

  /// Resume normal-speed playback from the frozen displayed moment.
  ClockState resumeLive(DateTime now) => ClockState._(
        selectedMoment: _selectedMoment,
        modifiers: {
          ...modifiers.difference({ClockModifier.livePaused}),
          ClockModifier.livePlayback,
        },
        displayTime: displayTime,
        jumpCount: jumpCount,
        rate: rate,
        refReal: now,
        refSim: displayTime,
        offset: offset,
      );

  /// Start normal-speed playback from a selected date.
  ClockState startPlayback(DateTime now) => ClockState._(
        selectedMoment: _selectedMoment,
        modifiers: {...modifiers, ClockModifier.livePlayback},
        displayTime: displayTime,
        jumpCount: jumpCount,
        rate: rate,
        refReal: now,
        refSim: displayTime,
        offset: offset,
      );

  /// Run at normal speed from the moment on screen. A Skip session ends here
  /// without going back to where it began (that is [stopSkip]), a selected
  /// date and any offset are kept, and a paused moment starts running.
  /// Live time already runs at normal speed, so it is left alone.
  ClockState playAtStandard(DateTime now) {
    if (isStandardSpeed) return this;
    final current = tick(now);
    return ClockState._(
      selectedMoment: _selectedMoment,
      modifiers: {
        ...modifiers.difference(
            {ClockModifier.timeAcceleration, ClockModifier.livePaused}),
        ClockModifier.livePlayback,
      },
      displayTime: current.displayTime,
      jumpCount: jumpCount,
      rate: AccelerationRate.real,
      refReal: now,
      refSim: current.displayTime,
      offset: offset,
    );
  }

  /// Pause normal-speed playback without changing the displayed moment.
  ClockState pausePlayback(DateTime now) {
    final current = tick(now);
    return ClockState._(
      selectedMoment: _selectedMoment,
      modifiers: {
        ...current.modifiers.difference({ClockModifier.livePlayback}),
        ClockModifier.livePaused,
      },
      displayTime: current.displayTime,
      jumpCount: jumpCount,
      rate: rate,
      refReal: now,
      refSim: current.displayTime,
      offset: offset,
    );
  }

  /// Set the slider shift to [wanted] (limited to ±[kMaxTimeOffset]). Plain
  /// live time is real now plus the shift. In every other state the moment on
  /// screen moves by the change in shift, so a paused, playing, skipping or
  /// picked moment is never swapped for the real time. This is not a jump that
  /// invalidates time caches: the shift is small and the data layer already
  /// refreshes anything the new moment makes stale.
  ClockState withOffset(Duration wanted, DateTime now) {
    final next = clampTimeOffset(wanted);
    if (next == offset) return this;
    if (!isLive) return _shifted(next, now);
    return ClockState.live(now,
        jumpCount: jumpCount, rate: rate, offset: next);
  }

  /// Move the moment on screen by the change in offset, keeping everything
  /// else about it (speed, pause, restore point, picked moment).
  ClockState _shifted(Duration next, DateTime now) {
    final current = tick(now);
    final moved = ClockRange.clamp(current.displayTime.add(next - offset));
    final running = isSkipping || isLivePlayback;
    return ClockState._(
      selectedMoment: _selectedMoment,
      modifiers: modifiers,
      displayTime: moved,
      jumpCount: jumpCount,
      rate: rate,
      isAccelerationPaused: isAccelerationPaused,
      // A running clock counts on from the new moment; a held one stays on it.
      refReal: running ? now : moved,
      refSim: moved,
      accelerationOrigin: _accelerationOrigin,
      originOffset: _originOffset,
      offset: next,
    );
  }

  /// Freeze the current simulated moment while keeping acceleration available
  /// to resume later. The modifier remains active in the paused state.
  ClockState pauseSkip() => ClockState._(
        selectedMoment: _selectedMoment,
        offset: offset,
        modifiers: modifiers,
        displayTime: displayTime,
        jumpCount: jumpCount,
        rate: rate,
        isAccelerationPaused: true,
        refReal: displayTime,
        refSim: displayTime,
        accelerationOrigin: _accelerationOrigin,
        originOffset: _originOffset,
      );

  /// Resume acceleration from the exact moment at which it was paused.
  ClockState resumeSkip(DateTime now) => ClockState._(
        selectedMoment: _selectedMoment,
        offset: offset,
        modifiers: modifiers,
        displayTime: displayTime,
        jumpCount: jumpCount,
        rate: rate,
        isAccelerationPaused: false,
        refReal: now,
        refSim: displayTime,
        accelerationOrigin: _accelerationOrigin,
        originOffset: _originOffset,
      );

  /// Stop acceleration. A separately selected custom date remains pinned,
  /// but the accelerated portion of this session is discarded.
  /// A skip-only simulation returns to the live clock.
  ClockState stopSkip(DateTime now) {
    if (!hasAcceleration) return this;
    // A skip that began from live time returns to live time, with the same
    // offset it began with.
    if (!isPinned && !isLivePaused && !isLivePlayback) {
      return ClockState.live(now,
          jumpCount: jumpCount + 1, rate: rate, offset: _originOffset);
    }
    final rollbackTime = _accelerationOrigin ?? displayTime;
    if (isPinned) {
      // A selected date remains selected when Skip Time is stopped, even if
      // acceleration was started during normal-speed playback from that date.
      return ClockState._(
        selectedMoment: _selectedMoment,
        modifiers: const {ClockModifier.customDateTime},
        displayTime: rollbackTime,
        jumpCount: jumpCount + 1,
        rate: AccelerationRate.real,
        refReal: now,
        refSim: rollbackTime,
        offset: _originOffset,
      );
    }
    if (isLivePlayback) {
      // Skip began during normal-speed simulated playback. Stop restores its
      // origin and leaves it paused; it must not jump to real-world now.
      return ClockState._(
        modifiers: const {ClockModifier.livePaused},
        displayTime: rollbackTime,
        jumpCount: jumpCount + 1,
        rate: AccelerationRate.real,
        refReal: now,
        refSim: rollbackTime,
        offset: _originOffset,
      );
    }
    return ClockState._(
        selectedMoment: _selectedMoment,
        offset: _originOffset,
      modifiers: modifiers.difference({ClockModifier.timeAcceleration}),
      displayTime: rollbackTime,
      jumpCount: jumpCount + 1,
      rate: AccelerationRate.real,
      refReal: rollbackTime,
      refSim: rollbackTime,
    );
  }

  /// Back to the real clock, with no offset. The chosen speed is remembered
  /// for next time.
  ClockState backToLive(DateTime now) =>
      ClockState.live(now, jumpCount: jumpCount + 1, rate: rate);

  ClockState tick(DateTime now) {
    if (isAccelerationPaused || (isLivePaused && !isSkipping)) return this;
    if (isPinned && !isSkipping && !isLivePlayback) return this;
    if (isLivePlayback && !isSkipping) {
      final simTime = ClockRange.clamp(_refSim.add(now.difference(_refReal)));
      return ClockState._(
        selectedMoment: _selectedMoment,
        modifiers: modifiers,
        displayTime: simTime,
        jumpCount: jumpCount,
        rate: rate,
        refReal: _refReal,
        refSim: _refSim,
        offset: offset,
      );
    }
    if (!isSkipping) {
      return ClockState._(
        selectedMoment: _selectedMoment,
        offset: offset,
        modifiers: modifiers,
        displayTime: now.add(offset),
        jumpCount: jumpCount,
        rate: rate,
        refReal: _refReal,
        refSim: _refSim,
        accelerationOrigin: _accelerationOrigin,
        originOffset: _originOffset,
      );
    }

    final realElapsed = now.difference(_refReal);
    final simMs = realElapsed.inMilliseconds * rate.secondsPerSecond;
    final simTime = ClockRange.clamp(_refSim.add(Duration(milliseconds: simMs)));
    return ClockState._(
        selectedMoment: _selectedMoment,
        offset: offset,
      modifiers: modifiers,
      displayTime: simTime,
      jumpCount: jumpCount,
      rate: rate,
      refReal: _refReal,
      refSim: _refSim,
      accelerationOrigin: _accelerationOrigin,
      originOffset: _originOffset,
    );
  }
}

// ---------------------------------------------------------------------------
// Notifier
// ---------------------------------------------------------------------------

class SimulationClockNotifier extends StateNotifier<ClockState> {
  final NowFn _now;
  Timer? _timer;

  /// [now] defaults to the real clock; tests pass a fake.
  SimulationClockNotifier({NowFn? now})
      : _now = now ?? DateTime.now,
        super(ClockState.live((now ?? DateTime.now)())) {
    _startTimer();
  }

  /// The real current time (never the displayed/simulated one).
  DateTime realNow() => _now();

  void _startTimer() {
    _timer?.cancel();
    _timer = null;
    // A pinned time never moves, so there is nothing to tick (saves battery).
    if ((state.isPinned && !state.isLivePlayback && !state.isSkipping) ||
        state.isAccelerationPaused ||
        (state.isLivePaused && !state.isSkipping)) return;
    // Fast ticks in skip mode (smooth animation), slower in live mode.
    final interval = state.isSkipping
        ? const Duration(milliseconds: 200)
        : const Duration(seconds: 1);
    _timer = Timer.periodic(interval, (_) => tick());
  }

  /// A Skip session is frozen when the app leaves the foreground.
  /// Its origin remains intact so Stop can still roll back correctly.
  void onBackground() {
    if (state.isSkipping) pauseSkip();
  }

  /// Live reads actual time again on the next tick. Paused states remain frozen.
  void onForeground() {
    if (state.isLive || state.isLivePlayback) tick();
  }

  /// Advance the displayed time. Called by the timer; public so tests can
  /// drive the clock without waiting.
  void tick() {
    state = state.tick(_now());
  }

  /// The Skip Time button: stop if running fast, otherwise start.
  void toggleSkip() {
    if (state.hasAcceleration && state.isFast) {
      stopSkip();
    } else {
      startSkip();
    }
  }

  /// Run time faster than normal, from the live clock, a selected date or a
  /// paused moment. If only normal speed is selected, use the original Skip
  /// Time speed.
  void startSkip() {
    if (state.isSkipping && state.isFast) return;
    final speed = state.rate == AccelerationRate.real
        ? AccelerationRate.standard
        : state.rate;
    // Normal-speed playback of a selected date is not a Skip session, so
    // Skip Time begins a new one from the moment on screen: Stop then returns
    // here, not to the date that was first picked.
    final now = _now();
    state = state.tick(now).startSkip(now, rate: speed);
    _startTimer(); // restart with the right interval
  }

  /// Run time at [rate]: Skip Time begins from the moment on screen when it
  /// is not running; when it is running (or paused) the speed changes, and a
  /// paused run resumes. The displayed time never jumps. Normal speed is not
  /// a Skip speed, so it is ignored.
  void startSkipAt(AccelerationRate rate) {
    if (rate == AccelerationRate.real) return;
    if (state.hasAcceleration) {
      if (state.isAccelerationPaused) resumeSkip();
      setAccelerationRate(rate);
      return;
    }
    final now = _now();
    state = state.tick(now).startSkip(now, rate: rate);
    _startTimer(); // restart with the right interval
  }

  /// Standard speed: keep the moment on screen and run it at normal speed.
  /// This is a playback speed, not a way back to live time: a Skip session
  /// ends where it is (Stop is the one that rolls back), and a picked date
  /// stays picked.
  void playAtStandard() {
    if (state.isStandardSpeed) return;
    state = state.playAtStandard(_now());
    _startTimer(); // restart with the right interval
  }

  /// The Time simulation card's Reset: offset back to zero and speed back to
  /// Standard. A running Skip session drops to normal speed where it is (it is
  /// not rolled back: that is Stop), a picked date stays picked, and a paused
  /// or held moment is not started. This is not a return to live time.
  void resetTimeControls() {
    if (state.isFast) {
      final wasPaused = state.isAccelerationPaused;
      playAtStandard();
      if (wasPaused) pause();
    }
    if (state.hasOffset) setOffset(Duration.zero);
  }

  /// One entry point for the speed buttons: Standard plays at normal speed,
  /// every other speed starts or changes Skip Time.
  void setSpeed(AccelerationRate rate) {
    if (rate == AccelerationRate.real) {
      playAtStandard();
    } else {
      startSkipAt(rate);
    }
  }

  /// The Resume button: continue from the moment on screen at the selected
  /// speed (normal speed for a freshly selected date).
  void play() {
    if (state.isAccelerationPaused) {
      resumeSkip();
    } else if (state.isLivePaused) {
      state = state.resumeLive(_now());
      _startTimer();
    } else if (state.isPinned && !state.hasAcceleration) {
      // Play is ordinary 1x playback from the selected date. Skip Time owns
      // acceleration and is activated only by its own control.
      state = state.startPlayback(_now());
      _startTimer();
    }
  }

  void pause() {
    if (state.isSkipping) {
      pauseSkip();
    } else if (state.isLivePlayback) {
      state = state.pausePlayback(_now());
      _startTimer();
    } else if (state.isLive) {
      state = state.pauseLive(_now());
      _startTimer();
    }
  }

  /// Pause acceleration at the latest simulated instant.
  void pauseSkip() {
    if (!state.isSkipping) return;
    state = state.tick(_now()).pauseSkip();
    _startTimer();
  }

  /// Resume a paused acceleration from its frozen instant.
  void resumeSkip() {
    if (!state.hasAcceleration || !state.isAccelerationPaused) return;
    state = state.resumeSkip(_now());
    _startTimer();
  }

  /// Stop acceleration; keep a custom date if one was selected, otherwise
  /// return to the real clock.
  void stopSkip() {
    if (!state.hasAcceleration) return;
    state = state.stopSkip(_now());
    _startTimer();
  }

  /// Choose how fast simulated time runs. The displayed time does not jump.
  void setAccelerationRate(AccelerationRate rate) {
    if (rate == state.rate) return;
    state = state.withRate(rate, _now());
  }

  /// Show [when] (interpreted as given – the UI passes the phone's local time)
  /// and hold it. Out-of-range values are clamped to [ClockRange].
  ///
  /// This is always an ordinary pick: choosing a moment that happens to be
  /// "now" still selects it. Use [returnToLive] to go back to the real clock.
  /// Any running acceleration stops; [play] continues from the picked moment.
  void jumpTo(DateTime when) {
    state = state.pinnedAt(when);
    _startTimer();
  }

  /// Go back to the moment that was picked, stopped there, as if it had just
  /// been selected. Does nothing when no date is selected.
  void returnToSelectedDate() {
    final moment = state.selectedMoment;
    if (moment == null) return;
    jumpTo(moment);
  }

  /// Set the slider shift (limited to ±[kMaxTimeOffset]); zero removes it.
  void setOffset(Duration offset) {
    final next = state.withOffset(offset, _now());
    if (identical(next, state)) return;
    state = next;
  }

  /// Move the offset by [delta], stopping at the limits.
  void nudgeOffset(Duration delta) => setOffset(state.offset + delta);

  /// The one reset to the present, used by the real-world time panel and the
  /// calendar's "today": leave a picked date, Skip Time or a pause, drop any
  /// offset, and show the real time again, playing. No-op when already on the
  /// real time.
  void returnToLive() {
    if (state.isLive && !state.hasOffset) return;
    state = state.backToLive(_now());
    _startTimer();
  }

  @visibleForTesting
  bool get isTimerRunning => _timer?.isActive ?? false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
