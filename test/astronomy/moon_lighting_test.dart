import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/moon_lighting.dart';

void main() {
  Vec3 sun(double e, {bool north = true}) =>
      MoonLighting.sunDirection(elongationDeg: e, isNorthern: north);

  group('key phases, northern hemisphere', () {
    test('new moon: Sun behind the Moon, nothing lit', () {
      final s = sun(0);
      expect(s.x, closeTo(0, 1e-9));
      expect(s.z, closeTo(-1, 1e-9));
      expect(MoonLighting.litFraction(s), closeTo(0, 1e-9));
    });

    test('first quarter: lit on the right, half lit', () {
      final s = sun(90);
      expect(s.x, closeTo(1, 1e-9));
      expect(s.z, closeTo(0, 1e-9));
      expect(MoonLighting.litFraction(s), closeTo(0.5, 1e-9));
    });

    test('full moon: Sun behind the viewer, fully lit', () {
      final s = sun(180);
      expect(s.z, closeTo(1, 1e-9));
      expect(MoonLighting.litFraction(s), closeTo(1, 1e-9));
    });

    test('last quarter: lit on the left, half lit', () {
      final s = sun(270);
      expect(s.x, closeTo(-1, 1e-9));
      expect(MoonLighting.litFraction(s), closeTo(0.5, 1e-9));
    });

    test('waxing is lit on the right, waning on the left', () {
      for (final e in [10.0, 45.0, 90.0, 135.0, 170.0]) {
        expect(sun(e).x, greaterThan(0), reason: 'e=$e');
      }
      for (final e in [190.0, 225.0, 270.0, 315.0, 350.0]) {
        expect(sun(e).x, lessThan(0), reason: 'e=$e');
      }
    });
  });

  group('southern hemisphere', () {
    test('is a 180 degree rotation of the picture, not a mirror', () {
      expect(MoonLighting.skyRotation(isNorthern: true), 0);
      expect(MoonLighting.skyRotation(isNorthern: false), closeTo(math.pi, 1e-12));
    });

    test('waxing is lit on the left in the south', () {
      expect(sun(90, north: false).x, closeTo(-1, 1e-9));
      expect(sun(270, north: false).x, closeTo(1, 1e-9));
    });

    test('new and full moon look the same in both hemispheres', () {
      expect(sun(0, north: false).z, closeTo(-1, 1e-9));
      expect(sun(180, north: false).z, closeTo(1, 1e-9));
    });
  });

  group('geometry', () {
    test('sun direction is always a unit vector', () {
      for (var e = -720.0; e <= 720.0; e += 7.5) {
        for (final n in [true, false]) {
          expect(sun(e, north: n).length, closeTo(1, 1e-12), reason: 'e=$e');
        }
      }
    });

    test('lit fraction equals (1 - cos e) / 2 in both hemispheres', () {
      for (var e = 0.0; e < 360.0; e += 15.0) {
        final expected = (1 - math.cos(e * math.pi / 180)) / 2;
        for (final n in [true, false]) {
          expect(MoonLighting.litFraction(sun(e, north: n)),
              closeTo(expected, 1e-9),
              reason: 'e=$e north=$n');
        }
      }
    });

    test('angles outside 0..360 wrap around', () {
      expect(sun(450).x, closeTo(sun(90).x, 1e-9));
      expect(sun(-90).x, closeTo(sun(270).x, 1e-9));
    });

    test('lambert is 0 facing away and 1 facing the Sun', () {
      final s = sun(180); // full moon, Sun straight at the viewer
      expect(MoonLighting.lambert(const Vec3(0, 0, 1), s), closeTo(1, 1e-9));
      expect(MoonLighting.lambert(const Vec3(0, 0, -1), s), 0);
      // Limb points are at 90 degrees to the Sun at full moon.
      expect(MoonLighting.lambert(const Vec3(1, 0, 0), s), closeTo(0, 1e-9));
    });
  });
}
