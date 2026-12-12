import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../ui/theme/app_theme.dart';

/// Renders the moon: a real lunar photograph with a physically accurate
/// phase shadow drawn over it.
///
/// Layers (bottom → top):
///   1. soft outer glow
///   2. photo of the Moon (assets/images/moon.jpg), clipped to a circle.
///      Rotated 180° for the southern hemisphere, which is how the Moon
///      actually appears from there (north/south swapped, not mirrored).
///   3. phase shadow + rim
///
/// Shadow algorithm:
///   The dark part of the disc is a path made of one semicircle arc (the dark
///   half of the disk) plus a terminator ellipse arc that connects top to
///   bottom. cos(elongation) gives the signed x-scale of that ellipse:
///     +1  → new moon  (terminator on far side  → all dark)
///     0   → quarter   (terminator is vertical   → half dark)
///     −1  → full moon (terminator on near side  → all light)
///   For the southern hemisphere the elongation is mirrored (360° − e), which
///   together with the 180° photo rotation gives the correct southern view.
class MoonCanvasWidget extends StatelessWidget {
  static const String assetPath = 'assets/images/moon.jpg';

  final double illumination; // 0.0 – 1.0
  final double elongation; // 0° – 360° (mean elongation, 0=new, 180=full)
  final bool isNorthernHemisphere;
  final double size;

  /// What a screen reader says for the picture, e.g. "Moon waxing gibbous,
  /// 62.3 percent illuminated". Without it the picture is skipped.
  final String? semanticLabel;

  const MoonCanvasWidget({
    super.key,
    required this.illumination,
    required this.elongation,
    required this.isNorthernHemisphere,
    this.size = 220,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    // Same radius the painters use, so the photo, shadow and rim line up.
    final r = size / 2 - 2;

    final moon = SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // 1. Glow
          Positioned.fill(
            child: CustomPaint(
              painter: _MoonGlowPainter(illumination: illumination),
            ),
          ),

          // 2. Moon photo
          ClipOval(
            child: SizedBox(
              width: r * 2,
              height: r * 2,
              child: Transform.rotate(
                angle: isNorthernHemisphere ? 0 : math.pi,
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                  // If the asset is missing, fall back to a plain disc rather
                  // than crashing the whole screen.
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: AppColors.moonSurface),
                ),
              ),
            ),
          ),

          // 3. Phase shadow + rim
          Positioned.fill(
            child: CustomPaint(
              painter: _MoonShadowPainter(
                illumination: illumination,
                elongation: elongation,
                isNorthernHemisphere: isNorthernHemisphere,
              ),
            ),
          ),
        ],
      ),
    );

    final label = semanticLabel;
    if (label == null) return ExcludeSemantics(child: moon);
    return Semantics(
      label: label,
      image: true,
      child: ExcludeSemantics(child: moon),
    );
  }
}

class _MoonGlowPainter extends CustomPainter {
  final double illumination;

  const _MoonGlowPainter({required this.illumination});

  @override
  void paint(Canvas canvas, Size size) {
    if (illumination <= 0.05) return;
    final r = size.width / 2 - 2;
    final center = Offset(size.width / 2, size.height / 2);
    final glowAlpha = (illumination * 0.18).clamp(0.0, 0.18);
    canvas.drawCircle(
      center,
      r * 1.35,
      Paint()
        ..color = AppColors.moonGlow.withValues(alpha: glowAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28),
    );
  }

  @override
  bool shouldRepaint(_MoonGlowPainter old) =>
      old.illumination != illumination;
}

class _MoonShadowPainter extends CustomPainter {
  final double illumination;
  final double elongation;
  final bool isNorthernHemisphere;

  const _MoonShadowPainter({
    required this.illumination,
    required this.elongation,
    required this.isNorthernHemisphere,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 2;
    final center = Offset(size.width / 2, size.height / 2);

    canvas.save();
    canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: r)));
    _drawShadow(canvas, center, r);
    canvas.restore();

    // Rim
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  // ── Shadow path ──────────────────────────────────────────────────────────

  void _drawShadow(Canvas canvas, Offset center, double r) {
    // Mirror elongation for southern hemisphere
    final e = isNorthernHemisphere ? elongation : (360.0 - elongation);

    final shadowPaint = Paint()
      ..color = AppColors.moonShadow
      ..style = PaintingStyle.fill;

    // New moon → fully dark
    if (illumination < 0.01) {
      canvas.drawCircle(center, r, shadowPaint);
      return;
    }
    // Full moon → no shadow
    if (illumination > 0.99) return;

    final isWaxing = e < 180.0;
    // cos(e) ranges: new(0°)→1, quarter(90°)→0, full(180°)→-1
    final cosE = math.cos(e * math.pi / 180.0);

    final path = Path();
    const steps = 64;

    if (isWaxing) {
      // Shadow on the LEFT half
      // Step 1: left-semicircle arc from top → bottom (counterclockwise in screen coords)
      for (int i = 0; i <= steps; i++) {
        final t = -math.pi / 2 - math.pi * i / steps; // -π/2 → -3π/2
        final x = center.dx + r * math.cos(t);
        final y = center.dy + r * math.sin(t);
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      // Step 2: terminator ellipse from bottom → top
      // x = center.dx + r * cosE * cos(t),  y = center.dy + r * sin(t)
      // t from +π/2 (bottom) → -π/2 (top)
      for (int i = 0; i <= steps; i++) {
        final t = math.pi / 2 - math.pi * i / steps;
        final x = center.dx + r * cosE * math.cos(t);
        final y = center.dy + r * math.sin(t);
        path.lineTo(x, y);
      }
    } else {
      // Shadow on the RIGHT half
      for (int i = 0; i <= steps; i++) {
        final t = -math.pi / 2 + math.pi * i / steps; // -π/2 → +π/2
        final x = center.dx + r * math.cos(t);
        final y = center.dy + r * math.sin(t);
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      for (int i = 0; i <= steps; i++) {
        final t = math.pi / 2 - math.pi * i / steps;
        final x = center.dx + r * cosE * math.cos(t);
        final y = center.dy + r * math.sin(t);
        path.lineTo(x, y);
      }
    }

    path.close();
    canvas.drawPath(path, shadowPaint);
  }

  @override
  bool shouldRepaint(_MoonShadowPainter old) =>
      old.illumination != illumination ||
      old.elongation != elongation ||
      old.isNorthernHemisphere != isNorthernHemisphere;
}
