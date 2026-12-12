import 'dart:math' as math;

import 'astro_math.dart';
import 'julian_date.dart';

/// The Sun's altitude for an observer, and when it crosses a given altitude.
///
/// Position from Meeus "Astronomical Algorithms" 2nd ed., chapter 25
/// (low precision, about 0.01°). Checked against an independent ephemeris in
/// `test/astronomy/sun_times_test.dart`.
class SunTimes {
  SunTimes._();

  /// Altitude of the Sun's centre at sunrise and sunset: its upper edge on the
  /// horizon, allowing for 34′ of atmospheric refraction.
  static const double horizon = -0.833;

  /// Below this the sky is as dark as it gets (astronomical twilight ends).
  static const double fullDarkness = -18.0;

  static const Duration _step = Duration(minutes: 10);

  /// Geometric altitude of the Sun's centre, in degrees.
  static double altitude(DateTime utc, double latDeg, double lonDeg) {
    final jd = JulianDate.fromDateTime(utc);
    final t = JulianDate.julianCenturies(jd);

    final l0 = 280.46646 + 36000.76983 * t + 0.0003032 * t * t;
    final m = 357.52911 + 35999.05029 * t - 0.0001537 * t * t;
    final c = (1.914602 - 0.004817 * t) * AstroMath.sinD(m) +
        (0.019993 - 0.000101 * t) * AstroMath.sinD(2 * m) +
        0.000289 * AstroMath.sinD(3 * m);
    final omega = 125.04 - 1934.136 * t;
    final lambda = l0 + c - 0.00569 - 0.00478 * AstroMath.sinD(omega);
    final eps = 23.439291 - 0.0130042 * t + 0.00256 * AstroMath.cosD(omega);

    final sinDec = AstroMath.sinD(eps) * AstroMath.sinD(lambda);
    final dec = AstroMath.asinD(sinDec);
    final ra = AstroMath.toDeg(math.atan2(
        AstroMath.cosD(eps) * AstroMath.sinD(lambda), AstroMath.cosD(lambda)));

    final gmst = 280.46061837 +
        360.98564736629 * (jd - 2451545.0) +
        0.000387933 * t * t;
    final hourAngle = AstroMath.normalize360(gmst + lonDeg - ra);

    return AstroMath.asinD(AstroMath.sinD(latDeg) * sinDec +
        AstroMath.cosD(latDeg) *
            AstroMath.cosD(dec) *
            AstroMath.cosD(hourAngle));
  }

  /// The first time in (from, to] that the Sun moves down through
  /// [altitudeDeg] (or up through it when [rising]), or null if it never does.
  static DateTime? crossing(
    DateTime from,
    DateTime to,
    double latDeg,
    double lonDeg, {
    required double altitudeDeg,
    required bool rising,
  }) {
    bool past(DateTime t) =>
        (altitude(t, latDeg, lonDeg) >= altitudeDeg) == rising;

    var a = from.toUtc();
    var wasPast = past(a);
    while (a.isBefore(to)) {
      var b = a.add(_step);
      if (b.isAfter(to)) b = to.toUtc();
      final isPast = past(b);
      if (isPast && !wasPast) {
        var lo = a;
        var hi = b;
        while (hi.difference(lo) > const Duration(seconds: 1)) {
          final mid = lo.add(hi.difference(lo) ~/ 2);
          if (past(mid)) {
            hi = mid;
          } else {
            lo = mid;
          }
        }
        return hi;
      }
      a = b;
      wasPast = isPast;
    }
    return null;
  }
}
