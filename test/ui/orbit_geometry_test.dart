import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/ui/widgets/orbit_geometry.dart';

void main() {
  const center = Offset(200, 60);
  const a = 120.0;
  const b = 35.0;

  test('every point lies exactly on the ellipse', () {
    for (var i = 0; i < 360; i += 7) {
      final p = ellipsePoint(center, a, b, i * math.pi / 180);
      final x = (p.dx - center.dx) / a;
      final y = (p.dy - center.dy) / b;
      expect(x * x + y * y, closeTo(1, 1e-9));
    }
  });

  test('perigee is the left end and apogee the right end', () {
    expect(ellipsePoint(center, a, b, 0), const Offset(80, 60));
    final apogee = ellipsePoint(center, a, b, math.pi);
    expect(apogee.dx, closeTo(320, 1e-9));
    expect(apogee.dy, closeTo(60, 1e-9));
  });

  test('the Moon passes below Earth on the way out (anticlockwise)', () {
    final quarter = ellipsePoint(center, a, b, math.pi / 2);
    expect(quarter.dx, closeTo(center.dx, 1e-9));
    expect(quarter.dy, greaterThan(center.dy));
  });

  test('Earth sits off centre, much nearer perigee than apogee', () {
    final earth = perigeeFocus(center, a, b);
    final near = (ellipsePoint(center, a, b, 0) - earth).distance;
    final far = (ellipsePoint(center, a, b, math.pi) - earth).distance;
    expect(near, lessThan(far));
    expect(near + far, closeTo(2 * a, 1e-9));
  });
}
