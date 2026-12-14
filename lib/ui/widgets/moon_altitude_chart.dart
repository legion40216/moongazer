import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../core/astronomy/moon_trajectory.dart';
import '../../services/time_zone_service.dart';
import '../theme/app_theme.dart';
import 'moon_phase_icon.dart';

final _clockFmt = DateFormat('HH:mm');

/// One sentence for days that are missing a moonrise, a moonset, or both, or
/// null for an ordinary day. These are normal, not errors: the Moon rises
/// about 50 minutes later each day, so about once a month a day has no
/// moonrise and another has no moonset, and near the poles it can stay up or
/// down for days.
String? moonDayNote(MoonTrajectory t) {
  if (t.staysAbove) return 'The Moon stays above the horizon all day.';
  if (t.staysBelow) return 'The Moon stays below the horizon all day.';
  if (!t.hasRise) return 'No moonrise on this date.';
  if (!t.hasSet) return 'No moonset on this date.';
  return null;
}

MoonSkySample _peakOf(MoonTrajectory t) =>
    t.samples.reduce((a, b) => b.altitudeDeg > a.altitudeDeg ? b : a);

/// What a screen reader says for the chart.
String moonAltitudeSummary({
  required MoonTrajectory trajectory,
  required DateTime nowUtc,
  required String? timeZoneName,
}) {
  String clock(DateTime utc) =>
      _clockFmt.format(TimeZoneService.toZone(utc, timeZoneName));
  final b = StringBuffer('Moon altitude through the day. ');
  final peak = _peakOf(trajectory);
  if (peak.altitudeDeg > 0) {
    b.write('Highest at ${clock(peak.timeUtc)}, '
        '${peak.altitudeDeg.round()} degrees. ');
  }
  for (final r in trajectory.rises) {
    b.write('Moonrise ${clock(r)}. ');
  }
  for (final s in trajectory.sets) {
    b.write('Moonset ${clock(s)}. ');
  }
  final note = moonDayNote(trajectory);
  if (note != null) b.write('$note ');
  if (trajectory.contains(nowUtc)) {
    final now = trajectory.at(nowUtc);
    b.write(now.isUp
        ? 'The Moon is above the horizon now, '
            '${math.max(0, now.altitudeDeg.round())} degrees high.'
        : 'The Moon is below the horizon now.');
  }
  return b.toString().trim();
}

/// Where things sit in the chart. Shared by the painter and the marker so the
/// two always agree.
class _ChartGeometry {
  static const double topPad = 14; // room for the peak label
  static const double bottomPad = 16; // room for the time labels

  final Size size;
  final double lo;
  final double hi;

  _ChartGeometry(this.size, MoonTrajectory t)
      : hi = math.max(t.maxAltitudeDeg, 20.0),
        // Show some of the below-horizon part, but not 60 deg of it: the
        // curve flattens at the floor instead of shrinking everything else.
        lo = t.minAltitudeDeg.clamp(-40.0, -15.0).toDouble();

  double get plotTop => topPad;
  double get plotBottom => size.height - bottomPad;

  double x(double fraction) => fraction.clamp(0.0, 1.0).toDouble() * size.width;

  double y(double altitudeDeg) {
    final a = altitudeDeg.clamp(lo, hi).toDouble();
    return plotBottom - (a - lo) / (hi - lo) * (plotBottom - plotTop);
  }

  double get horizonY => y(0);
}

/// The Moon's altitude across one local day: a curve through the whole day
/// with the horizon at 0 degrees, rise and set where it crosses, and a marker
/// for where the Moon is right now. Above the horizon the curve is solid
/// green, below it is dim and dashed.
class MoonAltitudeChart extends StatelessWidget {
  static const double height = 124;
  static const double markerSize = 18;

  final MoonTrajectory trajectory;
  final DateTime nowUtc;
  final double elongation;
  final bool isNorthernHemisphere;
  final String? timeZoneName;

  /// Replaces the default screen-reader text, which describes a calendar day.
  final String? semanticsLabel;

  const MoonAltitudeChart({
    super.key,
    required this.trajectory,
    required this.nowUtc,
    required this.elongation,
    required this.isNorthernHemisphere,
    required this.timeZoneName,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final span = trajectory.endUtc.difference(trajectory.startUtc);
    final ticks = <({double fraction, String label})>[
      for (var k = 0; k <= 4; k++)
        (
          fraction: k / 4,
          label: _clockFmt.format(TimeZoneService.toZone(
              trajectory.startUtc.add(span * k ~/ 4), timeZoneName)),
        ),
    ];

    return Semantics(
      container: true,
      label: semanticsLabel ??
          moonAltitudeSummary(
            trajectory: trajectory,
            nowUtc: nowUtc,
            timeZoneName: timeZoneName,
          ),
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: LayoutBuilder(builder: (context, constraints) {
            final size = Size(constraints.maxWidth, height);
            final children = <Widget>[
              Positioned.fill(
                child: CustomPaint(painter: _AltitudePainter(trajectory, ticks)),
              ),
            ];
            if (trajectory.contains(nowUtc)) {
              final g = _ChartGeometry(size, trajectory);
              final now = trajectory.at(nowUtc);
              const half = markerSize / 2;
              final cx = g
                  .x(trajectory.fractionOf(nowUtc))
                  .clamp(half, math.max(half, size.width - half))
                  .toDouble();
              final cy = g
                  .y(now.altitudeDeg)
                  .clamp(half, size.height - half)
                  .toDouble();
              children.add(Positioned(
                left: cx - half,
                top: cy - half,
                child: Opacity(
                  key: const Key('moonAltitudeMarker'),
                  // Dimmed while the Moon is below the horizon.
                  opacity: now.isUp ? 1.0 : 0.45,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.card,
                      border: Border.all(
                        color: now.isUp ? AppColors.accent : AppColors.textDim,
                      ),
                    ),
                    child: SizedBox(
                      width: markerSize,
                      height: markerSize,
                      child: Center(
                        child: MoonPhaseIcon(
                          elongation: elongation,
                          isNorthernHemisphere: isNorthernHemisphere,
                          size: markerSize - 4,
                        ),
                      ),
                    ),
                  ),
                ),
              ));
            }
            return Stack(children: children);
          }),
        ),
      ),
    );
  }
}

class _AltitudePainter extends CustomPainter {
  final MoonTrajectory trajectory;
  final List<({double fraction, String label})> ticks;

  const _AltitudePainter(this.trajectory, this.ticks);

  static TextPainter _text(String s) => TextPainter(
        text: TextSpan(
          text: s,
          style: AppTextStyles.label(size: 8).copyWith(color: AppColors.textDim),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  /// [path] cut into short dashes.
  static Path _dashed(Path path, {double dash = 4, double gap = 4}) {
    final out = Path();
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        out.addPath(
            metric.extractPath(d, math.min(d + dash, metric.length)), Offset.zero);
        d += dash + gap;
      }
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final g = _ChartGeometry(size, trajectory);
    final horizonY = g.horizonY;

    // The altitude curve through the whole window.
    final curve = Path();
    for (var i = 0; i < trajectory.samples.length; i++) {
      final s = trajectory.samples[i];
      final x = g.x(trajectory.fractionOf(s.timeUtc));
      final y = g.y(s.altitudeDeg);
      if (i == 0) {
        curve.moveTo(x, y);
      } else {
        curve.lineTo(x, y);
      }
    }

    // Above the horizon: faint fill and a solid green line.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, size.width, horizonY));
    final fill = Path.from(curve)
      ..lineTo(size.width, horizonY)
      ..lineTo(0, horizonY)
      ..close();
    canvas.drawPath(
        fill, Paint()..color = AppColors.accent.withValues(alpha: .10));
    canvas.drawPath(
      curve,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();

    // Below the horizon: dim and dashed.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, horizonY, size.width, size.height));
    canvas.drawPath(
      _dashed(curve),
      Paint()
        ..color = AppColors.textDim.withValues(alpha: .7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    canvas.restore();

    // The horizon, 0 degrees.
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      Paint()
        ..color = AppColors.textDim.withValues(alpha: .5)
        ..strokeWidth = 1,
    );

    // Highest point.
    final peak = _peakOf(trajectory);
    if (peak.altitudeDeg > 0) {
      final tp = _text('${peak.altitudeDeg.round()}°');
      final px = g.x(trajectory.fractionOf(peak.timeUtc));
      tp.paint(
        canvas,
        Offset(
          (px - tp.width / 2).clamp(0.0, math.max(0.0, size.width - tp.width)),
          g.y(peak.altitudeDeg) - tp.height - 3,
        ),
      );
    }

    // Moonrise and moonset where the curve crosses. Labels sit in the two
    // quadrants the curve never enters: right-below a rise, right-above a set.
    final dot = Paint()..color = AppColors.accent;
    void crossing(DateTime utc, String label, {required bool isRise}) {
      final x = g.x(trajectory.fractionOf(utc));
      canvas.drawCircle(Offset(x, horizonY), 3, dot);
      final tp = _text(label);
      final fitsRight = x + 5 + tp.width <= size.width;
      final dx = fitsRight ? x + 5 : x - 5 - tp.width;
      // Right of a rise the curve is above the line; left of it, below.
      final above = isRise ? !fitsRight : fitsRight;
      tp.paint(canvas, Offset(dx, above ? horizonY - tp.height - 3 : horizonY + 3));
    }

    for (final r in trajectory.rises) {
      crossing(r, 'RISE', isRise: true);
    }
    for (final s in trajectory.sets) {
      crossing(s, 'SET', isRise: false);
    }

    // Time labels along the bottom.
    for (final t in ticks) {
      final tp = _text(t.label);
      final dx = t.fraction <= 0
          ? 0.0
          : t.fraction >= 1
              ? size.width - tp.width
              : t.fraction * size.width - tp.width / 2;
      tp.paint(canvas, Offset(dx, size.height - tp.height));
    }
  }

  @override
  bool shouldRepaint(covariant _AltitudePainter old) =>
      old.trajectory != trajectory || !listEquals(old.ticks, ticks);
}
