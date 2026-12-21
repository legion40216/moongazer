import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/astronomy/moon_lighting.dart';

/// Master switch for the light around the shader moon. When false the Moon is
/// drawn without it (and the shader is never loaded).
const bool kLunarRadiance = true;

/// Lunar Radiance: the light around the Moon, in three readable layers.
///
/// 1. **Rim**: a thin, bright, near-white edge hugging the limb. It also
///    bleeds a little inwards, lighting the edge of the Moon itself.
/// 2. **Corona**: a bright white-blue band just outside it, with a soft outer
///    edge. Sunlit half of the limb only.
/// 3. **Haze**: a fainter, deeper-blue band behind the corona, with its own
///    outer edge at [reach]. Sunlit half of the limb only.
///
/// Each layer has its own width and colour so they stay distinct instead of
/// blurring into one cloud. Only the rim reaches onto the unlit limb, with a
/// fainter share (see [darkNear]); corona and haze end at the terminator.
///
/// `shaders/lunar_radiance.frag` does the drawing. [rim], [corona], [haze] and
/// [lit] repeat its maths in plain Dart so it can be unit-tested. To see any
/// phase without a phone: `tool/lunar_radiance_reference.py`.
class LunarRadiance {
  const LunarRadiance._();

  // Distances below are in Moon radii, measured outwards from the limb.

  // --- Layer 1: rim ---

  /// Brightness of the rim at the limb (0..1).
  static const double rimAmp = 0.90;

  /// How thin the rim is. Smaller is crisper.
  static const double rimScale = 0.018;

  /// How bright the rim is just inside the limb, where it bleeds onto the Moon
  /// (0..1). Drawn over the disc, so it lights the Moon's edge.
  static const double rimBleedAmp = 0.60;

  /// How far (in Moon radii) the rim bleeds inwards before it has faded to 1/e.
  static const double rimBleedDepth = 0.060;

  // --- Layer 2: corona ---

  /// Brightness of the corona next to the limb (0..1).
  static const double coronaAmp = 0.50;

  /// The corona is at full strength up to here, then starts to fall away.
  static const double coronaEdgeStart = 0.07;

  /// The corona is gone by here. The gap between start and end is its edge.
  static const double coronaEdgeEnd = 0.26;

  /// Gentle fade inside the corona (larger = flatter).
  static const double coronaDecay = 0.30;

  // --- Layer 3: haze ---

  /// Brightness of the haze at the limb (0..1).
  static const double hazeAmp = 0.24;

  /// How quickly the haze fades with distance.
  static const double hazeScale = 0.90;

  /// Where the haze starts to be forced down to nothing.
  static const double hazeFadeStart = 0.34;

  /// Where all light is exactly zero. Sets the size of the canvas.
  static const double reach = 0.52;

  /// Overall strength multiplier for all three layers.
  static const double intensity = 1.0;

  // --- Sunlit half: corona and haze stop at the terminator. ---

  /// Where the corona and haze start to appear, as cos(angle from the Sun's
  /// direction around the limb). 0 is exactly the terminator.
  static const double limbEdgeLo = 0.0;

  /// Where they reach full strength (0.5 = 60 degrees from the Sun).
  static const double limbEdgeHi = 0.5;

  // --- Dark side: what is left on the unlit limb (the rim only). ---

  /// Share of the lit-side brightness kept on the dark limb, at the limb.
  static const double darkNear = 0.30;

  /// The same share, far from the limb.
  static const double darkFar = 0.19;

  /// Distance over which darkNear turns into darkFar.
  static const double darkSpan = 0.35;

  /// The fraction of the Moon lit at the reference phase (a 71% gibbous). The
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

  // --- Colours of the three layers (RGB 0..1). ---
  static const List<double> tintRim = [1.0, 1.0, 1.0];
  static const List<double> tintCorona = [0.90, 0.95, 1.0];
  static const List<double> tintHaze = [0.50, 0.70, 1.0];

  /// Moon diameter as a share of the screen width in the Moon Viewer, so the
  /// light is not cut off at the sides (width / this = Moon diameter).
  static const double viewerWidthDivisor = 1.36;

  /// Side of the square canvas for a Moon disc of [discDiameter].
  static double canvasSide(double discDiameter) => discDiameter * (1.0 + reach);

  static double _smoothstep(double a, double b, double x) {
    final t = ((x - a) / (b - a)).clamp(0.0, 1.0).toDouble();
    return t * t * (3.0 - 2.0 * t);
  }

  /// How much of the reference dark-side light a phase keeps (0..1).
  static double darkScale(Vec3 sun) =>
      (((1.0 + sun.z) / 2.0) / darkRefIllumination).clamp(0.0, 1.0).toDouble();

  /// Rim brightness (0..1) at distance [d] beyond the limb.
  static double rim(double d) {
    if (d <= 0.0 || d >= reach) return 0.0;
    return rimAmp * math.exp(-d / rimScale);
  }

  /// How much of the corona and haze this limb direction ([dirX], [dirY], unit,
  /// y up) gets: 1 on the sunlit half, 0 from the terminator onwards. Near full
  /// moon the whole limb is lit; at new moon none of it is.
  static double limbLit(Vec3 sun, double dirX, double dirY) {
    final sxy = math.sqrt(sun.x * sun.x + sun.y * sun.y);
    final cosD = (dirX * sun.x + dirY * sun.y) / math.max(sxy, 1e-4);
    final edge = _smoothstep(limbEdgeLo, limbEdgeHi, cosD);
    final spread = _smoothstep(0.0, 0.5, sxy);
    final sinPhi = math.sqrt(1.0 - cosPhi * cosPhi);
    final sMax = sinPhi * sxy + cosPhi * sun.z;
    final gain = _smoothstep(windowLo, cosPhi, sMax);
    return ((1.0 - spread) + spread * edge) * gain;
  }

  /// Rim brightness (0..1) just inside the limb, at [d] (negative, in Moon
  /// radii) from it. Zero outside the Moon and deep inside it.
  static double rimBleed(double d) {
    if (d > 0.0 || d <= -6.0 * rimBleedDepth) return 0.0;
    return rimBleedAmp * math.exp(d / rimBleedDepth);
  }

  /// Corona brightness (0..1) at distance [d] beyond the limb.
  static double corona(double d) {
    if (d <= 0.0 || d >= reach) return 0.0;
    return coronaAmp *
        (1.0 - _smoothstep(coronaEdgeStart, coronaEdgeEnd, d)) *
        math.exp(-d / coronaDecay);
  }

  /// Haze brightness (0..1) at distance [d] beyond the limb.
  static double haze(double d) {
    if (d <= 0.0 || d >= reach) return 0.0;
    return hazeAmp *
        math.exp(-d / hazeScale) *
        (1.0 - _smoothstep(hazeFadeStart, reach, d));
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
    put(LunarRadiance.rimAmp);
    put(LunarRadiance.rimScale);
    put(LunarRadiance.coronaAmp);
    put(LunarRadiance.coronaEdgeStart);
    put(LunarRadiance.coronaEdgeEnd);
    put(LunarRadiance.coronaDecay);
    put(LunarRadiance.hazeAmp);
    put(LunarRadiance.hazeScale);
    put(LunarRadiance.hazeFadeStart);
    put(LunarRadiance.reach);
    put(LunarRadiance.intensity);
    put(LunarRadiance.darkNear);
    put(LunarRadiance.darkFar);
    put(LunarRadiance.darkSpan);
    put(LunarRadiance.darkRefIllumination);
    put(LunarRadiance.windowLo);
    put(LunarRadiance.windowHi);
    put(LunarRadiance.cosPhi);
    for (final tint in [
      LunarRadiance.tintRim,
      LunarRadiance.tintCorona,
      LunarRadiance.tintHaze,
    ]) {
      for (final v in tint) {
        put(v);
      }
    }
    put(LunarRadiance.rimBleedAmp);
    put(LunarRadiance.rimBleedDepth);
    put(LunarRadiance.limbEdgeLo);
    put(LunarRadiance.limbEdgeHi);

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
