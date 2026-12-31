import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/moon_lighting.dart';
import 'package:moongazer/core/astronomy/moon_orientation.dart';

void main() {
  void expectVec(Vec3 v, double x, double y, double z) {
    expect(v.x, closeTo(x, 1e-9));
    expect(v.y, closeTo(y, 1e-9));
    expect(v.z, closeTo(z, 1e-9));
  }

  group('sky view', () {
    test('northern sky view is the identity', () {
      final q = MoonOrientation.sky.bodyToView(isNorthern: true);
      expectVec(q.col(0), 1, 0, 0);
      expectVec(q.col(1), 0, 1, 0);
      expectVec(q.col(2), 0, 0, 1);
    });

    test('southern sky view turns the picture 180 degrees, not a mirror', () {
      final q = MoonOrientation.sky.bodyToView(isNorthern: false);
      expectVec(q.col(0), -1, 0, 0); // east now points left
      expectVec(q.col(1), 0, -1, 0); // north now points down
      expectVec(q.col(2), 0, 0, 1); // the near side still faces the viewer
    });
  });

  group('dragging', () {
    test('dragging right moves the surface right', () {
      final q = const MoonOrientation(yaw: math.pi / 2).bodyToView(isNorthern: true);
      // The point that was under the viewer is now at the right edge.
      expectVec(q.col(2), 1, 0, 0);
    });

    test('dragging down moves the surface down', () {
      final q = const MoonOrientation(pitch: math.pi / 2).bodyToView(isNorthern: true);
      expectVec(q.col(2), 0, -1, 0);
    });

    test('pitch is clamped to +-90 degrees', () {
      expect(MoonOrientation.sky.dragged(0, 10).pitch, closeTo(math.pi / 2, 1e-12));
      expect(MoonOrientation.sky.dragged(0, -10).pitch, closeTo(-math.pi / 2, 1e-12));
    });

    test('yaw wraps into (-pi, pi]', () {
      final o = MoonOrientation.sky.dragged(4.0, 0);
      expect(o.yaw, closeTo(4.0 - 2 * math.pi, 1e-12));
    });

    test('isSky is true only at the sky view', () {
      expect(MoonOrientation.sky.isSky, isTrue);
      expect(MoonOrientation.sky.dragged(0.3, 0).isSky, isFalse);
      expect(MoonOrientation.sky.dragged(0.3, 0).dragged(-0.3, 0).isSky, isTrue);
    });
  });

  test('the result is always a proper rotation (orthonormal columns)', () {
    for (final north in [true, false]) {
      for (var yaw = -3.0; yaw <= 3.0; yaw += 0.75) {
        for (var pitch = -1.5; pitch <= 1.5; pitch += 0.75) {
          final q = MoonOrientation(yaw: yaw, pitch: pitch).bodyToView(isNorthern: north);
          final c = [q.col(0), q.col(1), q.col(2)];
          for (var i = 0; i < 3; i++) {
            expect(c[i].length, closeTo(1, 1e-9));
            for (var j = i + 1; j < 3; j++) {
              expect(c[i].dot(c[j]), closeTo(0, 1e-9));
            }
          }
        }
      }
    }
  });
}
