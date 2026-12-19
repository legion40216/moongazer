import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/astronomy/moon_lighting.dart';

/// Master switch for the glow around the shader moon. Set to false to turn it
/// off everywhere (its shader is then not even loaded).
const bool kMoonGlow = true;

/// The look of the glow. Tune on a real device.
///
/// What it is: a faint, cool-white bloom that hugs the sunlit edge of the
/// Moon. It is brightest right at the limb, falls off over about [reach] Moon
/// radii and is exactly zero beyond that. It follows the phase twice over:
/// WHERE it glows comes from the shader (the lit part of the limb, from the
/// Sun direction), and HOW MUCH comes from [gain] (the lit fraction).
class MoonGlow {
  const MoonGlow._();

  /// Peak opacity at the limb on a full moon (0 = off, ~0.6 = strong).
  static const double strength = 0.55;

  /// How far the glow reaches past the limb, in Moon radii.
  static const double reach = 0.3;

  /// Below 1 keeps a crescent's glow present but clearly quieter than full.
  static const double phaseCurve = 0.6;

  /// Glow kept on the unlit limb, as a fraction of the lit side's: a hint of
  /// separation between the dark edge and the black sky (0 = none).
  static const double ambient = 0.15;

  /// A light, cool blue-white.
  static const Color tint = Color(0xFFBCD2FF);

  /// 0 at new moon, 1 at full moon, for a lit fraction in 0..1.
  static double gain(double litFraction) =>
      math.pow(litFraction.clamp(0.0, 1.0), phaseCurve).toDouble();

  /// Side of the square the glow is drawn in, for a Moon disc of [discDiameter].
  static double canvasSide(double discDiameter) => discDiameter * (1 + reach);
}

/// The glow shader, loaded once and shared. Null if it can't be loaded: the
/// Moon then simply has no glow.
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

/// Paints the glow into a square of [MoonGlow.canvasSide]. Repaints only when
/// the Sun direction, size or strength changes, never on a drag.
class MoonGlowPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final Vec3 sun;
  final double discRadius; // pixels

  const MoonGlowPainter({
    required this.shader,
    required this.sun,
    required this.discRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final intensity =
        MoonGlow.strength * MoonGlow.gain(MoonLighting.litFraction(sun));
    if (intensity <= 0) return;
    const tint = MoonGlow.tint;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, sun.x)
      ..setFloat(3, sun.y)
      ..setFloat(4, sun.z)
      ..setFloat(5, tint.r)
      ..setFloat(6, tint.g)
      ..setFloat(7, tint.b)
      ..setFloat(8, intensity)
      ..setFloat(9, MoonGlow.reach)
      ..setFloat(10, discRadius)
      ..setFloat(11, MoonGlow.ambient);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(MoonGlowPainter old) =>
      old.shader != shader ||
      old.sun.x != sun.x ||
      old.sun.y != sun.y ||
      old.sun.z != sun.z ||
      old.discRadius != discRadius;
}
