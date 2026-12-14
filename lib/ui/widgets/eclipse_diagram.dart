import 'package:flutter/material.dart';

import '../../core/astronomy/eclipse_calculator.dart';
import '../theme/app_theme.dart';

/// A schematic of the Sun, Moon and Earth with their shadows, above a sketch
/// of what is seen from Earth. Sizes and distances are not to scale.
class EclipseDiagram extends StatelessWidget {
  final bool isSolar;
  final EclipseType type;

  const EclipseDiagram({super.key, required this.isSolar, required this.type});

  @override
  Widget build(BuildContext context) {
    final order = isSolar ? 'Sun, Moon, Earth' : 'Sun, Earth, Moon';
    return Semantics(
      image: true,
      label: 'Illustration of a ${type.label.toLowerCase()} '
          '${isSolar ? 'solar' : 'lunar'} eclipse: $order in a line, and the '
          'view from Earth. Not to scale.',
      child: ExcludeSemantics(
        child: Column(
          children: [
            SizedBox(
              height: 110,
              width: double.infinity,
              child: CustomPaint(painter: _ShadowPainter(isSolar, type)),
            ),
            const SizedBox(height: 4),
            Text('$order  (left to right)',
                style: AppTextStyles.label(size: 10)),
            const SizedBox(height: 12),
            SizedBox(
              height: 64,
              width: 100,
              child: CustomPaint(painter: _ViewPainter(isSolar, type)),
            ),
            const SizedBox(height: 4),
            Text('View from Earth · illustration, not to scale',
                style: AppTextStyles.label(size: 10)
                    .copyWith(color: AppColors.textDim)),
          ],
        ),
      ),
    );
  }
}

class _ShadowPainter extends CustomPainter {
  final bool isSolar;
  final EclipseType type;
  _ShadowPainter(this.isSolar, this.type);

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final sun = Offset(size.width * .12, midY);
    const sunR = 28.0;
    canvas.drawCircle(sun, sunR, Paint()..color = AppColors.sun);
    if (isSolar) {
      _solar(canvas, size, sun, sunR);
    } else {
      _lunar(canvas, size, sun, sunR);
    }
  }

  /// The dark cone and the faint spreading cone behind a body.
  void _cones(Canvas canvas, Offset body, double r, double darkLength,
      double faintLength) {
    final faint = Path()
      ..moveTo(body.dx, body.dy - r)
      ..lineTo(body.dx + faintLength, body.dy - r * 2.2)
      ..lineTo(body.dx + faintLength, body.dy + r * 2.2)
      ..lineTo(body.dx, body.dy + r)
      ..close();
    canvas.drawPath(
        faint, Paint()..color = AppColors.textDim.withValues(alpha: .18));
    final dark = Path()
      ..moveTo(body.dx, body.dy - r)
      ..lineTo(body.dx + darkLength, body.dy)
      ..lineTo(body.dx, body.dy + r)
      ..close();
    canvas.drawPath(
        dark, Paint()..color = AppColors.textDim.withValues(alpha: .55));
  }

  void _solar(Canvas canvas, Size size, Offset sun, double sunR) {
    // A partial or non-central eclipse has the Moon off the Sun-Earth line.
    final offLine =
        type == EclipseType.partial || type == EclipseType.nonCentral;
    final moon = Offset(size.width * .55, sun.dy - (offLine ? 20 : 0));
    final earth = Offset(size.width * .85, sun.dy);
    const moonR = 9.0;
    const earthR = 17.0;
    final toEarth = earth.dx - earthR - moon.dx;
    // How far the dark cone reaches is what tells the types apart.
    final darkLength = switch (type) {
      EclipseType.annular => toEarth * .7,
      EclipseType.hybrid => toEarth,
      _ => toEarth + 8,
    };
    _cones(canvas, moon, moonR, darkLength, earth.dx - moon.dx);
    canvas.drawCircle(earth, earthR, Paint()..color = AppColors.apogee);
    canvas.drawCircle(moon, moonR, Paint()..color = AppColors.moonSurface);
  }

  void _lunar(Canvas canvas, Size size, Offset sun, double sunR) {
    final earth = Offset(size.width * .48, sun.dy);
    const earthR = 17.0;
    _cones(canvas, earth, earthR, size.width * .46, size.width * .5);
    canvas.drawCircle(earth, earthR, Paint()..color = AppColors.apogee);

    // Inside the dark cone, across its edge, or only in the faint one.
    final offset = switch (type) {
      EclipseType.total => 0.0,
      EclipseType.partial => 9.0,
      _ => 22.0,
    };
    final moon = Offset(size.width * .76, sun.dy + offset);
    canvas.drawCircle(
        moon,
        5,
        Paint()
          ..color = type == EclipseType.total
              ? AppColors.totalEclipseMoon
              : AppColors.moonSurface);
  }

  @override
  bool shouldRepaint(_ShadowPainter old) =>
      old.isSolar != isSolar || old.type != type;
}

class _ViewPainter extends CustomPainter {
  final bool isSolar;
  final EclipseType type;
  _ViewPainter(this.isSolar, this.type);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const r = 24.0;
    final disc = Path()..addOval(Rect.fromCircle(center: c, radius: r));

    if (isSolar) {
      canvas.drawCircle(c, r, Paint()..color = AppColors.sun);
      final (offset, moonR) = switch (type) {
        EclipseType.total => (Offset.zero, r + 1),
        EclipseType.annular => (Offset.zero, r - 4),
        EclipseType.hybrid => (Offset.zero, r - 1),
        _ => (const Offset(13, -9), r),
      };
      canvas.drawCircle(
          c + offset, moonR, Paint()..color = AppColors.moonShadow);
      return;
    }

    canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = type == EclipseType.total
              ? AppColors.totalEclipseMoon
              : AppColors.moonSurface);
    if (type == EclipseType.total) return;
    canvas.save();
    canvas.clipPath(disc);
    if (type == EclipseType.partial) {
      canvas.drawCircle(c + const Offset(20, -14), r,
          Paint()..color = AppColors.eclipseShadow);
    } else {
      // A penumbral eclipse is only a soft shading on one side.
      canvas.drawCircle(c + const Offset(22, -10), r,
          Paint()..color = AppColors.eclipseShadow.withValues(alpha: .35));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ViewPainter old) =>
      old.isSolar != isSolar || old.type != type;
}
