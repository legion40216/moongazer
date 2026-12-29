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
    test('rim is a thick, bright inner glow, mostly gone by about 0.3 radii',
        () {
      expect(LunarRadiance.rim(0.01), closeTo(0.2534, 0.003));
      expect(LunarRadiance.rim(0.02), closeTo(0.2292, 0.003));
      expect(LunarRadiance.rim(0.05), closeTo(0.1698, 0.003));
      expect(LunarRadiance.rim(0.1), closeTo(0.103, 0.003));
      expect(LunarRadiance.rim(0.2), closeTo(0.0379, 0.003));
      expect(LunarRadiance.rim(0.4), lessThan(0.006));
    });

    test('the light stays modest so the Moon is the focus', () {
      // Next to the limb the three layers add up to about 122 of 255, falling
      // to about 61 at 0.1 radii: the curve measured from the reference picture
      // (about 128 at the limb, 63 at 0.09 radii).
      expect(total(0.01) * 255, closeTo(122.4, 3.0));
      expect(total(0.1) * 255, closeTo(61.2, 3.0));
      expect(total(0.2) * 255, closeTo(30.5, 3.0));
      expect(LunarRadiance.rimAmp, lessThanOrEqualTo(0.35));
    });

    test('each layer leads in its own zone and the outer one is the widest',
        () {
      // Widths grow outwards: rim, then corona, then the wide faint haze.
      expect(LunarRadiance.hazeScale,
          greaterThanOrEqualTo(3.0 * LunarRadiance.coronaDecay));
      // The haze is a quiet outer layer, much dimmer than the rim at the limb.
      expect(LunarRadiance.haze(0.01) / LunarRadiance.rim(0.01), lessThan(0.25));
      expect(LunarRadiance.haze(0.01) * 255, lessThan(15.0));
      // The haze reaches further out than the corona.
      expect(LunarRadiance.reach, greaterThan(LunarRadiance.coronaEdgeEnd));
      expect(LunarRadiance.coronaEdgeStart,
          lessThan(LunarRadiance.coronaEdgeEnd));
    });

    test('rim bleeds inwards onto the Moon, only just inside the limb', () {
      expect(LunarRadiance.rimBleed(0.0), closeTo(0.42, 1e-9));
      expect(LunarRadiance.rimBleed(-0.1), closeTo(0.1545, 0.002));
      expect(LunarRadiance.rimBleed(0.01), 0.0);
      expect(LunarRadiance.rimBleed(-0.7), 0.0);
    });

    test('corona is the middle glow: leads after the rim, then tapers to nothing',
        () {
      expect(LunarRadiance.corona(0.02), closeTo(0.1707, 0.003));
      expect(LunarRadiance.corona(0.05), closeTo(0.1397, 0.003));
      expect(LunarRadiance.corona(0.10), closeTo(0.1001, 0.003));
      expect(LunarRadiance.corona(0.20), closeTo(0.0514, 0.003));
      expect(LunarRadiance.corona(0.30), closeTo(0.0264, 0.003));
      expect(LunarRadiance.corona(0.40), closeTo(0.0124, 0.003));
      expect(LunarRadiance.corona(0.50), closeTo(0.0049, 0.003));
      expect(LunarRadiance.corona(LunarRadiance.coronaEdgeEnd), 0.0);
    });

    test('haze is a faint, wide outer layer that thins out slowly', () {
      expect(LunarRadiance.haze(0.05), closeTo(0.0407, 0.003));
      expect(LunarRadiance.haze(0.10), closeTo(0.0368, 0.003));
      expect(LunarRadiance.haze(0.20), closeTo(0.0302, 0.003));
      expect(LunarRadiance.haze(0.30), closeTo(0.0247, 0.003));
      expect(LunarRadiance.haze(0.40), closeTo(0.0202, 0.003));
      expect(LunarRadiance.haze(0.50), closeTo(0.0151, 0.003));
      expect(LunarRadiance.haze(0.60), closeTo(0.0095, 0.003));
      expect(LunarRadiance.haze(0.70), closeTo(0.0048, 0.003));
      expect(LunarRadiance.haze(0.80), closeTo(0.0017, 0.003));
    });

    test('layers hand over: rim leads, then corona, then haze', () {
      String leader(double d) {
        final r = LunarRadiance.rim(d);
        final c = LunarRadiance.corona(d);
        final h = LunarRadiance.haze(d);
        if (r >= c && r >= h) return 'rim';
        return c >= h ? 'corona' : 'haze';
      }

      // Each layer leads in its own zone, matching the bands in the reference
      // picture: the rim to about 0.11 radii, the corona to about 0.31, then
      // the haze.
      expect(leader(0.01), 'rim');
      expect(leader(0.05), 'rim');
      expect(leader(0.09), 'rim');
      expect(leader(0.13), 'corona');
      expect(leader(0.20), 'corona');
      expect(leader(0.28), 'corona');
      expect(leader(0.34), 'haze');
      expect(leader(0.50), 'haze');
      expect(leader(0.60), 'haze');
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
      for (var i = 1; i < 100; i++) {
        final v = total(i / 100);
        expect(v, lessThanOrEqualTo(previous));
        previous = v;
      }
    });

    test('fades into the night sky with no visible edge', () {
      // Beyond a quarter radius the glow never loses more than about two
      // 8-bit levels (2/255) per hundredth of a radius (a few pixels), so the
      // eye finds no boundary, only a smooth slope between the layers.
      for (var i = 25; i < 100; i++) {
        final step = total(i / 100) - total((i + 1) / 100);
        expect(step, lessThan(0.008), reason: 'around ${i / 100}');
      }
      // It ends in a smooth taper, not a cut: near the reach it is almost flat.
      expect(total(LunarRadiance.reach - 0.02) * 255, lessThan(1.0));
    });

    test('each layer has its own colour: cream, grey, slate-indigo', () {
      final rim = LunarRadiance.tintRim;
      final corona = LunarRadiance.tintCorona;
      final haze = LunarRadiance.tintHaze;
      // Rim: warm cream-white (red ahead of green ahead of blue, all high).
      expect(rim[0], 1.0);
      expect(rim[0], greaterThan(rim[1]));
      expect(rim[1], greaterThan(rim[2]));
      expect(rim[2], greaterThanOrEqualTo(0.7));
      // Corona: neutral pale grey-white, red, green and blue within 0.1.
      for (final c in corona) {
        expect(c, greaterThanOrEqualTo(0.85));
        expect(c, lessThanOrEqualTo(0.97));
      }
      expect((corona[2] - corona[0]).abs(), lessThan(0.1));
      // Haze: dark slate-indigo, clearly blue and clearly darker than the
      // corona.
      expect(haze[2] - haze[0], greaterThanOrEqualTo(0.4));
      expect((haze[0] - haze[1]).abs(), lessThan(0.05));
      expect(haze[0], lessThan(corona[0] - 0.3));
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
          lessThan(10.0));
    });
  });

  group('LunarRadiance constants', () {
    test('canvas holds the whole reach on every side', () {
      // Disc diameter 200 -> radius 100; canvas radius = 100 * (1 + reach).
      expect(LunarRadiance.canvasSide(200), closeTo(200 * 1.95, 1e-9));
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
