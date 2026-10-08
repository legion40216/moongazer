import 'dart:math' as math;
import 'astro_math.dart';

/// Geocentric equatorial position of the Moon, of date.
class LunarEquatorial {
  final double raDeg;
  final double decDeg;
  final double distanceKm;

  /// Nutation in longitude (degrees) and true obliquity (degrees); kept so
  /// sidereal time can use the same nutation as the position.
  final double nutationLonDeg;
  final double obliquityDeg;

  const LunarEquatorial({
    required this.raDeg,
    required this.decDeg,
    required this.distanceKm,
    required this.nutationLonDeg,
    required this.obliquityDeg,
  });
}

/// Moon position from Meeus "Astronomical Algorithms" Ch. 47 (first 50
/// longitude/distance terms and 30 latitude terms) plus a low-order nutation
/// series. Validated against an independent ephemeris: position within
/// 0.015° (< 1 arcminute), which gives moonrise/moonset times within about
/// 30 seconds.
class LunarEphemeris {
  LunarEphemeris._();

  /// Columns: D, M, M', F, Σl (1e-6 deg), Σr (1e-3 km).
  static const List<List<double>> _lrTerms = [
    [0, 0, 1, 0, 6288774, -20905355],
    [2, 0, -1, 0, 1274027, -3699111],
    [2, 0, 0, 0, 658314, -2955968],
    [0, 0, 2, 0, 213618, -569925],
    [0, 1, 0, 0, -185116, 48888],
    [0, 0, 0, 2, -114332, -3149],
    [2, 0, -2, 0, 58793, 246158],
    [2, -1, -1, 0, 57066, -152138],
    [2, 0, 1, 0, 53322, -170733],
    [2, -1, 0, 0, 45758, -204586],
    [0, 1, -1, 0, -40923, -129620],
    [1, 0, 0, 0, -34720, 108743],
    [0, 1, 1, 0, -30383, 104755],
    [2, 0, 0, -2, 15327, 10321],
    [0, 0, 1, 2, -12528, 0],
    [0, 0, 1, -2, 10980, 79661],
    [4, 0, -1, 0, 10675, -34782],
    [0, 0, 3, 0, 10034, -23210],
    [4, 0, -2, 0, 8548, -21636],
    [2, 1, -1, 0, -7888, 24208],
    [2, 1, 0, 0, -6766, 30824],
    [1, 0, -1, 0, -5163, -8379],
    [1, 1, 0, 0, 4987, -16675],
    [2, -1, 1, 0, 4036, -12831],
    [2, 0, 2, 0, 3994, -10445],
    [4, 0, 0, 0, 3861, -11650],
    [2, 0, -3, 0, 3665, 14403],
    [0, 1, -2, 0, -2689, -7003],
    [2, 0, -1, 2, -2602, 0],
    [2, -1, -2, 0, 2390, 10056],
    [1, 0, 1, 0, -2348, 6322],
    [2, -2, 0, 0, 2236, -9884],
    [0, 1, 2, 0, -2120, 5751],
    [0, 2, 0, 0, -2069, 0],
    [2, -2, -1, 0, 2048, -4950],
    [2, 0, 1, -2, -1773, 4130],
    [2, 0, 0, 2, -1595, 0],
    [4, -1, -1, 0, 1215, -3958],
    [0, 0, 2, 2, -1110, 0],
    [3, 0, -1, 0, -892, 3258],
    [2, 1, 1, 0, -810, 2616],
    [4, -1, -2, 0, 759, -1897],
    [0, 2, -1, 0, -713, -2117],
    [2, 2, -1, 0, -700, 2354],
    [2, 1, -2, 0, 691, 0],
    [2, -1, 0, -2, 596, 0],
    [4, 0, 1, 0, 549, -1423],
    [0, 0, 4, 0, 537, -1117],
    [4, -1, 0, 0, 520, -1571],
    [1, 0, -2, 0, -487, -1739],
  ];

  /// Columns: D, M, M', F, Σb (1e-6 deg).
  static const List<List<double>> _bTerms = [
    [0, 0, 0, 1, 5128122],
    [0, 0, 1, 1, 280602],
    [0, 0, 1, -1, 277693],
    [2, 0, 0, -1, 173237],
    [2, 0, -1, 1, 55413],
    [2, 0, -1, -1, 46271],
    [2, 0, 0, 1, 32573],
    [0, 0, 2, 1, 17198],
    [2, 0, 1, -1, 9266],
    [0, 0, 2, -1, 8822],
    [2, -1, 0, -1, 8216],
    [2, 0, -2, -1, 4324],
    [2, 0, 1, 1, 4200],
    [2, 1, 0, -1, -3359],
    [2, -1, -1, 1, 2463],
    [2, -1, 0, 1, 2211],
    [2, -1, -1, -1, 2065],
    [0, 1, -1, -1, -1870],
    [4, 0, -1, -1, 1828],
    [0, 1, 0, 1, -1794],
    [0, 0, 0, 3, -1749],
    [0, 1, -1, 1, -1565],
    [1, 0, 0, 1, -1491],
    [0, 1, 1, 1, -1475],
    [0, 1, 1, -1, -1410],
    [0, 1, 0, -1, -1344],
    [1, 0, 0, -1, -1335],
    [0, 0, 3, 1, 1107],
    [4, 0, 0, -1, 1021],
    [4, 0, -1, 1, 833],
  ];

  static double _eFactor(double m, double E) {
    final a = m.abs();
    if (a == 0) return 1.0;
    if (a == 1) return E;
    return E * E;
  }

  /// Equatorial position at Julian day [jd] (UT is fine; the ~69 s UT/TT
  /// difference moves the Moon by about 0.01°).
  static LunarEquatorial equatorial(double jd) {
    final T = (jd - 2451545.0) / 36525.0;
    final T2 = T * T;
    final T3 = T2 * T;
    final T4 = T3 * T;

    final Lp = AstroMath.normalize360(218.3164477 +
        481267.88123421 * T -
        0.0015786 * T2 +
        T3 / 538841.0 -
        T4 / 65194000.0);
    final D = AstroMath.normalize360(297.8501921 +
        445267.1114034 * T -
        0.0018819 * T2 +
        T3 / 545868.0 -
        T4 / 113065000.0);
    final M = AstroMath.normalize360(357.5291092 +
        35999.0502909 * T -
        0.0001536 * T2 +
        T3 / 24490000.0);
    final Mp = AstroMath.normalize360(134.9633964 +
        477198.8675055 * T +
        0.0087414 * T2 +
        T3 / 69699.0 -
        T4 / 14712000.0);
    final F = AstroMath.normalize360(93.2720950 +
        483202.0175233 * T -
        0.0036539 * T2 -
        T3 / 3526000.0 +
        T4 / 863310000.0);
    final A1 = AstroMath.normalize360(119.75 + 131.849 * T);
    final A2 = AstroMath.normalize360(53.09 + 479264.290 * T);
    final A3 = AstroMath.normalize360(313.45 + 481266.484 * T);
    final E = 1.0 - 0.002516 * T - 0.0000074 * T2;

    double sl = 0.0;
    double sr = 0.0;
    double sb = 0.0;
    for (final t in _lrTerms) {
      final ef = _eFactor(t[1], E);
      final a = t[0] * D + t[1] * M + t[2] * Mp + t[3] * F;
      sl += t[4] * ef * AstroMath.sinD(a);
      sr += t[5] * ef * AstroMath.cosD(a);
    }
    for (final t in _bTerms) {
      final ef = _eFactor(t[1], E);
      sb += t[4] * ef * AstroMath.sinD(t[0] * D + t[1] * M + t[2] * Mp + t[3] * F);
    }
    sl += 3958 * AstroMath.sinD(A1) +
        1962 * AstroMath.sinD(Lp - F) +
        318 * AstroMath.sinD(A2);
    sb += -2235 * AstroMath.sinD(Lp) +
        382 * AstroMath.sinD(A3) +
        175 * AstroMath.sinD(A1 - F) +
        175 * AstroMath.sinD(A1 + F) +
        127 * AstroMath.sinD(Lp - Mp) -
        115 * AstroMath.sinD(Lp + Mp);

    final lam0 = AstroMath.normalize360(Lp + sl / 1e6);
    final beta = sb / 1e6;
    final dist = 385000.56 + sr / 1000.0;

    // Nutation (low-order series, accurate to ~1 arcsecond)
    final Om = AstroMath.normalize360(125.04452 - 1934.136261 * T);
    final Ls = AstroMath.normalize360(280.4665 + 36000.7698 * T);
    final Lm = AstroMath.normalize360(218.3165 + 481267.8813 * T);
    final dpsi = (-17.20 * AstroMath.sinD(Om) -
            1.32 * AstroMath.sinD(2 * Ls) -
            0.23 * AstroMath.sinD(2 * Lm) +
            0.21 * AstroMath.sinD(2 * Om)) /
        3600.0;
    final deps = (9.20 * AstroMath.cosD(Om) +
            0.57 * AstroMath.cosD(2 * Ls) +
            0.10 * AstroMath.cosD(2 * Lm) -
            0.09 * AstroMath.cosD(2 * Om)) /
        3600.0;
    final eps0 = 23.0 +
        26.0 / 60.0 +
        21.448 / 3600.0 -
        (46.8150 * T + 0.00059 * T2 - 0.001813 * T3) / 3600.0;
    final eps = eps0 + deps;
    final lam = lam0 + dpsi;

    final ra = AstroMath.normalize360(AstroMath.toDeg(math.atan2(
        AstroMath.sinD(lam) * AstroMath.cosD(eps) -
            AstroMath.tanD(beta) * AstroMath.sinD(eps),
        AstroMath.cosD(lam))));
    final dec = AstroMath.asinD(AstroMath.sinD(beta) * AstroMath.cosD(eps) +
        AstroMath.cosD(beta) * AstroMath.sinD(eps) * AstroMath.sinD(lam));

    return LunarEquatorial(
      raDeg: ra,
      decDeg: dec,
      distanceKm: dist,
      nutationLonDeg: dpsi,
      obliquityDeg: eps,
    );
  }
}
