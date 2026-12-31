import 'package:flutter/foundation.dart';

import 'lunar_radiance.dart';

/// Live, adjustable values for the glow around the Moon (rim, corona, haze and
/// the dark-limb accent). They start at the constants in [LunarRadiance] and can
/// be changed while the app runs from the Moon viewer's tuner (long-press the
/// "3D Moon" title), so the look can be tuned on a phone without a rebuild.
///
/// This only feeds the painter. The constants in [LunarRadiance], and the tests
/// that pin them, are not touched; once the look is right, copy the values from
/// the tuner into those constants.
@immutable
class RadianceTuning {
  final double rimAmp, rimScale;
  final double coronaAmp, coronaEdgeStart, coronaEdgeEnd, coronaDecay;
  final double hazeAmp, hazeScale, hazeFadeStart;
  final double reach, intensity, darkAccentAmp;
  final List<double> tintRim, tintCorona, tintHaze;

  const RadianceTuning({
    required this.rimAmp,
    required this.rimScale,
    required this.coronaAmp,
    required this.coronaEdgeStart,
    required this.coronaEdgeEnd,
    required this.coronaDecay,
    required this.hazeAmp,
    required this.hazeScale,
    required this.hazeFadeStart,
    required this.reach,
    required this.intensity,
    required this.darkAccentAmp,
    required this.tintRim,
    required this.tintCorona,
    required this.tintHaze,
  });

  /// The values the app ships with: exactly the [LunarRadiance] constants.
  static const RadianceTuning defaults = RadianceTuning(
    rimAmp: LunarRadiance.rimAmp,
    rimScale: LunarRadiance.rimScale,
    coronaAmp: LunarRadiance.coronaAmp,
    coronaEdgeStart: LunarRadiance.coronaEdgeStart,
    coronaEdgeEnd: LunarRadiance.coronaEdgeEnd,
    coronaDecay: LunarRadiance.coronaDecay,
    hazeAmp: LunarRadiance.hazeAmp,
    hazeScale: LunarRadiance.hazeScale,
    hazeFadeStart: LunarRadiance.hazeFadeStart,
    reach: LunarRadiance.reach,
    intensity: LunarRadiance.intensity,
    darkAccentAmp: LunarRadiance.darkAccentAmp,
    tintRim: LunarRadiance.tintRim,
    tintCorona: LunarRadiance.tintCorona,
    tintHaze: LunarRadiance.tintHaze,
  );

  RadianceTuning copyWith({
    double? rimAmp,
    double? rimScale,
    double? coronaAmp,
    double? coronaEdgeStart,
    double? coronaEdgeEnd,
    double? coronaDecay,
    double? hazeAmp,
    double? hazeScale,
    double? hazeFadeStart,
    double? reach,
    double? intensity,
    double? darkAccentAmp,
    List<double>? tintRim,
    List<double>? tintCorona,
    List<double>? tintHaze,
  }) =>
      RadianceTuning(
        rimAmp: rimAmp ?? this.rimAmp,
        rimScale: rimScale ?? this.rimScale,
        coronaAmp: coronaAmp ?? this.coronaAmp,
        coronaEdgeStart: coronaEdgeStart ?? this.coronaEdgeStart,
        coronaEdgeEnd: coronaEdgeEnd ?? this.coronaEdgeEnd,
        coronaDecay: coronaDecay ?? this.coronaDecay,
        hazeAmp: hazeAmp ?? this.hazeAmp,
        hazeScale: hazeScale ?? this.hazeScale,
        hazeFadeStart: hazeFadeStart ?? this.hazeFadeStart,
        reach: reach ?? this.reach,
        intensity: intensity ?? this.intensity,
        darkAccentAmp: darkAccentAmp ?? this.darkAccentAmp,
        tintRim: tintRim ?? this.tintRim,
        tintCorona: tintCorona ?? this.tintCorona,
        tintHaze: tintHaze ?? this.tintHaze,
      );

  /// The same values, nudged so the shader's assumptions always hold whatever
  /// the sliders say: each fade ends after it starts, and the haze's final
  /// fade starts before the reach (so the light is exactly zero at the reach).
  RadianceTuning get sanitised {
    final r = reach < 0.2 ? 0.2 : reach;
    final edgeEnd =
        coronaEdgeEnd < coronaEdgeStart + 0.02 ? coronaEdgeStart + 0.02 : coronaEdgeEnd;
    final fade = hazeFadeStart > r - 0.05 ? r - 0.05 : hazeFadeStart;
    return copyWith(
      reach: r,
      coronaEdgeEnd: edgeEnd,
      hazeFadeStart: fade < 0.0 ? 0.0 : fade,
      rimScale: rimScale < 0.005 ? 0.005 : rimScale,
      coronaDecay: coronaDecay < 0.05 ? 0.05 : coronaDecay,
      hazeScale: hazeScale < 0.05 ? 0.05 : hazeScale,
    );
  }

  /// Side of the square glow canvas for a Moon disc of [discDiameter].
  double canvasSide(double discDiameter) =>
      LunarRadiance.canvasSideFor(discDiameter, sanitised.reach);

  /// The values as Dart constants, ready to paste into [LunarRadiance].
  String toDartConstants() {
    final t = sanitised;
    String d(double v) => v.toStringAsFixed(3);
    String c(List<double> v) => '[${v.map(d).join(', ')}]';
    return [
      'rimAmp = ${d(t.rimAmp)}',
      'rimScale = ${d(t.rimScale)}',
      'coronaAmp = ${d(t.coronaAmp)}',
      'coronaEdgeStart = ${d(t.coronaEdgeStart)}',
      'coronaEdgeEnd = ${d(t.coronaEdgeEnd)}',
      'coronaDecay = ${d(t.coronaDecay)}',
      'hazeAmp = ${d(t.hazeAmp)}',
      'hazeScale = ${d(t.hazeScale)}',
      'hazeFadeStart = ${d(t.hazeFadeStart)}',
      'reach = ${d(t.reach)}',
      'intensity = ${d(t.intensity)}',
      'darkAccentAmp = ${d(t.darkAccentAmp)}',
      'tintRim = ${c(t.tintRim)}',
      'tintCorona = ${c(t.tintCorona)}',
      'tintHaze = ${c(t.tintHaze)}',
    ].join('\n');
  }
}

/// The values the glow is drawn with right now. Every Moon in the app listens to
/// this, so a change in the viewer's tuner shows on the home screen too. It is
/// in memory only: it resets when the app restarts.
final ValueNotifier<RadianceTuning> radianceTuning =
    ValueNotifier<RadianceTuning>(RadianceTuning.defaults);
