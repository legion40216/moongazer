import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/moon_lighting.dart';
import 'package:moongazer/ui/widgets/lunar_radiance.dart';

Vec3 sunFor(double elongationDeg) => MoonLighting.sunDirection(
      elongationDeg: elongationDeg,
      isNorthern: true,
    );

void main() {
  double total(double d) =>
      LunarRadiance.rim(d) + LunarRadiance.corona(d) + LunarRadiance.haze(d);

  group('LunarRadiance layers', () {
    test('rim is bright at the limb and gone within about a tenth of a radius',
        () {
      expect(LunarRadiance.rim(0.01), closeTo(0.3336, 0.003));
      expect(LunarRadiance.rim(0.02), closeTo(0.2023, 0.003));
      expect(LunarRadiance.rim(0.1), lessThan(0.005));
      expect(LunarRadiance.rim(0.2), lessThan(0.001));
    });

    test('rim bleeds inwards onto the Moon, only just inside the limb', () {
      expect(LunarRadiance.rimBleed(0.0), closeTo(0.60, 1e-9));
      expect(LunarRadiance.rimBleed(-0.06), closeTo(0.2207, 0.002));
      expect(LunarRadiance.rimBleed(0.01), 0.0);
      expect(LunarRadiance.rimBleed(-0.5), 0.0);
    });

    test('corona is a clear blue glow that fades out by its end', () {
      expect(LunarRadiance.corona(0.02), closeTo(0.4958, 0.005));
      expect(LunarRadiance.corona(0.05), closeTo(0.3608, 0.005));
      expect(LunarRadiance.corona(0.10), closeTo(0.1961, 0.005));
      expect(LunarRadiance.corona(0.20), closeTo(0.0406, 0.005));
      expect(LunarRadiance.corona(LunarRadiance.coronaEdgeEnd), 0.0);
    });

    test('haze is a fainter, wider glow, fading out towards the reach', () {
      expect(LunarRadiance.haze(0.05), closeTo(0.3872, 0.005));
      expect(LunarRadiance.haze(0.10), closeTo(0.3258, 0.005));
      expect(LunarRadiance.haze(0.20), closeTo(0.2308, 0.005));
      expect(LunarRadiance.haze(0.30), closeTo(0.1635, 0.005));
      expect(LunarRadiance.haze(0.45), lessThan(0.03));
    });

    test('layers hand over: rim goes first, then corona, then haze', () {
      expect(LunarRadiance.rim(0.1), lessThan(LunarRadiance.corona(0.1)));
      expect(LunarRadiance.corona(0.1), lessThan(LunarRadiance.haze(0.1)));
      expect(LunarRadiance.corona(0.40), 0.0);
      expect(LunarRadiance.haze(0.40), greaterThan(0.03));
      expect(LunarRadiance.haze(0.45), lessThan(LunarRadiance.haze(0.30)));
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
      for (var i = 1; i < 50; i++) {
        final v = total(i / 100);
        expect(v, lessThanOrEqualTo(previous));
        previous = v;
      }
    });
  });

  group('LunarRadiance.lit', () {
    test('new moon: no limb is lit', () {
      final sun = sunFor(0);
      expect(LunarRadiance.lit(sun, 1, 0), 0.0);
      expect(LunarRadiance.lit(sun, -1, 0), 0.0);
    });

    test('full moon: every limb is fully lit', () {
      final sun = sunFor(180);
      for (final dir in const [
        [1.0, 0.0],
        [-1.0, 0.0],
        [0.0, 1.0],
        [0.0, -1.0],
      ]) {
        expect(LunarRadiance.lit(sun, dir[0], dir[1]), closeTo(1.0, 1e-9));
      }
    });

    test('waxing gibbous (71% lit): lit on the right, dark on the left', () {
      final sun = sunFor(114.7);
      expect(LunarRadiance.lit(sun, 1, 0), closeTo(1.0, 0.01));
      expect(LunarRadiance.lit(sun, -1, 0), closeTo(0.0, 0.01));
      // The top and bottom limbs are half way, as in the reference.
      expect(LunarRadiance.lit(sun, 0, 1), closeTo(0.36, 0.05));
      expect(LunarRadiance.lit(sun, 0, -1), closeTo(0.36, 0.05));
    });

    test('crescent (25% lit): only the lit arc, the far side is dark', () {
      final sun = sunFor(60);
      expect(LunarRadiance.lit(sun, 1, 0), closeTo(1.0, 0.01));
      expect(LunarRadiance.lit(sun, -1, 0), 0.0);
      expect(LunarRadiance.lit(sun, 0, 1), lessThan(0.1));
    });

    test('a thin crescent glows, but less than a fuller one', () {
      final thin = LunarRadiance.lit(sunFor(25.84), 1, 0);
      expect(thin, greaterThan(0.2));
      expect(thin, lessThan(LunarRadiance.lit(sunFor(60), 1, 0)));
    });

    test('mirrors for the waning moon (lit on the left)', () {
      final sun = sunFor(245.3); // 360 - 114.7
      expect(LunarRadiance.lit(sun, -1, 0), closeTo(1.0, 0.01));
      expect(LunarRadiance.lit(sun, 1, 0), closeTo(0.0, 0.01));
    });
  });

  group('LunarRadiance corona and haze follow the sunlit limb', () {
    test('waxing gibbous: full on the lit side, trailing over the terminator',
        () {
      final sun = sunFor(114.7);
      expect(LunarRadiance.coronaLit(sun, 1, 0), closeTo(1.0, 0.01));
      expect(LunarRadiance.hazeLit(sun, 1, 0), closeTo(1.0, 0.01));
      // About 75 degrees from the Sun both are still essentially full.
      expect(LunarRadiance.coronaLit(sun, 0.25, 0.968), closeTo(1.0, 0.02));
      expect(LunarRadiance.hazeLit(sun, 0.25, 0.968), closeTo(0.98, 0.02));
      // At the terminator (top and bottom of the limb) the corona is still
      // mostly there and the haze is half way.
      expect(LunarRadiance.coronaLit(sun, 0, 1), closeTo(0.791, 0.02));
      expect(LunarRadiance.hazeLit(sun, 0, 1), closeTo(0.5, 0.02));
      // Well onto the dark side only the corona trails on, faintly.
      expect(LunarRadiance.coronaLit(sun, -0.5, 0.866), closeTo(0.038, 0.01));
      expect(LunarRadiance.hazeLit(sun, -0.5, 0.866), 0.0);
      // Directly away from the Sun, neither.
      expect(LunarRadiance.coronaLit(sun, -1, 0), 0.0);
      expect(LunarRadiance.hazeLit(sun, -1, 0), 0.0);
    });

    test('the corona reaches further over the terminator than the haze', () {
      final sun = sunFor(114.7);
      // cos(angle from Sun) = -0.3: past the terminator.
      const dx = -0.3;
      final dy = 0.954; // sqrt(1 - 0.09)
      expect(LunarRadiance.coronaLit(sun, dx, dy), closeTo(0.286, 0.02));
      expect(LunarRadiance.hazeLit(sun, dx, dy), closeTo(0.0, 0.01));
    });

    test('crescent: the lit arc, with the corona trailing a little', () {
      final sun = sunFor(60);
      expect(LunarRadiance.coronaLit(sun, 1, 0), closeTo(1.0, 0.01));
      expect(LunarRadiance.coronaLit(sun, -1, 0), 0.0);
      expect(LunarRadiance.hazeLit(sun, -1, 0), 0.0);
    });

    test('full moon: the whole limb is lit; new moon: none of it', () {
      for (final dir in const [
        [1.0, 0.0],
        [-1.0, 0.0],
        [0.0, 1.0],
        [0.0, -1.0],
      ]) {
        expect(LunarRadiance.coronaLit(sunFor(180), dir[0], dir[1]),
            closeTo(1.0, 1e-6));
        expect(LunarRadiance.hazeLit(sunFor(180), dir[0], dir[1]),
            closeTo(1.0, 1e-6));
        expect(LunarRadiance.coronaLit(sunFor(0), dir[0], dir[1]), 0.0);
        expect(LunarRadiance.hazeLit(sunFor(0), dir[0], dir[1]), 0.0);
      }
    });

    test('waning moon mirrors it (lit on the left)', () {
      final sun = sunFor(245.3);
      expect(LunarRadiance.coronaLit(sun, -1, 0), closeTo(1.0, 0.01));
      expect(LunarRadiance.coronaLit(sun, 1, 0), 0.0);
    });
  });

  group('LunarRadiance.darkScale', () {
    test('full strength at the reference phase and fuller', () {
      expect(LunarRadiance.darkScale(sunFor(114.7)), closeTo(1.0, 0.01));
      expect(LunarRadiance.darkScale(sunFor(180)), 1.0);
    });

    test('fades with the lit fraction and is nothing at new moon', () {
      expect(LunarRadiance.darkScale(sunFor(0)), 0.0);
      expect(LunarRadiance.darkScale(sunFor(60)), closeTo(0.25 / 0.71, 0.02));
      expect(LunarRadiance.darkScale(sunFor(90)), closeTo(0.5 / 0.71, 0.02));
    });
  });

  group('LunarRadiance constants', () {
    test('canvas holds the whole reach on every side', () {
      // Disc diameter 200 -> radius 100; canvas radius = 100 * (1 + reach).
      expect(LunarRadiance.canvasSide(200), closeTo(200 * 1.5, 1e-9));
    });

    test('keep the dark side below the lit side and layers inside the reach',
        () {
      expect(LunarRadiance.darkNear, lessThan(0.5));
      expect(LunarRadiance.darkFar, lessThanOrEqualTo(LunarRadiance.darkNear));
      expect(LunarRadiance.coronaEdgeStart,
          lessThan(LunarRadiance.coronaEdgeEnd));
      expect(LunarRadiance.coronaLimbLo, lessThan(LunarRadiance.hazeLimbLo));
      expect(LunarRadiance.hazeFadeStart, lessThan(LunarRadiance.reach));
    });
  });
}
