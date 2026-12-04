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
enum ClockMode { live, skip, pinned, skipPinned }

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

class ClockState {
  final ClockMode mode;
  final DateTime displayTime;

  /// Bumped on every discontinuity: pinning a date, or leaving skip/pinned
  /// for the real time. Anything that caches time-dependent results (eclipses,
  /// moonrise/moonset) must discard them when this changes, rather than rely
  /// on "time moved far enough" thresholds.
  final int jumpCount;

  final DateTime _refReal;
  final DateTime _refSim;

  /// How many simulated seconds pass per real second in skip mode.
  static const double skipFactor = 3600.0; // 1 hour per second

  const ClockState._({
    required this.mode,
    required this.displayTime,
    required this.jumpCount,
    required DateTime refReal,
    required DateTime refSim,
  })  : _refReal = refReal,
        _refSim = refSim;

  bool get isLive => mode == ClockMode.live;
  bool get isSkipping => mode == ClockMode.skip || mode == ClockMode.skipPinned;
  bool get isPinned => mode == ClockMode.pinned || mode == ClockMode.skipPinned;

  /// Real time, ticking.
  factory ClockState.live(DateTime now, {int jumpCount = 0}) => ClockState._(
        mode: ClockMode.live,
        displayTime: now,
        jumpCount: jumpCount,
        refReal: now,
        refSim: now,
      );

  /// Start fast-forwarding from whatever is currently displayed (the real time
  /// when live, the picked date when pinned). Continuous, so no jump.
  ClockState startSkip(DateTime now) {
    final from = isLive ? now : displayTime;
    return ClockState._(
      mode: isPinned ? ClockMode.skipPinned : ClockMode.skip,
      displayTime: from,
      jumpCount: jumpCount,
      refReal: now,
      refSim: from,
    );
  }

  /// Hold a user-picked time.
  ClockState pinnedAt(DateTime when, {DateTime? now}) {
    final t = ClockRange.clamp(when);
    final keepSkipping = isSkipping;
    final realNow = now ?? DateTime.now();
    return ClockState._(
      mode: keepSkipping ? ClockMode.skipPinned : ClockMode.pinned,
      displayTime: t,
      jumpCount: jumpCount + 1,
      refReal: keepSkipping ? realNow : t,
      refSim: t,
    );
  }

  /// Pause acceleration while retaining the selected custom date/time.
  ClockState pauseSkip() => ClockState._(
        mode: ClockMode.pinned,
        displayTime: displayTime,
        jumpCount: jumpCount,
        refReal: displayTime,
        refSim: displayTime,
      );

  /// Back to the real clock.
  ClockState backToLive(DateTime now) =>
      ClockState.live(now, jumpCount: jumpCount + 1);

  /// Called by the timer to compute the next displayTime.
  ClockState tick(DateTime now) {
    switch (mode) {
      case ClockMode.pinned:
        return this; // a pinned time never moves
      case ClockMode.live:
        return ClockState._(
          mode: ClockMode.live,
          displayTime: now,
          jumpCount: jumpCount,
          refReal: _refReal,
          refSim: _refSim,
        );
      case ClockMode.skip:
      case ClockMode.skipPinned:
        final realElapsed = now.difference(_refReal);
        final simMs = (realElapsed.inMilliseconds * skipFactor).round();
        final simTime = ClockRange.clamp(_refSim.add(Duration(milliseconds: simMs)));
        return ClockState._(
          mode: mode,
          displayTime: simTime,
          jumpCount: jumpCount,
          refReal: _refReal,
          refSim: _refSim,
        );
    }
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
    if (state.mode == ClockMode.pinned) return;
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
      state = state.isPinned ? state.pauseSkip() : state.backToLive(_now());
    } else {
      state = state.startSkip(_now());
    }
    _startTimer(); // restart with the right interval
  }

  /// Show [when] (interpreted as given – the UI passes the phone's local time)
  /// and hold it. Out-of-range values are clamped to [ClockRange].
  void jumpTo(DateTime when) {
    state = state.pinnedAt(when, now: _now());
    _startTimer(); // stops the timer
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
