import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/astronomy/moon_calculator.dart';
import '../../providers/providers.dart';
import '../format.dart';
import '../theme/app_theme.dart';
import 'detail_sheet.dart';
import 'orbit_geometry.dart';

/// Draggable bottom sheet explaining the Moon's orbit.
Future<void> showOrbitSheet(BuildContext context) {
  return showDetailSheet(
    context,
    Consumer(
      builder: (context, ref, _) {
        final state = ref.watch(moonStateProvider);
        return OrbitDetails(
          now: state.displayTime,
          perigee: state.nextPerigee,
          apogee: state.nextApogee,
        );
      },
    ),
  );
}

/// The sheet's content: the next perigee and apogee, why the distance changes,
/// a diagram, how big the Moon looks at each, and a few facts.
class OrbitDetails extends StatelessWidget {
  final DateTime now;
  final DateTime perigee;
  final DateTime apogee;

  const OrbitDetails({
    super.key,
    required this.now,
    required this.perigee,
    required this.apogee,
  });

  static const _facts = [
    'The average distance to the Moon is about 384,400 km.',
    'It takes about 27.55 days to go from one perigee to the next.',
    'A full Moon near perigee is often called a supermoon.',
  ];

  @override
  Widget build(BuildContext context) {
    return DetailSheetBody(
      children: [
        Text('The Moon\'s orbit',
            key: const Key('orbitSheetTitle'),
            style: AppTextStyles.heading(size: 18)),
        const SizedBox(height: 8),
        _next('Next perigee', perigee),
        const SizedBox(height: 4),
        _next('Next apogee', apogee),
        const SizedBox(height: 10),
        const SheetText('The Moon\'s path around Earth is an oval, so its '
            'distance changes through every orbit.'),
        const SheetSectionTitle('How it works'),
        const SheetText('Earth sits off the centre of the oval. The closest '
            'point is perigee and the farthest is apogee. The Sun\'s pull keeps '
            'changing the shape, so no two orbits have quite the same '
            'distances.'),
        const SizedBox(height: 12),
        const _OrbitDiagram(),
        const SizedBox(height: 16),
        _ApparentSize(
          perigeeKm: MoonCalculator.calculate(perigee).distanceKm,
          apogeeKm: MoonCalculator.calculate(apogee).distanceKm,
        ),
        const SheetSectionTitle('What you\'ll notice'),
        const SheetText('At perigee the Moon can look up to about 14% wider and '
            '30% brighter than at apogee. It is hard to spot without a side by '
            'side comparison. Tides are a little stronger around perigee.'),
        const SheetSectionTitle('Quick facts'),
        for (final fact in _facts)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: SheetText('•  $fact'),
          ),
      ],
    );
  }

  Widget _next(String label, DateTime date) {
    final remaining = date.difference(now);
    final countdown = remaining.isNegative
        ? 'passed'
        : 'in ${formatShortCountdown(remaining)}';
    return Text('$label: ${formatEventDateTime(date)} · $countdown',
        style: AppTextStyles.value(size: 12));
  }
}

/// The orbit with its oval shape exaggerated so the two distances can be seen.
class _OrbitDiagram extends StatelessWidget {
  const _OrbitDiagram();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Illustration of the Moon\'s oval orbit with Earth off centre, '
          'nearer the perigee end than the apogee end. Not to scale.',
      child: ExcludeSemantics(
        child: Column(
          children: [
            const SizedBox(
              height: 140,
              width: double.infinity,
              child: CustomPaint(painter: _EllipsePainter()),
            ),
            const SizedBox(height: 4),
            Text('Perigee (left)  ·  Earth  ·  Apogee (right)',
                textAlign: TextAlign.center,
                style: AppTextStyles.label(size: 10)),
            const SizedBox(height: 2),
            Text('Shape exaggerated, not to scale',
                style: AppTextStyles.label(size: 10)
                    .copyWith(color: AppColors.textDim)),
          ],
        ),
      ),
    );
  }
}

class _EllipsePainter extends CustomPainter {
  const _EllipsePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const a = 100.0;
    const b = 62.0;
    // Earth is at one focus of the ellipse, on the perigee (left) side.
    final earth = center.translate(-math.sqrt(a * a - b * b), 0);
    final perigee = ellipsePoint(center, a, b, 0);
    final apogee = ellipsePoint(center, a, b, math.pi);

    canvas.drawOval(
      Rect.fromCenter(center: center, width: a * 2, height: b * 2),
      Paint()
        ..color = AppColors.textDim.withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    void distance(Offset to, Color color) => canvas.drawLine(
        earth,
        to,
        Paint()
          ..color = color.withValues(alpha: .7)
          ..strokeWidth = 1.5);
    distance(perigee, AppColors.accent);
    distance(apogee, AppColors.apogee);
    canvas.drawCircle(earth, 10, Paint()..color = AppColors.textSecondary);
    canvas.drawCircle(perigee, 6, Paint()..color = AppColors.accent);
    canvas.drawCircle(apogee, 6, Paint()..color = AppColors.apogee);
  }

  @override
  bool shouldRepaint(_EllipsePainter old) => false;
}

/// The Moon at perigee and apogee, drawn in proportion to how large each looks.
class _ApparentSize extends StatelessWidget {
  final double perigeeKm;
  final double apogeeKm;

  const _ApparentSize({required this.perigeeKm, required this.apogeeKm});

  static const double _largest = 64;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _moon('Perigee', perigeeKm, _largest)),
            // Apparent width is inversely proportional to distance.
            Expanded(
                child: _moon(
                    'Apogee', apogeeKm, _largest * perigeeKm / apogeeKm)),
          ],
        ),
        const SizedBox(height: 6),
        Text('View from Earth · sizes in proportion',
            style: AppTextStyles.label(size: 10)
                .copyWith(color: AppColors.textDim)),
      ],
    );
  }

  Widget _moon(String name, double km, double diameter) {
    return MergeSemantics(
      child: Column(
        children: [
          SizedBox(
            height: _largest,
            child: Center(
              child: Container(
                key: Key('${name.toLowerCase()}Disc'),
                width: diameter,
                height: diameter,
                decoration: const BoxDecoration(
                  color: AppColors.moonSurface,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(name, style: AppTextStyles.label(size: 11)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(formatKm(km),
                style: AppTextStyles.value(size: 12), maxLines: 1),
          ),
        ],
      ),
    );
  }
}
