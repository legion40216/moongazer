import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/moon_lighting.dart';
import 'package:moongazer/ui/widgets/lunar_radiance.dart';

Vec3 sunFor(double elongationDeg) => MoonLighting.sunDirection(
      elongationDeg: elongationDeg,
      isNorthern: true,
    );

// Elongations for a waxing moon that is this much lit.
final sunNew = sunFor(0);
final sunThin = sunFor(25.84); //  5% lit
final sunCrescent = sunFor(60); // 25% lit
final sunQuarter = sunFor(90); //  50% lit
final sunGibbous = sunFor(114.71); // 70.9% lit, the reference phase
final sun90 = sunFor(143.13); // 90% lit
final sun976 = sunFor(162.18); // 97.6% lit
final sunFull = sunFor(180);

void main() {
  double total(double d) =>
      LunarRadiance.rim(d) + LunarRadiance.corona(d) + LunarRadiance.haze(d);

  group('LunarRadiance layers', () {
    test('rim is a soft edge, gone within about a third of a radius', () {
      expect(LunarRadiance.rim(0.01), closeTo(0.3267, 0.003));
      expect(LunarRadiance.rim(0.02), closeTo(0.2801, 0.003));
      expect(LunarRadiance.rim(0.1), closeTo(0.0818, 0.003));
      expect(LunarRadiance.rim(0.3), lessThan(0.005));
    });

    test('the light stays modest so the Moon is the focus', () {
      // Next to the limb the three layers add up to about 193 of 255 (before
      // the overall strength, LunarRadiance.intensity).
      expect(total(0.01) * 255, closeTo(193.0, 3.0));
      expect(total(0.1) * 255, closeTo(114.4, 3.0));
      expect(LunarRadiance.rimAmp, lessThanOrEqualTo(0.40));
    });

    test('the layers differ in brightness and width, so they do not blend', () {
      // The rim is the brightest and the thinnest; the corona is clearly dimmer
      // than the rim at the limb; the haze is the widest layer.
      expect(LunarRadiance.coronaAmp,
          lessThanOrEqualTo(0.65 * LunarRadiance.rimAmp));
      expect(LunarRadiance.corona(0.01) / LunarRadiance.rim(0.01),
          lessThan(0.8));
      expect(LunarRadiance.rim(0.01), greaterThan(LunarRadiance.haze(0.01)));
      expect(LunarRadiance.hazeScale, greaterThan(LunarRadiance.rimScale));
      expect(LunarRadiance.hazeScale, greaterThan(LunarRadiance.coronaDecay));
      // The corona is a band: it gives way to the haze well before the reach.
      expect(LunarRadiance.corona(0.4), lessThan(LunarRadiance.haze(0.4)));
    });

    test('rim bleeds inwards onto the Moon, only just inside the limb', () {
      expect(LunarRadiance.rimBleed(0.0), closeTo(0.42, 1e-9));
      expect(LunarRadiance.rimBleed(-0.1), closeTo(0.1545, 0.002));
      expect(LunarRadiance.rimBleed(0.01), 0.0);
      expect(LunarRadiance.rimBleed(-0.7), 0.0);
    });

    test('corona has a long, gentle shoulder and is gone by its end', () {
      expect(LunarRadiance.corona(0.02), closeTo(0.1578, 0.003));
      expect(LunarRadiance.corona(0.05), closeTo(0.1449, 0.003));
      expect(LunarRadiance.corona(0.10), closeTo(0.1257, 0.003));
      expect(LunarRadiance.corona(0.20), closeTo(0.0946, 0.003));
      expect(LunarRadiance.corona(0.30), closeTo(0.0634, 0.003));
      expect(LunarRadiance.corona(0.40), closeTo(0.0208, 0.003));
      expect(LunarRadiance.corona(LunarRadiance.coronaEdgeEnd), 0.0);
    });

    test('haze is the widest layer, still visible well out, and thins out slowly', () {
      expect(LunarRadiance.haze(0.05), closeTo(0.2557, 0.003));
      expect(LunarRadiance.haze(0.10), closeTo(0.2412, 0.003));
      expect(LunarRadiance.haze(0.20), closeTo(0.2147, 0.003));
      expect(LunarRadiance.haze(0.30), closeTo(0.1911, 0.003));
      expect(LunarRadiance.haze(0.40), closeTo(0.1701, 0.003));
      expect(LunarRadiance.haze(0.50), closeTo(0.1504, 0.003));
      expect(LunarRadiance.haze(0.60), closeTo(0.1176, 0.003));
      expect(LunarRadiance.haze(0.70), closeTo(0.078, 0.003));
    });

    test('layers hand over: the rim leads at the limb, then the haze', () {
      String leader(double d) {
        final r = LunarRadiance.rim(d);
        final c = LunarRadiance.corona(d);
        final h = LunarRadiance.haze(d);
        if (r >= c && r >= h) return 'rim';
        return c >= h ? 'corona' : 'haze';
      }

      expect(leader(0.01), 'rim');
      expect(leader(0.015), 'rim');
      expect(leader(0.05), 'haze');
      expect(leader(0.10), 'haze');
      expect(leader(0.30), 'haze');
      expect(leader(0.50), 'haze');
      // The corona is a band under the haze: it adds to the light but never
      // leads, so it is the shoulder you see, not a separate peak.
      for (var i = 1; i < 104; i++) {
        expect(leader(i / 100), isNot('corona'), reason: 'at ${i / 100}');
      }
    });

    test('nothing on the disc itself or beyond the reach', () {
      for (final v in [
        0.0,
        -0.1,
        LunarRadiance.reach,
        LunarRadiance.reach + 0.2,
      ]) {
        expect(total(v), 0.0, reason: 'distance $v');
      }
    });

    test('only ever gets dimmer with distance', () {
      var previous = double.infinity;
      for (var i = 1; i < 104; i++) {
        final v = total(i / 100);
        expect(v, lessThanOrEqualTo(previous));
        previous = v;
      }
    });

    test('fades into the night sky with no visible edge', () {
      // Beyond a quarter radius the glow never loses more than about two
      // 8-bit levels (2/255) per hundredth of a radius (a few pixels), so the
      // eye finds no boundary. (The old haze lost nearly 3 per step there.)
      for (var i = 25; i < 104; i++) {
        final step = total(i / 100) - total((i + 1) / 100);
        expect(step, lessThan(0.008), reason: 'around ${i / 100}');
      }
      // It ends in a smooth taper, not a cut: near the reach it is almost flat.
      expect(total(LunarRadiance.reach - 0.02) * 255, lessThan(1.0));
    });

    test('white rim and corona, pale blue haze, nothing near a saturated blue',
        () {
      // Rim and corona are white (or very nearly).
      for (final tint in [LunarRadiance.tintRim, LunarRadiance.tintCorona]) {
        for (final v in tint) {
          expect(v, greaterThanOrEqualTo(0.95));
        }
      }
      // The haze is the only coloured layer: pale blue, red and green well up.
      final h = LunarRadiance.tintHaze;
      expect(h[2], 1.0);
      expect(h[0], greaterThanOrEqualTo(0.6));
      expect(h[1], greaterThanOrEqualTo(0.75));
      expect(h[0], lessThan(LunarRadiance.tintCorona[0]));
    });
  });

  group('glare dims the stars behind the glow', () {
    test('no glow, no dimming', () {
      expect(LunarRadiance.starDimming(0.0), 0.0);
    });

    test('a star at the limb loses about 60% of its light', () {
      expect(LunarRadiance.starDimming(0.55), closeTo(0.605, 0.01));
    });

    test('stars in the faint outer glow lose almost nothing', () {
      expect(LunarRadiance.starDimming(0.03), lessThan(0.04));
    });

    test('the dimming is never less than the glow it adds, and never above 1',
        () {
      for (var i = 0; i <= 100; i++) {
        final g = i / 100;
        final dim = LunarRadiance.starDimming(g);
        expect(dim, greaterThanOrEqualTo(g));
        expect(dim, lessThanOrEqualTo(1.0));
      }
    });

    test('glare is strongest at the limb and gone by the reach', () {
      expect(LunarRadiance.starDimming(total(0.01)),
          greaterThan(LunarRadiance.starDimming(total(0.2))));
      expect(LunarRadiance.starDimming(total(LunarRadiance.reach)), 0.0);
    });
  });

  group('the lit arc follows the phase', () {
    // Directions round the limb, y up: toward the Sun (right for a waxing
    // moon), the top (90 degrees round), 120 degrees round, and away.
    const toward = [1.0, 0.0];
    const top = [0.0, 1.0];
    const past = [-0.5, 0.866];
    const away = [-1.0, 0.0];

    double rim(Vec3 s, List<double> d) => LunarRadiance.rimLit(s, d[0], d[1]);
    double cor(Vec3 s, List<double> d) =>
        LunarRadiance.coronaLit(s, d[0], d[1]);
    double haz(Vec3 s, List<double> d) => LunarRadiance.hazeLit(s, d[0], d[1]);

    test('new moon: nothing is lit', () {
      for (final d in [toward, top, past, away]) {
        expect(rim(sunNew, d), 0.0);
        expect(cor(sunNew, d), 0.0);
        expect(haz(sunNew, d), 0.0);
      }
    });

    test('crescent (25% lit): a short arc on the lit side only', () {
      expect(rim(sunCrescent, toward), closeTo(1.0, 0.01));
      expect(cor(sunCrescent, toward), closeTo(1.0, 0.01));
      expect(haz(sunCrescent, toward), closeTo(1.0, 0.01));
      expect(cor(sunCrescent, top), lessThan(0.01));
      expect(cor(sunCrescent, away), 0.0);
    });

    test('a thin crescent (5% lit) glows, but gently', () {
      expect(cor(sunThin, toward), closeTo(0.31, 0.02));
      expect(cor(sunThin, toward), lessThan(cor(sunCrescent, toward)));
      expect(cor(sunThin, top), 0.0);
    });

    test('quarter: about half the limb, to the terminator', () {
      expect(cor(sunQuarter, toward), closeTo(1.0, 0.01));
      expect(cor(sunQuarter, top), closeTo(0.143, 0.03));
      expect(haz(sunQuarter, top), lessThan(0.02));
      expect(cor(sunQuarter, away), 0.0);
    });

    test('waxing gibbous (71% lit): as the reference, the terminator at the top',
        () {
      expect(cor(sunGibbous, toward), closeTo(1.0, 0.01));
      expect(rim(sunGibbous, top), closeTo(0.553, 0.03));
      expect(cor(sunGibbous, top), closeTo(0.798, 0.03));
      expect(haz(sunGibbous, top), closeTo(0.5, 0.03));
      expect(cor(sunGibbous, past), closeTo(0.049, 0.02));
      expect(haz(sunGibbous, past), 0.0);
      expect(cor(sunGibbous, away), 0.0);
    });

    test('90% lit: the glow has moved on round, only the far side is dark', () {
      for (final d in [toward, top, past]) {
        expect(cor(sun90, d), closeTo(1.0, 0.01));
        expect(haz(sun90, d), closeTo(1.0, 0.01));
      }
      expect(cor(sun90, away), lessThan(0.02));
    });

    test('97.6% lit: almost the whole ring glows, not just the middle', () {
      for (final d in [toward, top, past]) {
        expect(rim(sun976, d), closeTo(1.0, 0.01));
        expect(cor(sun976, d), closeTo(1.0, 0.01));
        expect(haz(sun976, d), closeTo(1.0, 0.01));
      }
      // The sliver at the very far side is only a little dimmer.
      expect(rim(sun976, away), closeTo(0.84, 0.05));
      expect(cor(sun976, away), closeTo(0.85, 0.05));
      expect(haz(sun976, away), closeTo(0.675, 0.05));
    });

    test('full moon: the whole limb is fully lit', () {
      for (final d in [toward, top, past, away]) {
        expect(rim(sunFull, d), closeTo(1.0, 1e-6));
        expect(cor(sunFull, d), closeTo(1.0, 1e-6));
        expect(haz(sunFull, d), closeTo(1.0, 1e-6));
      }
    });

    test('each step towards full lights at least as much of the far side', () {
      var previous = -1.0;
      for (final s in [sunNew, sunThin, sunCrescent, sunQuarter, sunGibbous]) {
        final v = cor(s, top);
        expect(v, greaterThanOrEqualTo(previous));
        previous = v;
      }
      var farSide = -1.0;
      for (final s in [sunGibbous, sun90, sun976, sunFull]) {
        final v = cor(s, away);
        expect(v, greaterThanOrEqualTo(farSide));
        farSide = v;
      }
    });

    test('the corona goes further over the terminator than the haze', () {
      expect(cor(sunGibbous, top), greaterThan(haz(sunGibbous, top)));
      expect(LunarRadiance.coronaArc, greaterThan(LunarRadiance.hazeArc));
    });

    test('waning moon mirrors it (lit on the left)', () {
      final waning = sunFor(245.29); // 360 - 114.71
      expect(cor(waning, away), closeTo(1.0, 0.01));
      expect(cor(waning, toward), 0.0);
      final waning976 = sunFor(197.82); // 360 - 162.18
      expect(rim(waning976, toward), closeTo(0.84, 0.05));
    });
  });

  group('LunarRadiance.darkScale', () {
    test('full strength at the reference phase and fuller', () {
      expect(LunarRadiance.darkScale(sunGibbous), closeTo(1.0, 0.01));
      expect(LunarRadiance.darkScale(sunFull), 1.0);
    });

    test('fades with the lit fraction and is nothing at new moon', () {
      expect(LunarRadiance.darkScale(sunNew), 0.0);
      expect(LunarRadiance.darkScale(sunCrescent), closeTo(0.25 / 0.71, 0.02));
      expect(LunarRadiance.darkScale(sunQuarter), closeTo(0.5 / 0.71, 0.02));
    });
  });

  group('the dark side has no glow out in space', () {
    test('only a faint rim just inside its edge, nothing beyond a short way',
        () {
      // Rim brightness on the dark limb = rim * dark share, with the share
      // at most 0.2 at the limb and zero from darkSpan outwards.
      expect(LunarRadiance.darkNear, lessThanOrEqualTo(0.2));
      expect(LunarRadiance.darkFar, 0.0);
      expect(LunarRadiance.rimBleedAmp * LunarRadiance.darkNear,
          closeTo(0.06, 0.01));
      expect(LunarRadiance.rim(0.01) * LunarRadiance.darkNear * 255,
          lessThan(12.0));
    });
  });

  group('dark-limb accent: a faint blue sky colour outside the unlit limb', () {
    // Waxing northern moon: the Sun is on the right (+x), so the dark limb is
    // on the left (-x).
    const lit = [1.0, 0.0];
    const dark = [-1.0, 0.0];

    double weight(Vec3 sun, List<double> dir) =>
        LunarRadiance.darkAccentWeight(sun, dir[0], dir[1]);

    test('never on the Moon itself: zero on and inside the limb', () {
      for (final d in [0.0, -0.01, -0.1, -0.5, -1.0]) {
        expect(LunarRadiance.darkAccent(d), 0.0, reason: 'distance $d');
      }
    });

    test('zero at the reach, with a smooth taper into it (no visible edge)',
        () {
      expect(LunarRadiance.darkAccent(LunarRadiance.reach), 0.0);
      expect(LunarRadiance.darkAccent(LunarRadiance.reach + 0.2), 0.0);
      expect(LunarRadiance.darkAccent(LunarRadiance.reach - 0.02) * 255,
          lessThan(0.5));
      for (var i = 1; i < 104; i++) {
        expect(LunarRadiance.darkAccent((i + 1) / 100),
            lessThanOrEqualTo(LunarRadiance.darkAccent(i / 100)),
            reason: 'around ${i / 100}');
      }
    });

    test('provisional strength: 0.28 at the limb, fading with distance', () {
      expect(LunarRadiance.darkAccentAmp, 0.28);
      expect(LunarRadiance.darkAccent(0.001), closeTo(0.279, 0.002));
      expect(LunarRadiance.darkAccent(0.1), closeTo(0.1847, 0.003));
      expect(LunarRadiance.darkAccent(0.3), closeTo(0.0803, 0.003));
    });

    test('an accent, not a ring: well below the lit-side light', () {
      // The tinted brightest channel, next to the limb, stays under half of the
      // lit-side light there.
      final peak = LunarRadiance.darkAccent(0.01) *
          LunarRadiance.tintDarkAccent.reduce(math.max);
      expect(peak, lessThan(0.5 * total(0.01)));
      expect(LunarRadiance.darkAccentAmp, lessThanOrEqualTo(0.35));
    });

    test('blue, and bluer than the haze', () {
      final t = LunarRadiance.tintDarkAccent;
      expect(t[2], greaterThan(t[1]));
      expect(t[1], greaterThan(t[0]));
      expect(t[0] / t[2], lessThan(LunarRadiance.tintHaze[0]));
    });

    test('quarter: on the unlit limb, not on the lit limb', () {
      expect(weight(sunQuarter, dark),
          closeTo(0.5 / 0.71 * LunarRadiance.intensity, 0.03));
      expect(weight(sunQuarter, lit), lessThan(0.01));
    });

    test('crescent: on the unlit side, fading with the lit fraction', () {
      expect(weight(sunCrescent, dark),
          closeTo(0.25 / 0.71 * LunarRadiance.intensity, 0.03));
      expect(weight(sunCrescent, lit), lessThan(0.01));
    });

    test('new moon: none, like the dark-side light', () {
      for (final dir in [lit, dark, const [0.0, 1.0], const [0.0, -1.0]]) {
        expect(weight(sunNew, dir), 0.0);
      }
    });

    test('full moon: no unlit limb, so none all the way round', () {
      for (final dir in [lit, dark, const [0.0, 1.0], const [0.0, -1.0]]) {
        expect(weight(sunFull, dir), closeTo(0.0, 0.01));
      }
    });

    test('97.6% lit: only a sliver on the far side, none on the lit side', () {
      expect(weight(sun976, lit), lessThan(0.01));
      expect(weight(sun976, dark), lessThan(0.40));
    });

    test('hands over with the haze: where one is strong the other is weak', () {
      for (final sun in [sunCrescent, sunQuarter, sunGibbous]) {
        for (var deg = 0; deg <= 180; deg += 15) {
          final a = deg * math.pi / 180;
          final dx = math.cos(a), dy = math.sin(a);
          final haze = LunarRadiance.hazeLit(sun, dx, dy);
          final accent =
              LunarRadiance.darkAccentWeight(sun, dx, dy) /
                  math.max(LunarRadiance.darkScale(sun) * LunarRadiance.intensity,
                      1e-9);
          expect(haze + accent, closeTo(1.0, 1e-9), reason: 'angle $deg');
        }
      }
    });

    test('waning moon mirrors it (unlit on the right)', () {
      final waning = sunFor(270);
      expect(weight(waning, const [1.0, 0.0]),
          closeTo(0.5 / 0.71 * LunarRadiance.intensity, 0.03));
      expect(weight(waning, const [-1.0, 0.0]), lessThan(0.01));
    });
  });

  group('LunarRadiance constants', () {
    test('canvas holds the whole reach on every side', () {
      // Disc diameter 200 -> radius 100; canvas radius = 100 * (1 + reach).
      expect(LunarRadiance.canvasSide(200), closeTo(200 * 2.044, 1e-9));
    });

    test('keep the dark side below the lit side and layers inside the reach',
        () {
      expect(LunarRadiance.darkNear, lessThan(0.5));
      expect(LunarRadiance.darkFar, lessThanOrEqualTo(LunarRadiance.darkNear));
      expect(LunarRadiance.coronaEdgeStart,
          lessThan(LunarRadiance.coronaEdgeEnd));
      expect(LunarRadiance.hazeFadeStart, lessThan(LunarRadiance.reach));
    });
  });
}
