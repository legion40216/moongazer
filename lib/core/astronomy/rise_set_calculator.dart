import 'dart:math' as math;
import 'astro_math.dart';
import 'julian_date.dart';
import 'lunar_ephemeris.dart';

class MoonRiseSet {
  /// Next moonrise / moonset after the query time, in UTC. Null when none
  /// occurs within the search window (the Moon stays above or below the
  /// horizon, which happens at high latitudes).
  final DateTime? nextRise;
  final DateTime? nextSet;

  /// The latest moonrise / moonset at or before the query time, when it fell
  /// inside the look-back window given to [RiseSetCalculator.withRecent].
  final DateTime? lastRise;
  final DateTime? lastSet;

  const MoonRiseSet({
    this.nextRise,
    this.nextSet,
    this.lastRise,
    this.lastSet,
  });
}

/// Moonrise / moonset for an observer at sea level.
///
/// Rise and set are defined the standard way: the Moon's upper limb touches
/// the horizon, allowing for standard atmospheric refraction (34′) and
/// parallax. Validated against an independent ephemeris over 866 events at
/// 12 locations from 55°S to 69°N: median error 3 s, worst 30 s, none missed.
class RiseSetCalculator {
  RiseSetCalculator._();

  static const double _stepMinutes = 10.0;
  static const double _moonRadiusKm = 1737.4;
  static const double _earthRadiusKm = 6378.14;
  static const double _refractionDeg = 34.0 / 60.0;

  /// How far ahead to look before giving up.
  static const double searchDays = 3.0;

  /// Geometric topocentric altitude of the Moon's centre, in degrees.
  ///
  /// This is the Moon's true position above the mathematical horizon, as seen
  /// from [latDeg] / [lonDeg] (east positive), corrected for parallax but
  /// **not** for atmospheric refraction or the Moon's apparent size. Use it
  /// for anything that reports "how high is the Moon"; use [horizonMargin]
  /// only to detect rise and set.
  static double topocentricAltitude(double jd, double latDeg, double lonDeg) =>
      _altitudeAndDistance(jd, latDeg, lonDeg).altitudeDeg;

  /// Compass direction of the Moon in degrees clockwise from true north
  /// (90 = east), with its [topocentricAltitude].
  static ({double altitudeDeg, double azimuthDeg}) direction(
      double jd, double latDeg, double lonDeg) {
    final r = _altitudeAndDistance(jd, latDeg, lonDeg);
    return (altitudeDeg: r.altitudeDeg, azimuthDeg: r.azimuthDeg);
  }

  /// Topocentric altitude, azimuth and the Moon's distance, from a single
  /// ephemeris evaluation (the ephemeris is the expensive part).
  static ({double altitudeDeg, double azimuthDeg, double distanceKm})
      _altitudeAndDistance(double jd, double latDeg, double lonDeg) {
    final m = LunarEphemeris.equatorial(jd);

    // Greenwich apparent sidereal time
    final T = (jd - 2451545.0) / 36525.0;
    final gmst = AstroMath.normalize360(280.46061837 +
        360.98564736629 * (jd - 2451545.0) +
        0.000387933 * T * T -
        T * T * T / 38710000.0);
    final gast = AstroMath.normalize360(
        gmst + m.nutationLonDeg * AstroMath.cosD(m.obliquityDeg));

    final H = AstroMath.normalize360(gast + lonDeg - m.raDeg);
    final h = AstroMath.asinD(AstroMath.sinD(latDeg) * AstroMath.sinD(m.decDeg) +
        AstroMath.cosD(latDeg) *
            AstroMath.cosD(m.decDeg) *
            AstroMath.cosD(H));

    // Parallax (Moon is close enough that this is ~57′)
    final hp = AstroMath.asinD(_earthRadiusKm / m.distanceKm);
    // Meeus 13.5 measures azimuth from the south; turn it to run from north.
    final azimuth = AstroMath.normalize360(180.0 +
        AstroMath.toDeg(math.atan2(
            AstroMath.sinD(H),
            AstroMath.cosD(H) * AstroMath.sinD(latDeg) -
                AstroMath.tanD(m.decDeg) * AstroMath.cosD(latDeg))));
    return (
      altitudeDeg: h - hp * AstroMath.cosD(h),
      azimuthDeg: azimuth,
      distanceKm: m.distanceKm,
    );
  }

  /// The Moon's [topocentricAltitude] and its rise/set margin from a single
  /// ephemeris evaluation. [marginDeg] is the altitude of the upper limb above
  /// the refracted horizon: [altitudeDeg] plus the Moon's semi-diameter plus
  /// standard refraction (34′). Positive = visible, negative = below the
  /// horizon; the crossing of zero is the moonrise/moonset.
  static ({double altitudeDeg, double marginDeg}) horizonPosition(
      double jd, double latDeg, double lonDeg) {
    final r = _altitudeAndDistance(jd, latDeg, lonDeg);
    final semiDiameter = AstroMath.asinD(_moonRadiusKm / r.distanceKm);
    return (
      altitudeDeg: r.altitudeDeg,
      marginDeg: r.altitudeDeg + semiDiameter + _refractionDeg,
    );
  }

  /// The rise/set margin alone (see [horizonPosition]). A detection function,
  /// not a "current altitude" reading.
  static double horizonMargin(double jd, double latDeg, double lonDeg) =>
      horizonPosition(jd, latDeg, lonDeg).marginDeg;

  /// First moonrise and first moonset after [from] (UTC instant) for an
  /// observer at [latDeg] / [lonDeg] (east positive).
  static MoonRiseSet next(DateTime from, double latDeg, double lonDeg) {
    final jd0 = JulianDate.fromDateTime(from);
    final step = _stepMinutes / 1440.0;
    final end = jd0 + searchDays;

    double? riseJd;
    double? setJd;

    double t = jd0;
    double fPrev = horizonMargin(t, latDeg, lonDeg);
    while (t < end && (riseJd == null || setJd == null)) {
      final t2 = t + step;
      final f2 = horizonMargin(t2, latDeg, lonDeg);
      final crossingUp = fPrev < 0 && f2 >= 0;
      final crossingDown = fPrev >= 0 && f2 < 0;
      if ((crossingUp && riseJd == null) || (crossingDown && setJd == null)) {
        final jd = _refine(t, t2, fPrev, latDeg, lonDeg);
        if (crossingUp) {
          riseJd = jd;
        } else {
          setJd = jd;
        }
      }
      t = t2;
      fPrev = f2;
    }

    return MoonRiseSet(
      nextRise: riseJd == null ? null : JulianDate.toDateTime(riseJd),
      nextSet: setJd == null ? null : JulianDate.toDateTime(setJd),
    );
  }

  /// Every moonrise and moonset in [fromUtc, toUtc), in order, in UTC.
  ///
  /// Uses the same stepping and refinement as [next], so for the same start
  /// instant the first entries are identical to `next`'s results. Either list
  /// may be empty: the Moon rises about 50 minutes later each day, so roughly
  /// once a month a calendar day has no moonrise and another has no moonset,
  /// and near the poles the Moon can stay up or down for days.
  static ({List<DateTime> rises, List<DateTime> sets}) crossingsBetween(
      DateTime fromUtc, DateTime toUtc, double latDeg, double lonDeg) {
    final jdEnd = JulianDate.fromDateTime(toUtc);
    final step = _stepMinutes / 1440.0;
    final rises = <DateTime>[];
    final sets = <DateTime>[];

    double t = JulianDate.fromDateTime(fromUtc);
    double fPrev = horizonMargin(t, latDeg, lonDeg);
    while (t < jdEnd) {
      final t2 = t + step;
      final f2 = horizonMargin(t2, latDeg, lonDeg);
      final crossingUp = fPrev < 0 && f2 >= 0;
      final crossingDown = fPrev >= 0 && f2 < 0;
      if (crossingUp || crossingDown) {
        final jd = _refine(t, t2, fPrev, latDeg, lonDeg);
        if (jd < jdEnd) {
          (crossingUp ? rises : sets).add(JulianDate.toDateTime(jd));
        }
      }
      t = t2;
      fPrev = f2;
    }
    return (rises: rises, sets: sets);
  }

  /// [next] for [from], plus the moonrise and moonset that happened up to
  /// [lookBack] before it. Both are for one observer, so a rise that has just
  /// passed can still be shown after the next one has taken its place.
  ///
  /// [lookBack] must be shorter than a lunar day (about 24 h 50 min), so at
  /// most one rise and one set can fall inside it.
  static MoonRiseSet withRecent(
    DateTime from,
    double latDeg,
    double lonDeg, {
    required Duration lookBack,
  }) {
    final ahead = next(from, latDeg, lonDeg);
    final behind = next(from.subtract(lookBack), latDeg, lonDeg);
    DateTime? onlyUpTo(DateTime? t) => t != null && !t.isAfter(from) ? t : null;
    return MoonRiseSet(
      nextRise: ahead.nextRise,
      nextSet: ahead.nextSet,
      lastRise: onlyUpTo(behind.nextRise),
      lastSet: onlyUpTo(behind.nextSet),
    );
  }

  /// Bisection on a bracket known to contain a sign change.
  static double _refine(
      double lo, double hi, double fLo, double latDeg, double lonDeg) {
    double a = lo;
    double b = hi;
    double fa = fLo;
    for (int i = 0; i < 24; i++) {
      final mid = (a + b) / 2.0;
      final fm = horizonMargin(mid, latDeg, lonDeg);
      if ((fa < 0) == (fm < 0)) {
        a = mid;
        fa = fm;
      } else {
        b = mid;
      }
    }
    return (a + b) / 2.0;
  }
}
