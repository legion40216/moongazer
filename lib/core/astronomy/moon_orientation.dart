import 'dart:math' as math;

import 'moon_lighting.dart';

/// 3x3 rotation matrix, row-major. Only what the Moon renderer needs.
class Mat3 {
  final List<double> m; // 9 values, row-major
  const Mat3(this.m);

  static const identity = Mat3([1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0]);

  /// Rotation about the x axis (right). Positive angle moves the near point
  /// (0, 0, 1) towards -y, i.e. down the screen.
  factory Mat3.rotX(double a) {
    final c = math.cos(a), s = math.sin(a);
    return Mat3([1.0, 0.0, 0.0, 0.0, c, -s, 0.0, s, c]);
  }

  /// Rotation about the y axis (up). Positive angle moves the near point
  /// (0, 0, 1) towards +x, i.e. to the right.
  factory Mat3.rotY(double a) {
    final c = math.cos(a), s = math.sin(a);
    return Mat3([c, 0.0, s, 0.0, 1.0, 0.0, -s, 0.0, c]);
  }

  /// Rotation about the z axis (towards the viewer), counter-clockwise.
  factory Mat3.rotZ(double a) {
    final c = math.cos(a), s = math.sin(a);
    return Mat3([c, -s, 0.0, s, c, 0.0, 0.0, 0.0, 1.0]);
  }

  Mat3 operator *(Mat3 o) {
    final r = List<double>.filled(9, 0.0);
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        var v = 0.0;
        for (var k = 0; k < 3; k++) {
          v += m[i * 3 + k] * o.m[k * 3 + j];
        }
        r[i * 3 + j] = v;
      }
    }
    return Mat3(r);
  }

  /// Column [j] as a vector (where the j-th axis ends up after the rotation).
  Vec3 col(int j) => Vec3(m[j], m[3 + j], m[6 + j]);

  Vec3 mul(Vec3 v) => Vec3(
        m[0] * v.x + m[1] * v.y + m[2] * v.z,
        m[3] * v.x + m[4] * v.y + m[5] * v.z,
        m[6] * v.x + m[7] * v.y + m[8] * v.z,
      );
}

/// How far the user has turned the Moon away from the real sky view.
///
/// [sky] (yaw 0, pitch 0) is exactly what the home screen shows: near side
/// towards the viewer, rotated 180 degrees in the southern hemisphere.
/// The Sun does not move while the Moon is turned: only the surface does.
class MoonOrientation {
  /// Turn about the screen's vertical axis, radians. Positive = surface moves
  /// to the right.
  final double yaw;

  /// Tilt about the screen's horizontal axis, radians, clamped to +-90 degrees.
  /// Positive = surface moves down.
  final double pitch;

  const MoonOrientation({this.yaw = 0.0, this.pitch = 0.0});

  static const sky = MoonOrientation();
  static const double maxPitch = math.pi / 2;

  bool get isSky => yaw.abs() < 1e-9 && pitch.abs() < 1e-9;

  /// A new orientation after a drag of ([dxRadians], [dyRadians]).
  MoonOrientation dragged(double dxRadians, double dyRadians) {
    var y = (yaw + dxRadians) % (2 * math.pi);
    if (y > math.pi) y -= 2 * math.pi;
    final p = (pitch + dyRadians).clamp(-maxPitch, maxPitch).toDouble();
    return MoonOrientation(yaw: y, pitch: p);
  }

  /// Rotation taking body-fixed directions (x = east, y = north, z = the
  /// point under the viewer in the sky view) into the view frame.
  Mat3 bodyToView({required bool isNorthern}) =>
      Mat3.rotX(pitch) *
      Mat3.rotY(yaw) *
      Mat3.rotZ(MoonLighting.skyRotation(isNorthern: isNorthern));
}
