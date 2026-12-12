import 'package:flutter/material.dart';

import '../../core/models/next_lunar_event.dart';
import '../theme/app_theme.dart';
import 'moon_phase_icon.dart';

/// A small flat picture of an upcoming event, drawn in the same style as
/// [MoonPhaseIcon] so the two sit together in one list.
///
/// * moonrise / moonset: the Moon on a horizon line, an arrow up or down
/// * apogee / perigee: an orbit with Earth off-centre and the Moon at the far
///   or the near end of it
/// * solar eclipse: a dark disc inside a bright ring
/// * lunar eclipse: the Moon with Earth's shadow across it
/// * a phase: the [MoonPhaseIcon] for it
///
/// The row beside it always says the event in words, so the icon is hidden
/// from screen readers.
class EventIcon extends StatelessWidget {
  final LunarEventKind kind;
  final double size;

  /// Which way a phase is lit; only used for the phase kinds.
  final bool isNorthernHemisphere;

  const EventIcon({
    super.key,
    required this.kind,
    this.size = 24,
    this.isNorthernHemisphere = true,
  });

  @override
  Widget build(BuildContext context) {
    final elongation = phaseElongation(kind);
    if (elongation != null) {
      return MoonPhaseIcon(
        elongation: elongation,
        isNorthernHemisphere: isNorthernHemisphere,
        size: size,
      );
    }
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: EventIconPainter(kind),
      ),
    );
  }
}

class EventIconPainter extends CustomPainter {
  final LunarEventKind kind;

  const EventIconPainter(this.kind);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    switch (kind) {
      case LunarEventKind.moonrise:
        _paintHorizon(canvas, s, rising: true);
      case LunarEventKind.moonset:
        _paintHorizon(canvas, s, rising: false);
      case LunarEventKind.apogee:
        _paintOrbit(canvas, s, moonAtFarEnd: true);
      case LunarEventKind.perigee:
        _paintOrbit(canvas, s, moonAtFarEnd: false);
      case LunarEventKind.solarEclipse:
        _paintSolarEclipse(canvas, s);
      case LunarEventKind.lunarEclipse:
        _paintLunarEclipse(canvas, s);
      default:
        // Phases have MoonPhaseIcon; nothing else is listed with an icon.
        canvas.drawCircle(Offset(s / 2, s / 2), s * .3,
            Paint()..color = AppColors.textDim);
    }
  }

  Paint _line(double s, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = s * .07
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;

  void _paintHorizon(Canvas canvas, double s, {required bool rising}) {
    final horizonY = s * .72;
    final moon = Rect.fromCircle(center: Offset(s * .5, horizonY), radius: s * .26);

    // The part of the Moon above the horizon.
    canvas.drawArc(moon, 3.141592653589793, 3.141592653589793, true,
        Paint()..color = AppColors.moonSurface);
    canvas.drawLine(Offset(s * .08, horizonY), Offset(s * .92, horizonY),
        _line(s, AppColors.textSecondary));

    // The arrow: up as the Moon comes up, down as it goes.
    final tip = rising ? s * .10 : s * .34;
    final tail = rising ? s * .34 : s * .10;
    final wing = rising ? s * .10 : -s * .10;
    final arrow = Path()
      ..moveTo(s * .5, tail)
      ..lineTo(s * .5, tip)
      ..moveTo(s * .5 - s * .10, tip + wing)
      ..lineTo(s * .5, tip)
      ..lineTo(s * .5 + s * .10, tip + wing);
    canvas.drawPath(arrow, _line(s, AppColors.accent));
  }

  void _paintOrbit(Canvas canvas, double s, {required bool moonAtFarEnd}) {
    final c = Offset(s * .5, s * .5);
    final orbit = Rect.fromCenter(center: c, width: s * .84, height: s * .42);
    canvas.drawOval(orbit, _line(s, AppColors.textDim));

    // Earth sits at a focus, so one end of the orbit is near it, one far.
    final earth = Offset(s * .27, s * .5);
    canvas.drawCircle(earth, s * .08, Paint()..color = AppColors.textSecondary);

    final moonX = moonAtFarEnd ? s * .92 : s * .08;
    canvas.drawCircle(
      Offset(moonX, s * .5),
      s * .075,
      Paint()..color = moonAtFarEnd ? AppColors.apogee : AppColors.accent,
    );
  }

  void _paintSolarEclipse(Canvas canvas, double s) {
    final c = Offset(s * .5, s * .5);
    canvas.drawCircle(c, s * .37, _line(s, AppColors.sun)..strokeWidth = s * .09);
    canvas.drawCircle(c, s * .29, Paint()..color = AppColors.moonShadow);
  }

  void _paintLunarEclipse(Canvas canvas, double s) {
    final c = Offset(s * .5, s * .5);
    final r = s * .36;
    canvas.drawCircle(c, r, Paint()..color = AppColors.moonSurface);

    // Earth's shadow, cut to the Moon's disc.
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.drawCircle(Offset(s * .5 + r * .75, s * .5), r,
        Paint()..color = AppColors.eclipseShadow);
    canvas.restore();

    canvas.drawCircle(c, r, _line(s, AppColors.textDim)..strokeWidth = s * .04);
  }

  @override
  bool shouldRepaint(EventIconPainter old) => old.kind != kind;
}
