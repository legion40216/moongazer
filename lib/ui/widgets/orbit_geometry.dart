import 'dart:math' as math;
import 'dart:ui';

/// The point on an ellipse for an eccentric anomaly [e] (radians).
///
/// The ellipse is centred on [center] with semi-axes [a] (horizontal) and [b]
/// (vertical). Perigee is at the left end (e = 0) and the Moon travels
/// anticlockwise on screen, so it passes underneath on the way to apogee at
/// the right end (e = pi).
Offset ellipsePoint(Offset center, double a, double b, double e) => Offset(
      center.dx - a * math.cos(e),
      center.dy + b * math.sin(e),
    );
