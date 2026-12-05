import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------

/// Where the displayed time comes from.
///  * [live]   – the real clock, ticking once a second.
///  * [skip]   – simulated time running fast (Skip Time).
///  * [pinned] – a date/time the user picked; nothing moves until they leave.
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

/// Independent modifiers can be combined. Add new modifier types here as
/// the simulation grows; the clock state stores a set rather than a single mode.
enum ClockModifier { customDateTime, timeAcceleration }

class ClockState {
  final DateTime displayTime;
  final Set<ClockModifier> modifiers;

  /// Bumped on discontinuities so time-dependent caches are discarded.
  final int jumpCount;

  /// Relative acceleration preset: 1×, 2×, or 3× the existing skip rate.
  final int accelerationMultiplier;
  final bool isAccelerationPaused;

  final DateTime _refReal;
  final DateTime _refSim;

  /// The simulated moment to restore when this acceleration session is cancelled.
  /// Unlike [_refSim], this does not move when the speed changes or acceleration
  /// is paused and resumed.
  final DateTime? _accelerationOrigin;

  /// How many simulated seconds pass per real second in skip mode.
  static const double skipFactor = 3600.0; // 1 hour per second

  ClockState._({
    required Set<ClockModifier> modifiers,
    required this.displayTime,
    required this.jumpCount,
    required this.accelerationMultiplier,
    this.isAccelerationPaused = false,
    required DateTime refReal,
    required DateTime refSim,
    this._accelerationOrigin,
  })  : modifiers = Set.unmodifiable(modifiers),
        _refReal = refReal,
        _refSim = refSim;

  bool get isLive => modifiers.isEmpty;
  bool get hasAcceleration => modifiers.contains(ClockModifier.timeAcceleration);
  bool get isSkipping => hasAcceleration && !isAccelerationPaused;
  bool get isPinned => modifiers.contains(ClockModifier.customDateTime);

  /// Compatibility view for consumers that need a single display mode.
  /// The actual state is the independent [modifiers] set above.
  ClockMode get mode {
    if (isAccelerationPaused) {
      return isPinned ? ClockMode.pausedPinned : ClockMode.paused;
    }
    if (isPinned && isSkipping) return ClockMode.skipPinned;
    if (isPinned) return ClockMode.pinned;
    if (isSkipping) return ClockMode.skip;
    return ClockMode.live;
  }

  factory ClockState.live(DateTime now, {int jumpCount = 0}) => ClockState._(
        modifiers: const {},
        displayTime: now,
        jumpCount: jumpCount,
        accelerationMultiplier: 1,
        refReal: now,
        refSim: now,
      );

  /// Enable acceleration without removing an already selected custom date.
  ClockState startSkip(DateTime now) {
    final from = isLive ? now : displayTime;
    return ClockState._(
      modifiers: {...modifiers, ClockModifier.timeAcceleration},
      displayTime: from,
      jumpCount: jumpCount,
      accelerationMultiplier: accelerationMultiplier,
      isAccelerationPaused: false,
      refReal: now,
      refSim: from,
      _accelerationOrigin: hasAcceleration ? (_accelerationOrigin ?? from) : from,
    );
  }

  /// Select a custom moment. If acceleration is already active, keep it active
  /// and restart its reference point at the newly selected moment.
  ClockState pinnedAt(DateTime when, {DateTime? now}) {
    final t = ClockRange.clamp(when);
    final keepAcceleration = hasAcceleration;
    final realNow = now ?? DateTime.now();
    return ClockState._(
      modifiers: {...modifiers, ClockModifier.customDateTime},
      displayTime: t,
      jumpCount: jumpCount + 1,
      accelerationMultiplier: accelerationMultiplier,
      isAccelerationPaused: isAccelerationPaused,
      refReal: keepAcceleration && !isAccelerationPaused ? realNow : t,
      refSim: t,
      _accelerationOrigin: keepAcceleration ? t : null,
    );
  }

  /// Remove the custom date/time modifier and resume from the real clock.
  /// If acceleration is active, it remains active and starts from real now.
  ClockState clearCustomDateTime(DateTime now) => ClockState._(
        modifiers: hasAcceleration
            ? const {ClockModifier.timeAcceleration}
            : const {},
        displayTime: now,
        jumpCount: jumpCount + 1,
        accelerationMultiplier: accelerationMultiplier,
        isAccelerationPaused: isAccelerationPaused,
        refReal: now,
        refSim: now,
        _accelerationOrigin: hasAcceleration ? now : null,
      );

  /// Change acceleration without causing a discontinuity in displayed time.
  /// The current simulated moment becomes the new reference point.
  ClockState withAccelerationMultiplier(int multiplier, DateTime now) {
    if (!hasAcceleration || multiplier < 1 || multiplier > 3 || multiplier == accelerationMultiplier) {
      return this;
    }
    final current = tick(now);
    return ClockState._(
      modifiers: current.modifiers,
      displayTime: current.displayTime,
      jumpCount: current.jumpCount,
      accelerationMultiplier: multiplier,
      isAccelerationPaused: current.isAccelerationPaused,
      refReal: now,
      refSim: current.displayTime,
      _accelerationOrigin: current._accelerationOrigin,
    );
  }

  /// Freeze the current simulated moment while keeping acceleration available
  /// to resume later. The modifier remains active in the paused state.
  ClockState pauseSkip() => ClockState._(
        modifiers: modifiers,
        displayTime: displayTime,
        jumpCount: jumpCount,
        accelerationMultiplier: accelerationMultiplier,
        isAccelerationPaused: true,
        refReal: displayTime,
        refSim: displayTime,
        _accelerationOrigin: _accelerationOrigin,
      );

  /// Resume acceleration from the exact moment at which it was paused.
  ClockState resumeSkip(DateTime now) => ClockState._(
        modifiers: modifiers,
        displayTime: displayTime,
        jumpCount: jumpCount,
        accelerationMultiplier: accelerationMultiplier,
        isAccelerationPaused: false,
        refReal: now,
        refSim: displayTime,
        _accelerationOrigin: _accelerationOrigin,
      );

  /// Stop acceleration. A separately selected custom date remains pinned,
  /// but the accelerated portion of this session is discarded.
  /// A skip-only simulation returns to the live clock.
  ClockState stopSkip(DateTime now) {
    if (!hasAcceleration) return this;
    if (!isPinned) return backToLive(now);
    final rollbackTime = _accelerationOrigin ?? displayTime;
    return ClockState._(
      modifiers: modifiers.difference({ClockModifier.timeAcceleration}),
      displayTime: rollbackTime,
      jumpCount: jumpCount + 1,
      accelerationMultiplier: accelerationMultiplier,
      refReal: rollbackTime,
      refSim: rollbackTime,
    );
  }

  ClockState backToLive(DateTime now) =>
      ClockState.live(now, jumpCount: jumpCount + 1);

  ClockState tick(DateTime now) {
    if (isAccelerationPaused) return this;
    if (isPinned && !isSkipping) return this;
    if (!isSkipping) {
      return ClockState._(
        modifiers: modifiers,
        displayTime: now,
        jumpCount: jumpCount,
        accelerationMultiplier: accelerationMultiplier,
        refReal: _refReal,
        refSim: _refSim,
        _accelerationOrigin: _accelerationOrigin,
      );
    }

    final realElapsed = now.difference(_refReal);
    final simMs = (realElapsed.inMilliseconds * skipFactor * accelerationMultiplier).round();
    final simTime = ClockRange.clamp(_refSim.add(Duration(milliseconds: simMs)));
    return ClockState._(
      modifiers: modifiers,
      displayTime: simTime,
      jumpCount: jumpCount,
      accelerationMultiplier: accelerationMultiplier,
      refReal: _refReal,
      refSim: _refSim,
      _accelerationOrigin: _accelerationOrigin,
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
    if (state.mode == ClockMode.pinned || state.isAccelerationPaused) return;
    // Fast ticks in skip mode (smooth animation), slower in live mode.
    final interval = state.isSkipping
        ? const Duration(milliseconds: 200)
        : const Duration(seconds: 1);
    _timer = Timer.periodic(interval, (_) => tick());
  }

  /// Advance the displayed time. Called by the timer; public so tests can
  /// drive the clock without waiting.
  void tick() {
    state = state.tick(_now());
  }

  /// Toggle time acceleration. When a custom date is active, stopping
  /// acceleration freezes at the current simulated moment instead of clearing it.
  void toggleSkip() {
    if (state.isSkipping) {
      state = state.isPinned ? state.stopSkip(_now()) : state.backToLive(_now());
    } else {
      state = state.startSkip(_now());
    }
    _startTimer(); // restart with the right interval
  }

  /// Start acceleration from the live clock or resume it from a paused moment.
  void startSkip() {
    if (state.hasAcceleration && !state.isAccelerationPaused) return;
    state = state.startSkip(_now());
    _startTimer();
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

  /// Select 1×, 2×, or 3× of the standard one-hour-per-second rate.
  void setAccelerationMultiplier(int multiplier) {
    if (!state.hasAcceleration || multiplier < 1 || multiplier > 3) return;
    if (multiplier == state.accelerationMultiplier) return;
    state = state.withAccelerationMultiplier(multiplier, _now());
  }

  /// Show [when] (interpreted as given – the UI passes the phone's local time)
  /// and hold it. Out-of-range values are clamped to [ClockRange].
  void jumpTo(DateTime when) {
    final now = _now();
    // The picker works to the minute. Choosing the current live minute means
    // "return to now", not creating a custom-date modifier for the present.
    final selectedMinute = DateTime(
      when.year, when.month, when.day, when.hour, when.minute,
    );
    final currentMinute = DateTime(
      now.year, now.month, now.day, now.hour, now.minute,
    );

    if (selectedMinute.isAtSameMomentAs(currentMinute)) {
      if (!state.isLive) {
        state = state.clearCustomDateTime(now);
      }
    } else {
      state = state.pinnedAt(when, now: now);
    }
    _startTimer();
  }

  /// Remove only the custom date modifier, preserving time acceleration.
  void clearCustomDateTime() {
    if (!state.isPinned) return;
    state = state.clearCustomDateTime(_now());
    _startTimer();
  }

  /// Leave pinned or skip mode and show the real time again. No-op when live.
  void returnToLive() {
    if (state.isLive) return;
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
