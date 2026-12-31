import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/astronomy/moon_lighting.dart';
import 'radiance_tuning.dart';

/// Master switch for the light around the shader moon. When false the Moon is
/// drawn without it (and the shader is never loaded).
const bool kLunarRadiance = true;

/// Lunar Radiance: the light around the Moon, in three readable layers.
///
/// 1. **Rim**: a soft, near-white edge hugging the limb. It spreads a little
///    outwards and also bleeds inwards, lighting the edge of the Moon itself.
/// 2. **Corona**: a pale blue-white glow, clearly dimmer than the rim so the
///    two do not blend, with a long, gentle shoulder out to about 0.65 radii.
/// 3. **Haze**: a faint, deeper-blue glow behind the corona. It is the widest
///    layer and thins out so gradually into the night sky, reaching exactly
///    zero at [reach], that no edge shows.
///
/// The layers hand over to each other as they fade with distance: the rim
/// leads next to the limb (to about 0.03 radii), the corona from there to about
/// 0.25, the haze beyond. Each is dimmer at the limb than the one before, so
/// there are no hard edges; colour (white to blue) tells them apart. The colours and
/// falloff were fitted to the reference look (a pale, grey-blue light, not a
/// saturated blue).
///
/// **Where it glows.** Each layer lights an arc of the limb centred on the
/// Sun's side. The arc widens as more of the Moon is lit: a crescent glows on
/// a short arc, a quarter on a half circle, a 97% gibbous on nearly the whole
/// ring and a full moon on all of it, always with a soft edge. The rim keeps a
/// small share on the unlit limb (see [darkNear]).
///
/// **Dark-limb accent.** On the unlit arc, outside the limb only, a faint blue
/// sky colour ([darkAccentAmp], [tintDarkAccent]) hands over from the haze. It
/// never touches the disc, so the relief, shadows and earthshine are unchanged.
///
/// `shaders/lunar_radiance.frag` does the drawing. [rim], [corona], [haze] and
/// the `*Lit` functions repeat its maths in plain Dart so it can be unit-tested.
/// To see any phase without a phone: `tool/lunar_radiance_reference.py`.
class LunarRadiance {
  const LunarRadiance._();

  // Distances below are in Moon radii, measured outwards from the limb.

  // --- Layer 1: rim ---

  /// Brightness of the rim at the limb (0..1).
  static const double rimAmp = 0.381;

  /// How far the rim spreads outwards. Larger is softer.
  static const double rimScale = 0.065;

  /// How bright the rim is just inside the limb, where it bleeds onto the Moon
  /// (0..1). Drawn over the disc, so it lights the Moon's edge.
  static const double rimBleedAmp = 0.42;

  /// How far (in Moon radii) the rim bleeds inwards before it has faded to 1/e.
  static const double rimBleedDepth = 0.10;

  // --- Layer 2: corona ---

  /// Brightness of the corona next to the limb (0..1).
  static const double coronaAmp = 0.167;

  /// The corona is at full strength up to here, then starts to fall away.
  static const double coronaEdgeStart = 0.244;

  /// The corona is gone by here. The gap between start and end is its edge.
  static const double coronaEdgeEnd = 0.515;

  /// Gentle fade inside the corona (larger = flatter).
  static const double coronaDecay = 0.352;

  // --- Layer 3: haze ---

  /// Brightness of the haze at the limb (0..1).
  static const double hazeAmp = 0.271;

  /// How quickly the haze fades with distance.
  static const double hazeScale = 0.859;

  /// Where the haze starts its final, smooth fade to nothing. Early, so the
  /// fade is long and gentle and there is no visible edge.
  static const double hazeFadeStart = 0.472;

  /// Where all light is exactly zero. Sets the size of the canvas.
  static const double reach = 1.044;

  /// Overall strength multiplier for all three layers.
  static const double intensity = 1.157;

  // --- Where it glows: the lit arc of each layer. ---
  // Angles are measured round the limb from the Sun's side (0 = towards the
  // Sun, pi = the far side). Each layer has a half-angle (how far round the
  // limb it glows) and a softness (how wide its fading edge is) at the
  // reference phase.

  static const double _deg = math.pi / 180.0;

  /// Rim: lights this far round the limb at the reference phase.
  static const double rimArc = 92.0 * _deg;
  static const double rimArcSoft = 28.0 * _deg;

  /// Corona: reaches a little further over the terminator than the haze.
  static const double coronaArc = 101.0 * _deg;
  static const double coronaArcSoft = 26.0 * _deg;

  /// Haze: stops soonest, with the crispest edge.
  static const double hazeArc = 90.0 * _deg;
  static const double hazeArcSoft = 17.0 * _deg;

  /// The lit fraction of the Moon at which the arcs above apply (a 71% waxing
  /// gibbous, the reference look). Fuller than this the arcs widen to the whole
  /// ring; thinner than this they narrow.
  static const double refPhase = 0.709;

  /// How quickly the arcs widen past [refPhase]. Higher keeps them narrower
  /// for longer and then closes them faster near full.
  static const double growPow = 1.5;

  /// How quickly the arcs narrow below [refPhase] (smaller = narrows slower).
  static const double shrinkPow = 0.8;

  /// The lit fraction at which the glow is at full strength. It fades to
  /// nothing at new moon, over this much of the lit fraction.
  static const double gainEnd = 0.12;

  // --- Glare: the glow dims the stars behind it. ---

  /// How strongly the glow dims the stars it covers: the stars lose this many
  /// times the glow's own brightness (0..1). 1.1 means a star at the limb,
  /// where the glow is ~0.55, loses about 60% of its light, a star 0.2 radii
  /// out about 15%, and stars in the faint outer haze almost nothing. 0 turns
  /// it off. Applies only outside the Moon, on the lit side.
  static const double starDim = 1.1;

  // --- Dark side: what is left on the unlit limb (the rim only). ---

  /// Share of the lit-side brightness kept on the dark limb, at the limb. Small:
  /// the dark side has no real glow outside, only a faint rim just inside its
  /// edge (see [rimBleedAmp]) so its round shape does not vanish into the sky.
  static const double darkNear = 0.13;

  /// The same share, further from the limb. Zero: nothing is left out in space.
  static const double darkFar = 0.0;

  /// Distance over which darkNear turns into darkFar.
  static const double darkSpan = 0.15;

  /// The fraction of the Moon lit at the reference phase (a 71% gibbous). The
  /// dark limb's light is scattered from the lit part, so it is this strong at
  /// this phase or fuller and fades to nothing at new moon.
  static const double darkRefIllumination = 0.71;

  // --- Dark-limb accent: a faint blue sky colour outside the unlit limb. ---
  // Outside the Moon only. It never touches the disc, so the relief, the
  // charcoal shadows and the earthshine are exactly as before. Provisional
  // strength: confirm it on a phone before treating it as final.

  /// Brightness of the accent at the limb on a fully dark arc (0..1, before the
  /// tint). Around 0.14 it barely shows; around 0.45 it starts to read as a
  /// blue ring.
  static const double darkAccentAmp = 0.28;

  /// How far the accent spreads outwards (Moon radii). Larger is softer.
  static const double darkAccentScale = 0.24;

  /// Colour of the accent: a deeper, more saturated blue than the haze, kept
  /// faint by [darkAccentAmp] instead of by a paler colour.
  static const List<double> tintDarkAccent = [0.30, 0.45, 0.85];

  // --- Colours of the three layers (RGB 0..1): pale, like moonlight on haze. ---
  static const List<double> tintRim = [1.0, 1.0, 1.0];
  static const List<double> tintCorona = [1.0, 1.0, 0.984];
  static const List<double> tintHaze = [0.62, 0.76, 1.0];

  /// Moon diameter as a share of the screen width in the Moon Viewer, so the
  /// light is not cut off at the sides (width / this = Moon diameter).
  static const double viewerWidthDivisor = 1.40;

  /// Side of the square canvas for a Moon disc of [discDiameter].
  static double canvasSide(double discDiameter) =>
      canvasSideFor(discDiameter, reach);

  /// Side of the square canvas for a Moon disc of [discDiameter] when the light
  /// reaches [reachRadii] Moon radii beyond the limb (see [RadianceTuning]).
  static double canvasSideFor(double discDiameter, double reachRadii) =>
      discDiameter * (1.0 + reachRadii);

  static double _smoothstep(double a, double b, double x) {
    final t = ((x - a) / (b - a)).clamp(0.0, 1.0).toDouble();
    return t * t * (3.0 - 2.0 * t);
  }

  /// How lit the Moon is: 0 at new moon, 1 at full.
  static double litFraction(Vec3 sun) =>
      ((1.0 + sun.z) / 2.0).clamp(0.0, 1.0).toDouble();

  /// How much of the sky behind the glow is blocked where the glow has the
  /// brightest channel [glow] (0..1): the stars there keep `1 - this`.
  /// Never less than [glow] itself, so the light it adds stays valid.
  static double starDimming(double glow) =>
      math.min(1.0, math.max(glow, glow * starDim));

  /// How much of the reference dark-side light a phase keeps (0..1).
  static double darkScale(Vec3 sun) =>
      (litFraction(sun) / darkRefIllumination).clamp(0.0, 1.0).toDouble();

  /// Rim brightness (0..1) at distance [d] beyond the limb.
  static double rim(double d) {
    if (d <= 0.0 || d >= reach) return 0.0;
    return rimAmp * math.exp(-d / rimScale);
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

  /// Brightness (0..1, before the tint) of the dark-limb accent at distance [d]
  /// beyond the limb, on a fully dark arc. Zero on and inside the limb, and
  /// zero at the [reach], so the Moon's own surface is never touched.
  static double darkAccent(double d) {
    if (d <= 0.0 || d >= reach) return 0.0;
    return darkAccentAmp *
        math.exp(-d / darkAccentScale) *
        (1.0 - _smoothstep(hazeFadeStart, reach, d));
  }

  /// How much of the accent the limb direction ([dirX], [dirY], unit, y up)
  /// gets for Sun direction [sun]: 1 on the unlit arc, 0 on the lit arc (where
  /// the haze takes over), and 0 at new moon, like the dark-side light.
  static double darkAccentWeight(Vec3 sun, double dirX, double dirY) =>
      (1.0 - hazeLit(sun, dirX, dirY)) * darkScale(sun) * intensity;

  /// 1 on the lit arc of the limb, 0 beyond it, for a layer whose arc at the
  /// reference phase is [arc] (half-angle) with edge softness [soft]. [delta]
  /// is the angle from the Sun's side round the limb, [k] the lit fraction.
  static double _arcLit(double delta, double arc, double soft, double k) {
    final grow = math
        .pow(((k - refPhase) / (1.0 - refPhase)).clamp(0.0, 1.0).toDouble(),
            growPow)
        .toDouble();
    final alpha = k >= refPhase
        ? arc + (math.pi - arc) * grow
        : arc * math.pow(k / refPhase, shrinkPow).toDouble();
    final centre = alpha + soft * grow;
    return 1.0 - _smoothstep(centre - soft, centre + soft, delta);
  }

  /// How much of a layer the limb direction ([dirX], [dirY], unit, y up) gets
  /// for Sun direction [sun]: 0 = none, 1 = all of it.
  static double _limbLit(
      Vec3 sun, double dirX, double dirY, double arc, double soft) {
    final k = litFraction(sun);
    final sxy = math.sqrt(sun.x * sun.x + sun.y * sun.y);
    final cosD = ((dirX * sun.x + dirY * sun.y) / math.max(sxy, 1e-4))
        .clamp(-1.0, 1.0)
        .toDouble();
    final gain = _smoothstep(0.0, gainEnd, k);
    return _arcLit(math.acos(cosD), arc, soft, k) * gain;
  }

  /// [_limbLit] for the rim.
  static double rimLit(Vec3 sun, double dirX, double dirY) =>
      _limbLit(sun, dirX, dirY, rimArc, rimArcSoft);

  /// [_limbLit] for the corona.
  static double coronaLit(Vec3 sun, double dirX, double dirY) =>
      _limbLit(sun, dirX, dirY, coronaArc, coronaArcSoft);

  /// [_limbLit] for the haze.
  static double hazeLit(Vec3 sun, double dirX, double dirY) =>
      _limbLit(sun, dirX, dirY, hazeArc, hazeArcSoft);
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

  /// The live values to draw with (the tuner changes these); by default the
  /// shipped constants.
  final RadianceTuning tuning;

  const LunarRadiancePainter({
    required this.shader,
    required this.sun,
    required this.discRadius,
    this.tuning = RadianceTuning.defaults,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Uniform order must match shaders/lunar_radiance.frag.
    var i = 0;
    void put(double v) => shader.setFloat(i++, v);
    final t = tuning.sanitised;

    put(size.width);
    put(size.height);
    put(sun.x);
    put(sun.y);
    put(sun.z);
    put(discRadius);
    put(t.rimAmp);
    put(t.rimScale);
    put(t.coronaAmp);
    put(t.coronaEdgeStart);
    put(t.coronaEdgeEnd);
    put(t.coronaDecay);
    put(t.hazeAmp);
    put(t.hazeScale);
    put(t.hazeFadeStart);
    put(t.reach);
    put(t.intensity);
    put(LunarRadiance.darkNear);
    put(LunarRadiance.darkFar);
    put(LunarRadiance.darkSpan);
    put(LunarRadiance.darkRefIllumination);
    for (final tint in [t.tintRim, t.tintCorona, t.tintHaze]) {
      for (final v in tint) {
        put(v);
      }
    }
    put(LunarRadiance.rimBleedAmp);
    put(LunarRadiance.rimBleedDepth);
    put(LunarRadiance.rimArc);
    put(LunarRadiance.rimArcSoft);
    put(LunarRadiance.coronaArc);
    put(LunarRadiance.coronaArcSoft);
    put(LunarRadiance.hazeArc);
    put(LunarRadiance.hazeArcSoft);
    put(LunarRadiance.refPhase);
    put(LunarRadiance.growPow);
    put(LunarRadiance.shrinkPow);
    put(LunarRadiance.gainEnd);
    put(LunarRadiance.starDim);
    put(t.darkAccentAmp);
    put(LunarRadiance.darkAccentScale);
    for (final v in LunarRadiance.tintDarkAccent) {
      put(v);
    }

    canvas.drawRect(
      Offset.zero & size,
      // Normal blending: the glow adds its light and dims the stars behind it.
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(LunarRadiancePainter old) =>
      old.shader != shader ||
      old.sun.x != sun.x ||
      old.sun.y != sun.y ||
      old.sun.z != sun.z ||
      old.discRadius != discRadius ||
      old.tuning != tuning;
}
