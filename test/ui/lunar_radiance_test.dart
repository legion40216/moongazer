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
    test('rim is a soft edge, gone within about a quarter of a radius', () {
      expect(LunarRadiance.rim(0.01), closeTo(0.2292, 0.003));
      expect(LunarRadiance.rim(0.02), closeTo(0.1877, 0.003));
      expect(LunarRadiance.rim(0.1), closeTo(0.0379, 0.003));
      expect(LunarRadiance.rim(0.2), lessThan(0.006));
    });

    test('rim is softer than before: not too bright and it spreads outwards',
        () {
      expect(LunarRadiance.rimAmp, lessThanOrEqualTo(0.35));
      expect(LunarRadiance.rimScale, greaterThanOrEqualTo(0.04));
    });

    test('rim bleeds inwards onto the Moon, a little deeper than before', () {
      expect(LunarRadiance.rimBleed(0.0), closeTo(0.42, 1e-9));
      expect(LunarRadiance.rimBleed(-0.1), closeTo(0.1545, 0.002));
      expect(LunarRadiance.rimBleed(0.01), 0.0);
      expect(LunarRadiance.rimBleed(-0.7), 0.0);
    });

    test('corona is a pale glow that fades out by its end', () {
      expect(LunarRadiance.corona(0.02), closeTo(0.2507, 0.004));
      expect(LunarRadiance.corona(0.05), closeTo(0.1831, 0.004));
      expect(LunarRadiance.corona(0.10), closeTo(0.0966, 0.004));
      expect(LunarRadiance.corona(0.20), closeTo(0.0147, 0.004));
      expect(LunarRadiance.corona(LunarRadiance.coronaEdgeEnd), 0.0);
    });

    test('haze is a fainter, wider glow, fading out towards the reach', () {
      expect(LunarRadiance.haze(0.05), closeTo(0.303, 0.004));
      expect(LunarRadiance.haze(0.10), closeTo(0.255, 0.004));
      expect(LunarRadiance.haze(0.20), closeTo(0.1806, 0.004));
      expect(LunarRadiance.haze(0.30), closeTo(0.1194, 0.004));
      expect(LunarRadiance.haze(0.40), closeTo(0.0214, 0.004));
      expect(LunarRadiance.haze(0.44), lessThan(0.005));
    });

    test('layers hand over: rim goes first, then corona, then haze', () {
      expect(LunarRadiance.rim(0.1), lessThan(LunarRadiance.corona(0.1)));
      expect(LunarRadiance.corona(0.1), lessThan(LunarRadiance.haze(0.1)));
      expect(LunarRadiance.corona(0.35), 0.0);
      expect(LunarRadiance.haze(0.35), greaterThan(0.03));
      expect(LunarRadiance.haze(0.44), lessThan(LunarRadiance.haze(0.30)));
    });

    test('the whole thing is narrower than before (reach 0.46, was 0.50)', () {
      expect(LunarRadiance.reach, lessThanOrEqualTo(0.46));
      expect(total(0.45), lessThan(0.002));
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
      for (var i = 1; i < 46; i++) {
        final v = total(i / 100);
        expect(v, lessThanOrEqualTo(previous));
        previous = v;
      }
    });

    test('colours are pale and blue, nothing near a saturated blue', () {
      for (final tint in [
        LunarRadiance.tintRim,
        LunarRadiance.tintCorona,
        LunarRadiance.tintHaze,
      ]) {
        expect(tint[2], 1.0);
        // Red and green stay well up, so it reads as a blue-grey light.
        expect(tint[0], greaterThanOrEqualTo(0.6));
        expect(tint[1], greaterThanOrEqualTo(0.75));
      }
      expect(LunarRadiance.tintHaze[0], lessThan(LunarRadiance.tintCorona[0]));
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

  group('LunarRadiance constants', () {
    test('canvas holds the whole reach on every side', () {
      // Disc diameter 200 -> radius 100; canvas radius = 100 * (1 + reach).
      expect(LunarRadiance.canvasSide(200), closeTo(200 * 1.46, 1e-9));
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
