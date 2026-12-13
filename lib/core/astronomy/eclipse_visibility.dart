import 'eclipse_calculator.dart';
import 'julian_date.dart';
import 'rise_set_calculator.dart';

/// How much of a lunar eclipse has the Moon above the observer's horizon.
enum MoonVisibility { whole, partly, none }

/// A lunar eclipse as seen from one place. Weather and daylight are not
/// considered: this only says where the Moon is.
class LunarEclipseVisibility {
  /// The phase worth watching: the umbral (partial and total) phase, or the
  /// penumbral phase for a penumbral eclipse. UTC.
  final DateTime start;
  final DateTime end;

  final MoonVisibility visibility;

  /// First and last moment of that phase with the Moon up. Null if never.
  final DateTime? visibleFrom;
  final DateTime? visibleTo;

  /// The moment closest to greatest eclipse with the Moon up, and where the
  /// Moon is then. Null if never.
  final DateTime? bestTime;
  final double? altitudeDeg;
  final double? azimuthDeg;

  const LunarEclipseVisibility({
    required this.start,
    required this.end,
    required this.visibility,
    this.visibleFrom,
    this.visibleTo,
    this.bestTime,
    this.altitudeDeg,
    this.azimuthDeg,
  });

  static const Duration _step = Duration(minutes: 2);

  static LunarEclipseVisibility compute(
      EclipseEvent event, double latDeg, double lonDeg) {
    assert(!event.isSolar);
    final semi = (event.type == EclipseType.penumbral
            ? event.penumbralSemiDuration
            : event.partialSemiDuration) ??
        Duration.zero;
    final peak = event.date;
    final start = peak.subtract(semi);
    final end = peak.add(semi);

    final samples = <DateTime>[
      for (var t = start; t.isBefore(end); t = t.add(_step)) t,
      peak,
      end,
    ]..sort();
    final up = [
      for (final t in samples)
        if (RiseSetCalculator.horizonMargin(
                JulianDate.fromDateTime(t), latDeg, lonDeg) >
            0)
          t,
    ];
    if (up.isEmpty) {
      return LunarEclipseVisibility(
          start: start, end: end, visibility: MoonVisibility.none);
    }

    Duration fromPeak(DateTime t) => t.difference(peak).abs();
    final best =
        up.reduce((a, b) => fromPeak(b) < fromPeak(a) ? b : a);
    final at = RiseSetCalculator.direction(
        JulianDate.fromDateTime(best), latDeg, lonDeg);
    return LunarEclipseVisibility(
      start: start,
      end: end,
      visibility: up.length == samples.length
          ? MoonVisibility.whole
          : MoonVisibility.partly,
      visibleFrom: up.first,
      visibleTo: up.last,
      bestTime: best,
      altitudeDeg: at.altitudeDeg,
      azimuthDeg: at.azimuthDeg,
    );
  }
}

/// "north", "north-east" … for an azimuth in degrees from north.
String compassPoint(double azimuthDeg) {
  const points = [
    'north',
    'north-east',
    'east',
    'south-east',
    'south',
    'south-west',
    'west',
    'north-west',
  ];
  return points[((azimuthDeg % 360) / 45).round() % 8];
}
