import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/moon_lighting.dart';
import 'package:moongazer/ui/widgets/lunar_radiance.dart';

Vec3 sunFor(double elongationDeg) => MoonLighting.sunDirection(
      elongationDeg: elongationDeg,
      isNorthern: true,
    );

void main() {
  group('LunarRadiance.radial', () {
    test('matches the reference falloff (values out of 255)', () {
      // Fitted to a 71% waxing gibbous reference render.
      const expected = [
        [0.02, 202.0],
        [0.10, 118.5],
        [0.20, 71.0],
        [0.30, 48.5],
        [0.40, 23.0],
      ];
      for (final e in expected) {
        expect(LunarRadiance.radial(e[0]) * 255, closeTo(e[1], 2.0),
            reason: 'distance ${e[0]}');
      }
    });

    test('is nothing at the limb edge of the disc and beyond the reach', () {
      expect(LunarRadiance.radial(0.0), 0.0);
      expect(LunarRadiance.radial(-0.1), 0.0);
      expect(LunarRadiance.radial(LunarRadiance.reach), 0.0);
      expect(LunarRadiance.radial(LunarRadiance.reach + 0.2), 0.0);
    });

    test('only ever gets dimmer with distance', () {
      var previous = double.infinity;
      for (var i = 1; i < 55; i++) {
        final v = LunarRadiance.radial(i / 100);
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
      expect(LunarRadiance.canvasSide(200), closeTo(200 * 1.55, 1e-9));
    });

    test('keep the dark side below the lit side', () {
      expect(LunarRadiance.darkNear, lessThan(0.5));
      expect(LunarRadiance.darkFar, lessThanOrEqualTo(LunarRadiance.darkNear));
      expect(LunarRadiance.fadeStart, lessThan(LunarRadiance.reach));
    });
  });
}
