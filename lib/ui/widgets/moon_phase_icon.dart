import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A small flat picture of the Moon at a given phase, drawn from the same
/// numbers the big Moon uses so the two always agree.
///
/// [elongation] is the true elongation in degrees (0 new, 90 first quarter,
/// 180 full, 270 last quarter); it decides the shape and which side is lit.
/// [isNorthernHemisphere] flips the lit side for a southern-hemisphere view.
///
/// Screen readers skip the icon unless [semanticLabel] is given: wherever it
/// sits beside text that already names the phase, a second "image" would only
/// add noise. Pass a label where the icon is the only statement of the phase.
class MoonPhaseIcon extends StatelessWidget {
  final double elongation;
  final bool isNorthernHemisphere;
  final double size;
  final String? semanticLabel;

  const MoonPhaseIcon({
    super.key,
    required this.elongation,
    required this.isNorthernHemisphere,
    this.size = 32,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final icon = CustomPaint(
      size: Size.square(size),
      painter: _MoonPhaseIconPainter(elongation, isNorthernHemisphere),
    );
    final label = semanticLabel;
    if (label == null) return ExcludeSemantics(child: icon);
    return Semantics(label: label, image: true, child: icon);
  }
}

class _MoonPhaseIconPainter extends CustomPainter {
  final double elongation;
  final bool northern;

  _MoonPhaseIconPainter(this.elongation, this.northern);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1;
    final disc = Rect.fromCircle(center: c, radius: r);

    // The unlit disc.
    canvas.drawCircle(c, r, Paint()..color = AppColors.moonShadow);

    final e = elongation * math.pi / 180.0;
    final waxing = elongation < 180.0;
    // Waxing Moon is lit on the right in the northern hemisphere, on the left
    // in the southern one; waning is the reverse.
    final litRight = waxing == northern;
    final cosE = math.cos(e);
    final illuminated = (1 - cosE) / 2;

    if (illuminated > 0.004) {
      // Lit region = the lit half-disc, with the terminator (an ellipse of
      // half-width r*|cos e|) added to it for a gibbous Moon and cut out of it
      // for a crescent.
      final path = Path()
        ..arcTo(disc, -math.pi / 2, litRight ? math.pi : -math.pi, true);

      final halfWidth = math.max(r * cosE.abs(), 0.01);
      final ellipse = Rect.fromCenter(
          center: c, width: halfWidth * 2, height: r * 2);
      final crescent = illuminated < 0.5;
      // The terminator bulges toward the lit side for a crescent, away from it
      // for a gibbous Moon.
      final bulgeRight = crescent == litRight;
      path.arcTo(ellipse, math.pi / 2, bulgeRight ? -math.pi : math.pi, false);
      path.close();

      canvas.drawPath(path, Paint()..color = AppColors.moonSurface);
    }

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = AppColors.textDim,
    );
  }

  @override
  bool shouldRepaint(_MoonPhaseIconPainter old) =>
      old.elongation != elongation || old.northern != northern;
}
