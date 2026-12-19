import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/moon_lighting.dart';
import 'package:moongazer/ui/widgets/moon_glow.dart';

void main() {
  group('MoonGlow.gain', () {
    test('is nothing at new moon and full strength at full moon', () {
      expect(MoonGlow.gain(0.0), 0.0);
      expect(MoonGlow.gain(1.0), closeTo(1.0, 1e-12));
    });

    test('grows with the lit fraction', () {
      var previous = -1.0;
      for (var i = 0; i <= 20; i++) {
        final g = MoonGlow.gain(i / 20);
        expect(g, greaterThan(previous));
        previous = g;
      }
    });

    test('keeps a crescent present but clearly quieter than full', () {
      final crescent = MoonGlow.gain(0.17);
      expect(crescent, greaterThan(0.25));
      expect(crescent, lessThan(0.5));
      expect(MoonGlow.gain(0.5), inInclusiveRange(0.6, 0.7)); // quarter
    });

    test('clamps out-of-range input', () {
      expect(MoonGlow.gain(-0.2), 0.0);
      expect(MoonGlow.gain(1.3), closeTo(1.0, 1e-12));
    });

    test('follows the real phases from the Sun direction', () {
      double at(double elongation) => MoonGlow.gain(MoonLighting.litFraction(
          MoonLighting.sunDirection(
              elongationDeg: elongation, isNorthern: true)));
      expect(at(0), closeTo(0.0, 1e-9)); // new
      expect(at(180), closeTo(1.0, 1e-9)); // full
      expect(at(90), closeTo(at(270), 1e-9)); // waxing = waning quarter
      expect(at(48.6), lessThan(at(90)));
      expect(at(130), greaterThan(at(90)));
    });
  });

  group('MoonGlow geometry and switches', () {
    test('the drawing square is bigger than the disc by the reach', () {
      expect(MoonGlow.canvasSide(200), closeTo(200 * (1 + MoonGlow.reach), 1e-9));
    });

    test('the glow is subtle and finite', () {
      expect(MoonGlow.strength, inInclusiveRange(0.05, 0.45));
      expect(MoonGlow.reach, inInclusiveRange(0.1, 0.8));
      expect(MoonGlow.ambient, inInclusiveRange(0.0, 0.3));
      expect(kMoonGlow, isTrue);
    });
  });
}
