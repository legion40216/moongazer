import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/orbit_position.dart';

void main() {
  final perigee = DateTime.utc(2023, 1, 21, 20);
  const half = Duration(hours: 330, minutes: 38); // ~13.78 days
  final apogee = perigee.add(half);

  double fraction(DateTime now, DateTime nextP, DateTime nextA) =>
      OrbitPosition.fractionFromPerigee(
          now: now, nextPerigee: nextP, nextApogee: nextA);

  group('fractionFromPerigee', () {
    test('is about a quarter round halfway from perigee to apogee', () {
      final now = perigee.add(half ~/ 2);
      final f = fraction(now, perigee.add(half * 2), apogee);
      expect(f, closeTo(0.25, 0.01));
    });

    test('is about three quarters round halfway from apogee to perigee', () {
      final now = apogee.add(half ~/ 2);
      final f = fraction(now, perigee.add(half * 2), apogee.add(half * 2));
      expect(f, closeTo(0.75, 0.01));
    });

    test('is near 0.5 just before apogee and near 0 just before perigee', () {
      final beforeApogee = apogee.subtract(const Duration(minutes: 1));
      expect(fraction(beforeApogee, perigee.add(half * 2), apogee),
          closeTo(0.5, 0.001));

      final beforePerigee = perigee.subtract(const Duration(minutes: 1));
      final f = fraction(beforePerigee, perigee, perigee.add(half));
      expect(f < 0.001 || f > 0.999, isTrue);
    });

    test('stays within [0, 1) even if the next event is further than average',
        () {
      final now = perigee;
      final late = apogee.add(const Duration(days: 3));
      final f = fraction(now, perigee.add(half * 2), late);
      expect(f, inInclusiveRange(0.0, 0.5));
    });

    test('isOutbound follows which apsis comes first', () {
      expect(OrbitPosition.isOutbound(perigee.add(half * 2), apogee), isTrue);
      expect(OrbitPosition.isOutbound(perigee, apogee), isFalse);
    });
  });

  group('eccentricAnomaly', () {
    test('is 0 at perigee and pi at apogee', () {
      expect(OrbitPosition.eccentricAnomaly(0), closeTo(0, 1e-12));
      expect(OrbitPosition.eccentricAnomaly(0.5), closeTo(math.pi, 1e-9));
    });

    test('satisfies Kepler\'s equation', () {
      for (final f in [0.1, 0.25, 0.4, 0.6, 0.8, 0.95]) {
        final e = OrbitPosition.eccentricAnomaly(f);
        final m = e - OrbitPosition.eccentricity * math.sin(e);
        expect(m, closeTo(2 * math.pi * f, 1e-9));
      }
    });
  });
}
