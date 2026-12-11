import 'dart:math' as math;

import 'julian_date.dart';
import 'rise_set_calculator.dart';

/// The Moon's place in one observer's sky at one instant.
class MoonSkySample {
  final DateTime timeUtc;

  /// Geometric topocentric altitude of the Moon's centre, in degrees
  /// (see [RiseSetCalculator.topocentricAltitude]). Negative = below the
  /// mathematical horizon.
  final double altitudeDeg;

  /// True while the Moon is visible above the refracted horizon, the same
  /// test that defines moonrise and moonset. Because refraction and the
  /// Moon's radius lift it into view, this turns true when [altitudeDeg] is
  /// still about -0.8 deg.
  final bool isUp;

  const MoonSkySample({
    required this.timeUtc,
    required this.altitudeDeg,
    required this.isUp,
  });
}

/// The Moon's altitude over one stretch of time (normally a local calendar
/// day) for one observer, plus the moonrises and moonsets inside it.
///
/// The altitude curve is the primary data; rise and set are the points where
/// it crosses the horizon, found by the same code as [RiseSetCalculator.next].
/// A day can legitimately contain no rise, no set, or neither (the Moon stays
/// up or down all day), so [rises] and [sets] may be empty.
class MoonTrajectory {
  static const Duration defaultStep = Duration(minutes: 15);

  final DateTime startUtc;
  final DateTime endUtc;
  final double latitude;
  final double longitude;

  /// Evenly spaced from [startUtc]; the last sample is exactly [endUtc].
  final List<MoonSkySample> samples;
  final List<DateTime> rises;
  final List<DateTime> sets;

  const MoonTrajectory._({
    required this.startUtc,
    required this.endUtc,
    required this.latitude,
    required this.longitude,
    required this.samples,
    required this.rises,
    required this.sets,
  });

  /// Samples [startUtc] to [endUtc] every [step] and finds the horizon
  /// crossings inside. Callers pass the window, so DST days (23 or 25 hours)
  /// work without this class knowing about time zones.
  factory MoonTrajectory.compute({
    required DateTime startUtc,
    required DateTime endUtc,
    required double latitude,
    required double longitude,
    Duration step = defaultStep,
  }) {
    final start = startUtc.toUtc();
    final end = endUtc.toUtc();
    assert(end.isAfter(start), 'trajectory window must be non-empty');
    assert(step > Duration.zero, 'step must be positive');

    final samples = <MoonSkySample>[];
    for (var t = start; t.isBefore(end); t = t.add(step)) {
      samples.add(sampleAt(t, latitude, longitude));
    }
    samples.add(sampleAt(end, latitude, longitude));

    final crossings =
        RiseSetCalculator.crossingsBetween(start, end, latitude, longitude);
    return MoonTrajectory._(
      startUtc: start,
      endUtc: end,
      latitude: latitude,
      longitude: longitude,
      samples: List.unmodifiable(samples),
      rises: List.unmodifiable(crossings.rises),
      sets: List.unmodifiable(crossings.sets),
    );
  }

  /// One evaluation for the "now" marker: no window needed.
  static MoonSkySample sampleAt(
      DateTime utc, double latitude, double longitude) {
    final p = RiseSetCalculator.horizonPosition(
        JulianDate.fromDateTime(utc), latitude, longitude);
    return MoonSkySample(
      timeUtc: utc.toUtc(),
      altitudeDeg: p.altitudeDeg,
      isUp: p.marginDeg > 0,
    );
  }

  MoonSkySample at(DateTime utc) => sampleAt(utc, latitude, longitude);

  bool get hasRise => rises.isNotEmpty;
  bool get hasSet => sets.isNotEmpty;

  /// No horizon crossing in the window and the Moon is up throughout.
  bool get staysAbove => !hasRise && !hasSet && samples.first.isUp;

  /// No horizon crossing in the window and the Moon is down throughout.
  bool get staysBelow => !hasRise && !hasSet && !samples.first.isUp;

  double get maxAltitudeDeg =>
      samples.map((s) => s.altitudeDeg).reduce(math.max);
  double get minAltitudeDeg =>
      samples.map((s) => s.altitudeDeg).reduce(math.min);

  bool contains(DateTime utc) =>
      !utc.isBefore(startUtc) && !utc.isAfter(endUtc);

  /// Position of [utc] within the window, 0 at the start and 1 at the end.
  double fractionOf(DateTime utc) =>
      utc.difference(startUtc).inMicroseconds /
      endUtc.difference(startUtc).inMicroseconds;
}
