import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/models/moon_state.dart';
import '../../core/astronomy/moon_calculator.dart' show MoonPhaseLabel;
import '../../core/astronomy/eclipse_calculator.dart';
import '../../core/astronomy/orbit_position.dart';
import '../format.dart';
import '../theme/app_theme.dart';
import 'card_link.dart';
import 'info_cards.dart' show formatCountdown;
import 'moon_phase_icon.dart';
import 'orbit_geometry.dart';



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

/// A named value beside the illumination ring, spoken as one item. Both lines
/// shrink rather than wrap, so large system text never splits a word.
class _Readout extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Readout(this.label, this.value, {this.color = AppColors.textPrimary});

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label.toUpperCase(),
                style: AppTextStyles.label(size: 9).copyWith(letterSpacing: .7)),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: AppTextStyles.hero(size: 19).copyWith(color: color),
                maxLines: 1),
          ),
        ],
      ),
    );
  }
}

/// A distance on its own row: name on the left, number on the right.
class _DistanceRow extends StatelessWidget {
  final String label;
  final String value;
  const _DistanceRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTextStyles.label(size: 11))),
          const SizedBox(width: 8),
          // Shrinks rather than cutting the number off.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(value, style: AppTextStyles.value(size: 13), maxLines: 1),
            ),
          ),
        ],
      ),
    );
  }
}

/// The illumination ring around the Moon. One spoken value for the whole
/// picture ("Moon waxing gibbous, 62.3 percent illuminated"); the ring and the
/// icon inside it are not announced separately.
class _IlluminationRing extends StatelessWidget {
  final MoonState state;
  final double illumination; // percent, 0-100

  const _IlluminationRing({required this.state, required this.illumination});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Moon ${state.phase.label}, '
          '${illumination.toStringAsFixed(1)} percent illuminated',
      image: true,
      child: ExcludeSemantics(
        child: SizedBox(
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
      ),
    );
  }
}

/// The illumination ring, the two numbers that describe the current Moon, and
/// how far away the Moon and Sun are. The phase is named on the Moon above.
class MoonStatusCard extends StatelessWidget {
  final MoonState state;
  const MoonStatusCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final illumination = (state.illumination * 100).clamp(0.0, 100.0);
    return _DataCard(
      eyebrow: 'Lunar conditions',
      title: 'Moon at a glance',
      child: Column(
        children: [
          Row(
            children: [
              _IlluminationRing(state: state, illumination: illumination),
              const SizedBox(width: 17),
              Expanded(
                child: Row(
                  // Spare width is split evenly, so the bar stays halfway
                  // between the two readings, however long each one is.
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: _Readout('Illumination',
                          '${illumination.toStringAsFixed(1)}%',
                          color: AppColors.accent),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Container(
                        key: const Key('readoutDivider'),
                        width: 1,
                        height: 36,
                        color: AppColors.separator,
                      ),
                    ),
                    Flexible(
                      child: _Readout('Moon age',
                          '${state.ageInDays.toStringAsFixed(2)} days'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Container(height: 1, color: AppColors.separator),
          const SizedBox(height: 12),
          _DistanceRow('Moon distance', formatKm(state.moonDistanceKm)),
          const SizedBox(height: 8),
          _DistanceRow('Sun distance', formatKm(state.sunDistanceKm)),
        ],
      ),
    );
  }
}

class LunarEventsCard extends StatelessWidget {
  final MoonState state;

  /// Called by "View lunar calendar". Without it the link is left out.
  final VoidCallback? onViewCalendar;

  const LunarEventsCard({super.key, required this.state, this.onViewCalendar});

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
      trailing: Text('29.53-DAY CYCLE', style: AppTextStyles.label(size: 9)),
      child: Column(
        children: [
          for (var i = 0; i < phases.length; i++)
            _PhaseRow(
              milestone: phases[i],
              northern: state.isNorthernHemisphere,
              isLast: i == phases.length - 1,
              isCurrent: _isCurrentPhase(state.displayTime, phases, i),
            ),
          if (onViewCalendar != null) ...[
            const SizedBox(height: 8),
            CardLink(
              key: const Key('viewLunarCalendar'),
              label: 'View lunar calendar',
              onPressed: onViewCalendar!,
            ),
          ],
          const SizedBox(height: 12),
          Container(height: 1, color: AppColors.separator),
        ],
      ),
    );
  }
}

/// The live position of the Moon within the current lunation.
class LunarProgressCard extends StatelessWidget {
  final MoonState state;

  const LunarProgressCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return _DataCard(
      eyebrow: 'The lunar cycle',
      title: 'Lunar Progress',
      child: _CycleProgress(
        ageInDays: state.ageInDays,
        northern: state.isNorthernHemisphere,
        phaseLabel: state.phase.label,
        elongation: state.elongation,
      ),
    );
  }
}

/// Length of one lunation (new moon to the next new moon), in days.
const double _synodicDays = 29.530588861;

/// How far through the lunation a Moon [ageInDays] old is: 0 at new moon, 1
/// at the next new moon. Out-of-range ages are held to the ends.
double cycleFraction(double ageInDays) =>
    (ageInDays / _synodicDays).clamp(0.0, 1.0).toDouble();

/// Shows the current phase and a Moon that travels along the cycle track.
/// Its position follows cycle age; its shape follows the calculated elongation.
class _CycleProgress extends StatelessWidget {
  static const double _icon = 18;
  static const double _thumb = 10;
  static const double _movingMoon = 25;
  static const double _track = 4;

  static const _marks = <({double fraction, double elongation})>[
    (fraction: 0.0, elongation: 0.0),
    (fraction: 0.25, elongation: 90.0),
    (fraction: 0.5, elongation: 180.0),
    (fraction: 0.75, elongation: 270.0),
    (fraction: 1.0, elongation: 0.0),
  ];

  final double ageInDays;
  final bool northern;
  final String phaseLabel;
  final double elongation;

  const _CycleProgress({
    required this.ageInDays,
    required this.northern,
    required this.phaseLabel,
    required this.elongation,
  });

  @override
  Widget build(BuildContext context) {
    final fraction = cycleFraction(ageInDays);
    final elapsed = ageInDays.clamp(0.0, _synodicDays).toStringAsFixed(1);
    final total = _synodicDays.toStringAsFixed(1);
    final dim = AppColors.textDim.withValues(alpha: .25);

    return Semantics(
      key: const Key('cycleProgress'),
      container: true,
      label: 'Moon is $elapsed days into the $total-day cycle, $phaseLabel',
      child: ExcludeSemantics(
        child: LayoutBuilder(builder: (context, constraints) {
          // Icons and bar share one scale: the bar is inset by half an icon on
          // each side so an icon's centre sits exactly on its point of the bar.
          final inner = math.max(0.0, constraints.maxWidth - _icon);
          final thumbX = _icon / 2 + fraction * inner;
          final moonLeft = (thumbX - _movingMoon / 2)
              .clamp(0.0, math.max(0.0, constraints.maxWidth - _movingMoon))
              .toDouble();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                phaseLabel,
                key: const Key('lunarProgressPhase'),
                style: AppTextStyles.label(size: 11)
                    .copyWith(color: AppColors.accent, letterSpacing: .4),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: _movingMoon + 2,
                width: double.infinity,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final m in _marks)
                      Positioned(
                        left: m.fraction * inner,
                        top: _movingMoon - _icon,
                        child: MoonPhaseIcon(
                          elongation: m.elongation,
                          isNorthernHemisphere: northern,
                          size: _icon,
                        ),
                      ),
                    AnimatedPositioned(
                      key: const Key('movingProgressMoon'),
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeInOut,
                      left: moonLeft,
                      top: 0,
                      width: _movingMoon,
                      height: _movingMoon,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: elongation),
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeInOut,
                        builder: (context, angle, child) => MoonPhaseIcon(
                          elongation: angle,
                          isNorthernHemisphere: northern,
                          size: _movingMoon,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: _thumb,
                width: double.infinity,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: _icon / 2,
                      right: _icon / 2,
                      top: (_thumb - _track) / 2,
                      height: _track,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: dim,
                          borderRadius: BorderRadius.circular(_track / 2),
                        ),
                      ),
                    ),
                    Positioned(
                      left: _icon / 2,
                      top: (_thumb - _track) / 2,
                      width: fraction * inner,
                      height: _track,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(_track / 2),
                        ),
                      ),
                    ),
                    Positioned(
                      left: thumbX - _thumb / 2,
                      top: 0,
                      width: _thumb,
                      height: _thumb,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.accent,
                          border: Border.all(color: AppColors.card, width: 1.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 7),
              // Each label may wrap, so large system text never overflows.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '0 days',
                        key: const Key('cycleStartLabel'),
                        style: AppTextStyles.label(size: 10),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.center,
                      child: Text(
                        '$elapsed days elapsed',
                        key: const Key('cycleElapsedLabel'),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.label(size: 10)
                            .copyWith(color: AppColors.accent),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$total days',
                        key: const Key('cycleEndLabel'),
                        textAlign: TextAlign.right,
                        style: AppTextStyles.label(size: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        }),
      ),
    );
  }
}

/// Whether [now] falls in the stretch that starts at milestone [i]: after the
/// last new moon and before the first quarter for the first row, and between
/// this milestone and the next for the middle ones. The final row (the next
/// new moon) is never current: it is still ahead.
bool _isCurrentPhase(DateTime now, List<_PhaseMilestone> phases, int i) {
  if (i == phases.length - 1) return false;
  return i == 0
      ? now.isBefore(phases[1].date)
      : !now.isBefore(phases[i].date) && now.isBefore(phases[i + 1].date);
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
                      color: isCurrent ? AppColors.accent : AppColors.separator,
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
                  Expanded(child: Container(width: 1, color: AppColors.separator)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 2, bottom: isLast ? 0 : 14),
              // Both sides may wrap, so large system text never pushes the
              // date out of the card.
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(milestone.label,
                        style: AppTextStyles.value(size: 11).copyWith(
                          color: isCurrent ? AppColors.accent : AppColors.textPrimary,
                        )),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(formatEventDateTime(milestone.date),
                        textAlign: TextAlign.right,
                        style: AppTextStyles.label(size: 10).copyWith(color: AppColors.textSecondary)),
                  ),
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

  /// Called when the card is tapped. With it the card shows "View details".
  final VoidCallback? onViewDetails;

  const PeriapsisCard({super.key, required this.state, this.onViewDetails});

  @override
  Widget build(BuildContext context) {
    final outbound =
        OrbitPosition.isOutbound(state.nextPerigee, state.nextApogee);
    final fraction = OrbitPosition.fractionFromPerigee(
      now: state.displayTime,
      nextPerigee: state.nextPerigee,
      nextApogee: state.nextApogee,
    );
    final heading = outbound ? 'apogee' : 'perigee';
    final card = _DataCard(
      eyebrow: 'Lunar orbit',
      title: 'Orbital range',
      // The tap target over the card already says this to screen readers.
      trailing: onViewDetails == null
          ? null
          : const ExcludeSemantics(child: _ViewDetails()),
      child: Column(
        children: [
          Semantics(
            label: 'Schematic of the Moon\'s orbit around Earth. The Moon is '
                '${formatKm(state.moonDistanceKm)} away, heading towards '
                '$heading',
            child: SizedBox(
              height: 112,
              width: double.infinity,
              child: CustomPaint(painter: OrbitPainter(fraction: fraction)),
            ),
          ),
          const SizedBox(height: 8),
          const _OrbitLegend(),
          const SizedBox(height: 6),
          Text(
            'Moon heading towards $heading · schematic, not to scale',
            textAlign: TextAlign.center,
            style: AppTextStyles.label(size: 10).copyWith(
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
    if (onViewDetails == null) return card;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        card,
        // Over the card, so the whole of it responds and shows the ripple.
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Semantics(
              button: true,
              label: 'View orbit details',
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const Key('orbitDetails'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: onViewDetails,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The green "View details" label in a card's header.
class _ViewDetails extends StatelessWidget {
  const _ViewDetails();

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints:
          BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .35),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text('View details',
                textAlign: TextAlign.right,
                style: AppTextStyles.label(size: 11).copyWith(
                    color: AppColors.accent, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward_rounded,
              size: 14, color: AppColors.accent),
        ],
      ),
    );
  }
}

/// Names the two bodies in the orbit diagram. Perigee and apogee are already
/// named, with their own colors, in the rows below it, so they are not
/// repeated here. A [Wrap] so it flows onto a second line at large text sizes.
class _OrbitLegend extends StatelessWidget {
  const _OrbitLegend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 18,
      runSpacing: 4,
      children: const [
        _LegendItem('Earth', AppColors.textSecondary),
        _LegendItem('Moon', AppColors.moonSurface),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  final String label;
  final Color color;
  const _LegendItem(this.label, this.color);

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
        Text(label, style: AppTextStyles.label(size: 11)),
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
              Text(formatEventDateTime(date), style: AppTextStyles.value(size: 10)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Draws Earth, the orbit, the perigee/apogee markers and the Moon.
///
/// [fraction] is how far round the orbit the Moon is, from 0 at perigee to
/// 0.5 at apogee (see [OrbitPosition.fractionFromPerigee]).
class OrbitPainter extends CustomPainter {
  final double fraction;
  const OrbitPainter({required this.fraction});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * .5, size.height * .51);
    final a = size.width * .72 / 2;
    final b = size.height * .68 / 2;
    final orbit = Rect.fromCenter(center: center, width: a * 2, height: b * 2);
    canvas.drawOval(
      orbit,
      Paint()
        ..color = AppColors.textDim.withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Towards perigee. The exact focus of an oval this flat would put Earth on
    // top of the perigee dot, so it stops a little short.
    final earth = center.translate(-a * .6, 0);
    canvas.drawCircle(earth, 13, Paint()..color = AppColors.textSecondary);
    canvas.drawCircle(earth.translate(-4, -4), 4,
        Paint()..color = AppColors.textPrimary.withValues(alpha: .8));

    // Perigee and apogee sit on the ends of the major axis, exactly on the line.
    canvas.drawCircle(ellipsePoint(center, a, b, 0), 5,
        Paint()..color = AppColors.accent);
    canvas.drawCircle(ellipsePoint(center, a, b, math.pi), 5,
        Paint()..color = AppColors.apogee);

    final moon = ellipsePoint(
        center, a, b, OrbitPosition.eccentricAnomaly(fraction));
    canvas.drawCircle(moon, 6, Paint()..color = AppColors.moonSurface);
    canvas.drawCircle(
        moon,
        9,
        Paint()
          ..color = AppColors.moonSurface.withValues(alpha: .15)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(covariant OrbitPainter oldDelegate) =>
      oldDelegate.fraction != fraction;
}

class EclipseCard extends StatelessWidget {
  final MoonState state;

  /// Called when an eclipse row is tapped, to show its details.
  final ValueChanged<EclipseEvent>? onSelect;

  const EclipseCard({super.key, required this.state, this.onSelect});

  @override
  Widget build(BuildContext context) {
    return _DataCard(
      eyebrow: 'Celestial alignments',
      title: 'Upcoming eclipses',
      child: Column(
        children: [
          _EclipseTile(
            key: const Key('eclipseRow_solar'),
            event: state.nextSolarEclipse,
            isSolar: true,
            from: state.displayTime,
            onSelect: onSelect,
          ),
          const SizedBox(height: 10),
          Container(height: 1, color: AppColors.separator),
          const SizedBox(height: 10),
          _EclipseTile(
            key: const Key('eclipseRow_lunar'),
            event: state.nextLunarEclipse,
            isSolar: false,
            from: state.displayTime,
            onSelect: onSelect,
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
  final ValueChanged<EclipseEvent>? onSelect;

  const _EclipseTile({
    super.key,
    required this.event,
    required this.isSolar,
    required this.from,
    this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final title = isSolar ? 'SOLAR ECLIPSE' : 'LUNAR ECLIPSE';
    final e = event;
    final onTap =
        e == null || onSelect == null ? null : () => onSelect!(e);
    return Semantics(
      container: true,
      button: onTap != null,
      onTap: onTap,
      label: _eclipseSemanticLabel(),
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: _row(title, tappable: onTap != null),
          ),
        ),
      ),
    );
  }

  /// "Solar eclipse, Total, 8 Apr · 18:17, in 90d 4h 12m", read as one item.
  String _eclipseSemanticLabel() {
    final kind = isSolar ? 'Solar eclipse' : 'Lunar eclipse';
    final e = event;
    if (e == null) return '$kind: prediction is being calculated';
    final countdown = formatCountdown(from, e.date);
    return [
      kind,
      e.typeLabel,
      formatEventDateTime(e.date),
      if (countdown.isNotEmpty) countdown,
    ].join(', ');
  }

  Widget _row(String title, {required bool tappable}) {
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
                    : '${formatEventDateTime(event!.date)}  ·  ${formatCountdown(from, event!.date)}',
                style: AppTextStyles.label(size: 9),
              ),
            ],
          ),
        ),
        if (tappable)
          const Icon(Icons.chevron_right, size: 18, color: AppColors.textDim),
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
