import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/models/moon_state.dart';
import '../../core/astronomy/moon_calculator.dart' show MoonPhaseLabel;
import '../../core/astronomy/eclipse_calculator.dart';
import '../theme/app_theme.dart';
import 'info_cards.dart' show formatCountdown;
import 'moon_phase_icon.dart';

final _infographicDate = DateFormat('d MMM');
final _infographicTime = DateFormat('HH:mm');

String _eventDate(DateTime value) =>
    '${_infographicDate.format(value.toLocal())} · ${_infographicTime.format(value.toLocal())}';

class _DataCard extends StatelessWidget {
  final String eyebrow;
  final String title;
  final Widget child;
  final Widget? trailing;

  const _DataCard({
    required this.eyebrow,
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eyebrow.toUpperCase(),
                        style: AppTextStyles.label(size: 9).copyWith(
                          letterSpacing: 1.35,
                          color: AppColors.textDim,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(title, style: AppTextStyles.heading(size: 13)),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 13),
            child,
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  const _Metric(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: AppTextStyles.label(size: 9).copyWith(letterSpacing: .7)),
        const SizedBox(height: 4),
        Text(value, style: AppTextStyles.value(size: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

class MoonStatusCard extends StatelessWidget {
  final MoonState state;
  const MoonStatusCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final illumination = (state.illumination * 100).clamp(0.0, 100.0);
    return _DataCard(
      eyebrow: 'Lunar conditions',
      title: 'Moon at a glance',
      trailing: Text(state.phase.label.toUpperCase(),
          style: AppTextStyles.label(size: 9).copyWith(color: AppColors.accent, letterSpacing: .6)),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 88,
                height: 88,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: illumination / 100,
                        strokeWidth: 3,
                        backgroundColor: AppColors.textDim.withValues(alpha: .35),
                        valueColor: const AlwaysStoppedAnimation(AppColors.accent),
                      ),
                    ),
                    MoonPhaseIcon(
                      elongation: state.elongation,
                      isNorthernHemisphere: state.isNorthernHemisphere,
                      size: 61,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 17),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${illumination.toStringAsFixed(1)}%',
                        style: AppTextStyles.hero(size: 27)),
                    const SizedBox(height: 2),
                    Text('ILLUMINATED', style: AppTextStyles.label(size: 9).copyWith(letterSpacing: 1.1)),
                    const SizedBox(height: 8),
                    Text('${state.ageInDays.toStringAsFixed(2)} days into this lunation',
                        style: AppTextStyles.label(size: 10)),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: illumination / 100,
                        minHeight: 4,
                        backgroundColor: AppColors.textDim.withValues(alpha: .25),
                        valueColor: const AlwaysStoppedAnimation(AppColors.accentDim),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Container(height: 1, color: AppColors.cardBorder),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _Metric('Moon distance', _compactKm(state.moonDistanceKm))),
              Expanded(child: _Metric('Sun distance', _compactKm(state.sunDistanceKm))),
            ],
          ),
        ],
      ),
    );
  }
}

String _compactKm(double value) {
  if (value >= 100000000) return '${(value / 1000000).toStringAsFixed(1)}m km';
  return '${(value / 1000).toStringAsFixed(0)}k km';
}

class LunarEventsCard extends StatelessWidget {
  final MoonState state;
  const LunarEventsCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final phases = <_PhaseMilestone>[
      _PhaseMilestone('New Moon', state.lastNewMoon, 0),
      _PhaseMilestone('First Quarter', state.firstQuarter, 90),
      _PhaseMilestone('Full Moon', state.fullMoon, 180),
      _PhaseMilestone('Last Quarter', state.lastQuarter, 270),
      _PhaseMilestone('Next New Moon', state.nextNewMoon, 0),
    ];
    return _DataCard(
      eyebrow: 'The lunar cycle',
      title: 'Phase timeline',
      trailing: Text('5 MILESTONES', style: AppTextStyles.label(size: 9)),
      child: Column(
        children: [
          for (var i = 0; i < phases.length; i++)
            _PhaseRow(
              milestone: phases[i],
              northern: state.isNorthernHemisphere,
              isLast: i == phases.length - 1,
              isCurrent: i == 0
                  ? state.displayTime.isBefore(state.firstQuarter)
                  : (i > 0 && i < phases.length - 1
                      ? !state.displayTime.isBefore(phases[i].date) &&
                          state.displayTime.isBefore(phases[i + 1].date)
                      : false),
            ),
        ],
      ),
    );
  }
}

class _PhaseMilestone {
  final String label;
  final DateTime date;
  final double elongation;
  const _PhaseMilestone(this.label, this.date, this.elongation);
}

class _PhaseRow extends StatelessWidget {
  final _PhaseMilestone milestone;
  final bool northern;
  final bool isLast;
  final bool isCurrent;

  const _PhaseRow({
    required this.milestone,
    required this.northern,
    required this.isLast,
    required this.isCurrent,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isCurrent ? AppColors.accent : AppColors.cardBorder,
                    ),
                    color: isCurrent ? AppColors.accentFaint : Colors.transparent,
                  ),
                  child: MoonPhaseIcon(
                    elongation: milestone.elongation,
                    isNorthernHemisphere: northern,
                    size: 21,
                  ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 1, color: AppColors.cardBorder)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 2, bottom: isLast ? 0 : 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(milestone.label,
                        style: AppTextStyles.value(size: 11).copyWith(
                          color: isCurrent ? AppColors.accent : AppColors.textPrimary,
                        )),
                  ),
                  Text(_eventDate(milestone.date),
                      style: AppTextStyles.label(size: 10).copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PeriapsisCard extends StatelessWidget {
  final MoonState state;
  const PeriapsisCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return _DataCard(
      eyebrow: 'Lunar orbit',
      title: 'Orbital range',
      trailing: Text('EARTH–MOON', style: AppTextStyles.label(size: 9)),
      child: Column(
        children: [
          SizedBox(
            height: 112,
            width: double.infinity,
            child: CustomPaint(painter: _OrbitPainter()),
          ),
          const SizedBox(height: 8),
          const Wrap(
            spacing: 16,
            runSpacing: 9,
            children: [
              _OrbitLegendItem(
                color: AppColors.textSecondary,
                label: 'Earth',
                detail: 'Centre',
              ),
              _OrbitLegendItem(
                color: AppColors.moonSurface,
                label: 'Moon',
                detail: 'On its orbit',
              ),
              _OrbitLegendItem(
                color: AppColors.accent,
                label: 'Perigee',
                detail: 'Closest to Earth',
              ),
              _OrbitLegendItem(
                color: AppColors.apogee,
                label: 'Apogee',
                detail: 'Farthest from Earth',
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            'Schematic illustration — not to scale.',
            style: AppTextStyles.label(size: 9).copyWith(
              color: AppColors.textDim,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _OrbitEvent(
                  label: 'PERIGEE',
                  description: 'Closest approach',
                  date: state.nextPerigee,
                  dotColor: AppColors.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _OrbitEvent(
                  label: 'APOGEE',
                  description: 'Farthest point',
                  date: state.nextApogee,
                  dotColor: AppColors.apogee,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrbitLegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final String detail;

  const _OrbitLegendItem({
    required this.color,
    required this.label,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTextStyles.label(size: 10).copyWith(color: color)),
            Text(detail, style: AppTextStyles.label(size: 8)),
          ],
        ),
      ],
    );
  }
}

class _OrbitEvent extends StatelessWidget {
  final String label;
  final String description;
  final DateTime date;
  final Color dotColor;

  const _OrbitEvent({
    required this.label,
    required this.description,
    required this.date,
    required this.dotColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 4, right: 7),
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTextStyles.heading(size: 10).copyWith(color: dotColor)),
              const SizedBox(height: 3),
              Text(description, style: AppTextStyles.label(size: 9)),
              const SizedBox(height: 4),
              Text(_eventDate(date), style: AppTextStyles.value(size: 10)),
            ],
          ),
        ),
      ],
    );
  }
}

class _OrbitPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * .5, size.height * .51);
    final orbit = Rect.fromCenter(center: center, width: size.width * .72, height: size.height * .68);
    final orbitPaint = Paint()
      ..color = AppColors.textDim.withValues(alpha: .8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawOval(orbit, orbitPaint);

    final earth = Paint()..color = AppColors.textSecondary;
    canvas.drawCircle(center, 13, earth);
    canvas.drawCircle(center.translate(-4, -4), 4, Paint()..color = AppColors.textPrimary.withValues(alpha: .8));

    // Perigee and apogee sit on the ends of the major axis, exactly on the line.
    final peri = Offset(orbit.left, center.dy);
    final apo = Offset(orbit.right, center.dy);
    canvas.drawCircle(peri, 5, Paint()..color = AppColors.accent);
    canvas.drawCircle(apo, 5, Paint()..color = AppColors.apogee);

    // Parametric point on the ellipse so the Moon always rides the orbit line.
    const moonAngle = -0.8; // radians, upper right
    final moon = Offset(
      center.dx + (orbit.width / 2) * math.cos(moonAngle),
      center.dy + (orbit.height / 2) * math.sin(moonAngle),
    );
    canvas.drawCircle(moon, 6, Paint()..color = AppColors.moonSurface);
    canvas.drawCircle(moon, 9, Paint()
      ..color = AppColors.moonSurface.withValues(alpha: .15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class EclipseCard extends StatelessWidget {
  final MoonState state;
  const EclipseCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return _DataCard(
      eyebrow: 'Celestial alignments',
      title: 'Upcoming eclipses',
      child: Column(
        children: [
          _EclipseTile(
            event: state.nextSolarEclipse,
            isSolar: true,
            from: state.displayTime,
          ),
          const SizedBox(height: 10),
          Container(height: 1, color: AppColors.cardBorder),
          const SizedBox(height: 10),
          _EclipseTile(
            event: state.nextLunarEclipse,
            isSolar: false,
            from: state.displayTime,
          ),
        ],
      ),
    );
  }
}

class _EclipseTile extends StatelessWidget {
  final EclipseEvent? event;
  final bool isSolar;
  final DateTime from;

  const _EclipseTile({
    required this.event,
    required this.isSolar,
    required this.from,
  });

  @override
  Widget build(BuildContext context) {
    final title = isSolar ? 'SOLAR ECLIPSE' : 'LUNAR ECLIPSE';
    return Row(
      children: [
        SizedBox(
          width: 66,
          height: 58,
          child: CustomPaint(painter: _EclipsePainter(isSolar: isSolar)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.label(size: 9).copyWith(letterSpacing: .8, color: AppColors.textSecondary)),
              const SizedBox(height: 3),
              Text(
                event == null ? 'Calculating…' : event!.typeLabel,
                style: AppTextStyles.value(size: 13),
              ),
              const SizedBox(height: 3),
              Text(
                event == null
                    ? 'Prediction is being calculated'
                    : '${_eventDate(event!.date)}  ·  ${formatCountdown(from, event!.date)}',
                style: AppTextStyles.label(size: 9),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EclipsePainter extends CustomPainter {
  final bool isSolar;
  _EclipsePainter({required this.isSolar});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    if (isSolar) {
      // Punch the Moon's disc out of the Sun so the card shows through,
      // instead of painting a fake "shadow" in the card color.
      canvas.saveLayer(Offset.zero & size, Paint());
      canvas.drawCircle(c, 20, Paint()..color = AppColors.sun);
      canvas.drawCircle(
          c.translate(9, -2), 17, Paint()..blendMode = BlendMode.clear);
      canvas.restore();
      canvas.drawCircle(c, 20, Paint()
        ..color = AppColors.sun.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1);
    } else {
      canvas.drawCircle(c, 20, Paint()..color = AppColors.moonSurface);
      // Earth's shadow, clipped to the Moon so it never spills past the limb.
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: 20)));
      canvas.drawCircle(
          c.translate(10, -3), 18, Paint()..color = AppColors.eclipseShadow);
      canvas.restore();
      canvas.drawCircle(c, 20, Paint()
        ..color = AppColors.moonSurface.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1);
    }
    final glow = Paint()
      ..color = AppColors.accent.withValues(alpha: .08)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(c, 23, glow);
  }

  @override
  bool shouldRepaint(covariant _EclipsePainter oldDelegate) =>
      oldDelegate.isSolar != isSolar;
}
