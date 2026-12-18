import 'dart:math' as math;
import 'package:flutter/material.dart';

class _Star {
  final double x; // 0.0 – 1.0 (normalised)
  final double y;
  final double baseSize;
  final double twinkleOffset; // phase offset for animation
  final double twinkleSpeed; // whole twinkles per loop
  final Color color;

  const _Star({
    required this.x,
    required this.y,
    required this.baseSize,
    required this.twinkleOffset,
    required this.twinkleSpeed,
    required this.color,
  });
}

class StarFieldWidget extends StatefulWidget {
  final int numStars;
  final double height;

  const StarFieldWidget({
    super.key,
    this.numStars = 1000,
    required this.height,
  });

  @override
  State<StarFieldWidget> createState() => _StarFieldWidgetState();
}

class _StarFieldWidgetState extends State<StarFieldWidget>
    with SingleTickerProviderStateMixin {
  /// One full run of the animation. Every star twinkles a whole number of
  /// times per loop (see [_generateStars]), so the end of the loop matches its
  /// start and the restart cannot be seen.
  static const _loop = Duration(seconds: 16);

  late List<_Star> _stars;
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _stars = _generateStars(widget.numStars);
    _controller = AnimationController(
      vsync: this,
      duration: _loop,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<_Star> _generateStars(int n) {
    final rng = math.Random(42); // fixed seed → deterministic layout
    final starColors = [
      Colors.white,
      const Color(0xFFCCDDFF), // blue-white
      const Color(0xFFFFEECC), // warm yellow
      const Color(0xFFFFCCCC), // faint red
    ];

    return List.generate(n, (_) {
      final size = rng.nextDouble() * 2.2 + 0.4;
      return _Star(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        baseSize: size,
        twinkleOffset: rng.nextDouble() * 2 * math.pi,
        // Whole twinkles per loop (1 to 5), the same pace as 0.5 to 2.5 over
        // half the loop. A fraction here makes the star jump when it restarts.
        twinkleSpeed: ((0.5 + rng.nextDouble() * 2.0) * 2).round().toDouble(),
        color: starColors[rng.nextInt(starColors.length)],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: _StarFieldPainter(
            stars: _stars,
            time: _controller.value * 2 * math.pi,
          ),
        );
      },
    );
  }
}

class _StarFieldPainter extends CustomPainter {
  final List<_Star> stars;
  final double time; // 0 – 2π

  _StarFieldPainter({required this.stars, required this.time});

  @override
  void paint(Canvas canvas, Size size) {
    for (final star in stars) {
      final twinkle = (math.sin(time * star.twinkleSpeed + star.twinkleOffset) + 1) / 2;
      final alpha = (0.3 + twinkle * 0.7).clamp(0.0, 1.0);
      final radius = star.baseSize * (0.7 + twinkle * 0.3);

      final paint = Paint()
        ..color = star.color.withValues(alpha: alpha)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(
        Offset(star.x * size.width, star.y * size.height),
        radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_StarFieldPainter old) => old.time != time;
}
