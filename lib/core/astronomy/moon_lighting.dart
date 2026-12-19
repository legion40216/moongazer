import 'dart:math' as math;

/// Minimal 3-vector for the lighting maths. Kept dependency-free so it is
/// trivially unit-testable (no Flutter types, no platform code).
class Vec3 {
  final double x, y, z;
  const Vec3(this.x, this.y, this.z);

  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;
  double get length => math.sqrt(dot(this));

  @override
  String toString() => 'Vec3($x, $y, $z)';
}

/// Lighting geometry for drawing the Moon as a lit sphere.
///
/// View frame: x = right, y = up, z = towards the viewer. The Moon sits at the
/// origin and the viewer looks down -z at its near side.
///
/// Conventions (identical to the existing `MoonCanvasWidget` painter, so the
/// shader moon and the 2D moon agree on every phase):
///   * elongation 0°   = new moon    (Sun behind the Moon, fully dark)
///   * elongation 90°  = first qtr   (waxing, lit on the right in the north)
///   * elongation 180° = full moon   (Sun behind the viewer, fully lit)
///   * elongation 270° = last qtr    (waning, lit on the left in the north)
///   * Southern hemisphere: the whole picture is rotated 180° about the view
///     axis (not mirrored). The existing painter does this as "rotate the
///     photo 180° and use elongation 360° − e"; here the same thing is
///     expressed as the sun direction for 360° − e plus [skyRotation].
class MoonLighting {
  const MoonLighting._();

  /// Unit vector from the Moon towards the Sun, in the view frame.
  static Vec3 sunDirection({
    required double elongationDeg,
    required bool isNorthern,
  }) {
    final e = (isNorthern ? elongationDeg : 360.0 - elongationDeg) % 360.0;
    final r = e * math.pi / 180.0;
    return Vec3(math.sin(r), 0.0, -math.cos(r));
  }

  /// Fraction (0..1) of the visible disc that is lit for this sun direction.
  /// Equals (1 − cos e) / 2, the standard illuminated fraction.
  static double litFraction(Vec3 sun) => (1.0 + sun.z) / 2.0;

  /// Rotation, in radians, to apply to the Moon's surface (colour map AND
  /// normal map, normals included) about the view axis: 0 in the north,
  /// 180° in the south.
  static double skyRotation({required bool isNorthern}) =>
      isNorthern ? 0.0 : math.pi;

  /// Simple diffuse term for a surface normal and a sun direction (both unit
  /// vectors in the same frame). 0 = facing away from the Sun.
  static double lambert(Vec3 normal, Vec3 sun) =>
      math.max(0.0, normal.dot(sun));
}
