import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/astronomy/moon_lighting.dart';

/// Master switch for the light around the shader moon. When false the Moon is
/// drawn without it (and the shader is never loaded).
const bool kLunarRadiance = true;

/// Lunar Radiance: the soft blue-white light that blooms around the Moon.
///
/// It is not a halo ring. It is brightest on the sunlit limb and fades away
/// from the Moon over about half a radius; the unlit limb keeps only a faint
/// trace. All numbers were fitted to a reference render of a 71% waxing
/// gibbous (see tool/lunar_radiance_reference.py), then checked on every phase.
///
/// `shaders/lunar_radiance.frag` does the drawing. [radial] and [lit] repeat
/// its maths in plain Dart so the fit can be unit-tested.
class LunarRadiance {
  const LunarRadiance._();

  // --- Radial profile: how far the light reaches beyond the limb. ---
  // Distances are in Moon radii, measured from the limb.

  /// Brightness of the tight core at the limb (0..1).
  static const double nearAmp = 0.56;

  /// Brightness of the wide bloom at the limb (0..1).
  static const double farAmp = 0.36;

  /// How quickly the core fades with distance.
  static const double nearScale = 0.09;

  /// How quickly the wide bloom fades with distance.
  static const double farScale = 0.40;

  /// Where the light starts to be forced down to nothing.
  static const double fadeStart = 0.30;

  /// Where the light is exactly zero. Sets the size of the canvas.
  static const double reach = 0.55;

  /// Overall strength multiplier. 1.0 matches the reference.
  static const double intensity = 1.0;

  // --- Dark side: what is left on the unlit limb. ---

  /// Share of the lit-side brightness kept on the dark limb, at the limb.
  static const double darkNear = 0.30;

  /// The same share, far from the limb.
  static const double darkFar = 0.19;

  /// Distance over which darkNear turns into darkFar.
  static const double darkSpan = 0.35;

  /// The fraction of the Moon lit in the reference render (a 71% gibbous). The
  /// dark limb's light is scattered from the lit part, so it is this strong at
  /// this phase or fuller and fades to nothing at new moon.
  static const double darkRefIllumination = 0.71;

  // --- Sun window: which parts of the limb count as lit. ---

  /// Window start: at or below this, the limb is unlit.
  static const double windowLo = -0.33;

  /// Window end: at or above this, the limb is fully lit.
  static const double windowHi = 0.90;

  /// How far the sampled surface normal tilts towards the viewer.
  static const double cosPhi = 0.40;

  // --- Colour: white-blue at the limb, deeper blue further out (RGB 0..1). ---
  static const List<double> tintNear = [0.86, 0.93, 1.0];
  static const List<double> tintFar = [0.62, 0.75, 1.0];

  /// Distance over which the tint moves from near to far.
  static const double tintSpan = 0.30;

  /// Moon diameter as a share of the screen width in the Moon Viewer, so the
  /// light is not cut off at the sides (width / this = Moon diameter).
  static const double viewerWidthDivisor = 1.38;

  /// Side of the square canvas for a Moon disc of [discDiameter].
  static double canvasSide(double discDiameter) => discDiameter * (1.0 + reach);

  static double _smoothstep(double a, double b, double x) {
    final t = ((x - a) / (b - a)).clamp(0.0, 1.0).toDouble();
    return t * t * (3.0 - 2.0 * t);
  }

  /// How much of the reference dark-side light a phase keeps (0..1).
  static double darkScale(Vec3 sun) =>
      (((1.0 + sun.z) / 2.0) / darkRefIllumination).clamp(0.0, 1.0).toDouble();

  /// Brightness (0..1, before tint and the dark/lit mix) at distance [d] Moon
  /// radii beyond the limb. Zero at or past [reach].
  static double radial(double d) {
    if (d <= 0.0 || d >= reach) return 0.0;
    final raw =
        nearAmp * math.exp(-d / nearScale) + farAmp * math.exp(-d / farScale);
    return raw * (1.0 - _smoothstep(fadeStart, reach, d));
  }

  /// How lit the limb is in direction ([dirX], [dirY]) (unit, y up) for the
  /// Sun direction [sun]: 0 = unlit, 1 = fully lit.
  static double lit(Vec3 sun, double dirX, double dirY) {
    final sinPhi = math.sqrt(1.0 - cosPhi * cosPhi);
    final s = sinPhi * (dirX * sun.x + dirY * sun.y) + cosPhi * sun.z;
    final sMax = sinPhi * math.sqrt(sun.x * sun.x + sun.y * sun.y) + cosPhi * sun.z;
    final winMax = _smoothstep(windowLo, windowHi, sMax);
    final gain = _smoothstep(windowLo, cosPhi, sMax);
    final w = _smoothstep(windowLo, windowHi, s) / math.max(winMax, 1e-4);
    return w.clamp(0.0, 1.0).toDouble() * gain;
  }
}

/// Loads the shader on its own: if it fails the Moon draws without the light.
class LunarRadianceProgram {
  const LunarRadianceProgram._();

  static Future<ui.FragmentProgram?>? _cached;
  static Future<ui.FragmentProgram?> load() => _cached ??= _load();

  static Future<ui.FragmentProgram?> _load() async {
    if (!kLunarRadiance) return null;
    try {
      return await ui.FragmentProgram.fromAsset('shaders/lunar_radiance.frag');
    } catch (e) {
      debugPrint('LunarRadiance: drawing the Moon without it ($e)');
      return null;
    }
  }
}

/// Paints the radiance behind the Moon disc, in a square canvas centred on it.
class LunarRadiancePainter extends CustomPainter {
  final ui.FragmentShader shader;
  final Vec3 sun;
  final double discRadius;

  const LunarRadiancePainter({
    required this.shader,
    required this.sun,
    required this.discRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Uniform order must match shaders/lunar_radiance.frag.
    var i = 0;
    void put(double v) => shader.setFloat(i++, v);

    put(size.width);
    put(size.height);
    put(sun.x);
    put(sun.y);
    put(sun.z);
    put(discRadius);
    put(LunarRadiance.nearAmp);
    put(LunarRadiance.farAmp);
    put(LunarRadiance.nearScale);
    put(LunarRadiance.farScale);
    put(LunarRadiance.fadeStart);
    put(LunarRadiance.reach);
    put(LunarRadiance.intensity);
    put(LunarRadiance.darkNear);
    put(LunarRadiance.darkFar);
    put(LunarRadiance.darkSpan);
    put(LunarRadiance.darkRefIllumination);
    put(LunarRadiance.windowLo);
    put(LunarRadiance.windowHi);
    put(LunarRadiance.cosPhi);
    for (final v in LunarRadiance.tintNear) {
      put(v);
    }
    for (final v in LunarRadiance.tintFar) {
      put(v);
    }
    put(LunarRadiance.tintSpan);

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = shader
        ..blendMode = BlendMode.plus,
    );
  }

  @override
  bool shouldRepaint(LunarRadiancePainter old) =>
      old.shader != shader ||
      old.sun.x != sun.x ||
      old.sun.y != sun.y ||
      old.sun.z != sun.z ||
      old.discRadius != discRadius;
}
