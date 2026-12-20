import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/astronomy/moon_lighting.dart';

/// Master switch for the glow around the shader moon.
const bool kMoonGlow = true;

/// MoonGazer Lunar Glow v1.0.
///
/// Four artistic controls are exposed. The colour palette and dual-layer
/// profile remain fixed so the effect stays consistent across phases.
class MoonGlow {
  const MoonGlow._();

  /// Peak radiance on the illuminated limb.
  static const double glowIntensity = 0.85;

  /// Outer radius of the glow area, as a multiple of the Moon radius.
  static const double atmosphereScale = 1.24;

  /// Residual radiance on the unilluminated limb.
  static const double darkSideIntensity = 0.12;

  /// Exponent of the broad haze on the illuminated side.
  /// Lower values spread the haze farther from the lunar limb.
  static const double hazeFalloffLit = 2.6;

  // Fixed visual palette and dual-layer profile.
  static const Color glowColorSunlit = Color(0xFFDCE8FF);
  static const Color glowColorDark = Color(0xFF6E8EC4);
  static const double coreFalloff = 5.5;
  static const double hazeFalloffDark = 4.2;
  static const double coreMix = 0.6;
  static const double phaseBias = 0.075;
  static const double phaseWrap = 0.425;

  /// Side of the square glow canvas for a Moon disc of [discDiameter].
  /// atmosphereScale is a radius ratio, so it is also the diameter ratio.
  static double canvasSide(double discDiameter) =>
      discDiameter * atmosphereScale;
}

/// Loads the glow shader independently; failure leaves the Moon unaffected.
class MoonGlowProgram {
  const MoonGlowProgram._();

  static Future<ui.FragmentProgram?>? _cached;
  static Future<ui.FragmentProgram?> load() => _cached ??= _load();

  static Future<ui.FragmentProgram?> _load() async {
    if (!kMoonGlow) return null;
    try {
      return await ui.FragmentProgram.fromAsset('shaders/moon_glow.frag');
    } catch (e) {
      debugPrint('MoonGlow: drawing the Moon without a glow ($e)');
      return null;
    }
  }
}

/// Paints the phase-responsive glow behind the opaque Moon disc.
class MoonGlowPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final Vec3 sun;
  final double discRadius;

  const MoonGlowPainter({
    required this.shader,
    required this.sun,
    required this.discRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sunlit = MoonGlow.glowColorSunlit;
    final dark = MoonGlow.glowColorDark;

    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, sun.x)
      ..setFloat(3, sun.y)
      ..setFloat(4, sun.z)
      ..setFloat(5, sunlit.r)
      ..setFloat(6, sunlit.g)
      ..setFloat(7, sunlit.b)
      ..setFloat(8, dark.r)
      ..setFloat(9, dark.g)
      ..setFloat(10, dark.b)
      ..setFloat(11, MoonGlow.glowIntensity)
      ..setFloat(12, MoonGlow.darkSideIntensity)
      ..setFloat(13, MoonGlow.atmosphereScale)
      ..setFloat(14, MoonGlow.hazeFalloffLit)
      ..setFloat(15, discRadius);

    // Add emitted RGB radiance without applying alpha a second time. The
    // shader writes zero alpha and premultiplied radiance for BlendMode.plus.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = shader
        ..blendMode = BlendMode.plus,
    );
  }

  @override
  bool shouldRepaint(MoonGlowPainter old) =>
      old.shader != shader ||
      old.sun.x != sun.x ||
      old.sun.y != sun.y ||
      old.sun.z != sun.z ||
      old.discRadius != discRadius;
}
