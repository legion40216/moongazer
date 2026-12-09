import 'dart:math' as math;

/// Where the Moon is along its elliptical orbit, derived from the perigee and
/// apogee times the app already predicts. Nothing here needs the Moon's
/// coordinates, so it stays cheap enough to run on every tick.
class OrbitPosition {
  OrbitPosition._();

  /// Mean anomalistic month: perigee to perigee, in days.
  static const double anomalisticMonthDays = 27.554550;

  /// The Moon's orbital eccentricity (mean value).
  static const double eccentricity = 0.0549;

  /// How far round the orbit the Moon is, from 0 (at perigee) through 0.5
  /// (at apogee) to just under 1 (about to reach perigee again).
  ///
  /// [nextPerigee] and [nextApogee] are the first of each after [now]. Whichever
  /// comes first tells us which half of the orbit the Moon is in. The real
  /// half-orbit varies by a day or two, so the result is clamped to its half.
  static double fractionFromPerigee({
    required DateTime now,
    required DateTime nextPerigee,
    required DateTime nextApogee,
  }) {
    const halfMs = anomalisticMonthDays * 24 * 3600 * 1000 / 2;
    if (nextApogee.isBefore(nextPerigee)) {
      // Outbound: perigee behind us, apogee ahead.
      final left = nextApogee.difference(now).inMilliseconds / halfMs;
      return (0.5 - 0.5 * left.clamp(0.0, 1.0)).clamp(0.0, 0.5).toDouble();
    }
    // Inbound: apogee behind us, perigee ahead.
    final left = nextPerigee.difference(now).inMilliseconds / halfMs;
    return (1.0 - 0.5 * left.clamp(0.0, 1.0)).clamp(0.5, 1.0).toDouble() % 1.0;
  }

  /// Whether the Moon is moving away from Earth (perigee towards apogee).
  static bool isOutbound(DateTime nextPerigee, DateTime nextApogee) =>
      nextApogee.isBefore(nextPerigee);

  /// Eccentric anomaly in radians for a [fraction] of the orbit since
  /// perigee, from Kepler's equation `M = E - e sin E` (Newton's method).
  static double eccentricAnomaly(double fraction, {double e = eccentricity}) {
    final m = 2 * math.pi * fraction;
    var ea = m + e * math.sin(m);
    for (var i = 0; i < 6; i++) {
      ea -= (ea - e * math.sin(ea) - m) / (1 - e * math.cos(ea));
    }
    return ea;
  }
}
