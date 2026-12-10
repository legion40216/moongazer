import 'package:flutter/material.dart';

import '../../core/models/moon_state.dart';
import '../../core/models/next_lunar_event.dart';
import '../format.dart';
import '../theme/app_theme.dart';
import 'event_icon.dart';
import 'moon_phase_icon.dart';

/// What is coming up, in one card.
///
/// Above the divider: up to three events, soonest first, each from its own
/// source (the next moonrise or moonset when a location is set, the next
/// perigee or apogee, and an eclipse within 60 days). Below it: the next
/// lunar phase, which is always shown and never competes for a row.
class UpcomingCard extends StatelessWidget {
  final MoonState state;

  const UpcomingCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final events = upcomingEvents(state);
    final phase = nextPhase(state);
    final remaining = phase?.time.difference(state.displayTime);
    final approaching = remaining != null &&
        remaining <= kApproachingWindow &&
        !remaining.isNegative;

    return Container(
      key: const Key('upcomingCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(
          color: approaching
              ? AppColors.accent.withValues(alpha: .65)
              : AppColors.cardBorder,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'UPCOMING',
            key: const Key('upcomingHeading'),
            style: AppTextStyles.label(size: 9).copyWith(
              color: AppColors.textDim,
              letterSpacing: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          for (final event in events) ...[
            _UpcomingEventRow(state: state, event: event),
            const SizedBox(height: 10),
            Container(height: 1, color: AppColors.cardBorder),
            const SizedBox(height: 10),
          ],
          _PhaseSection(
            state: state,
            phase: phase,
            remaining: remaining,
            approaching: approaching,
          ),
        ],
      ),
    );
  }
}

/// The next lunar phase: ringed moon, name, date and how long to go.
class _PhaseSection extends StatelessWidget {
  final MoonState state;
  final UpcomingLunarEvent? phase;
  final Duration? remaining;
  final bool approaching;

  const _PhaseSection({
    required this.state,
    required this.phase,
    required this.remaining,
    required this.approaching,
  });

  double _elongation(LunarEventKind kind) => switch (kind) {
        LunarEventKind.newMoon => 0,
        LunarEventKind.firstQuarter => 90,
        LunarEventKind.fullMoon => 180,
        LunarEventKind.lastQuarter => 270,
        _ => 0,
      };

  @override
  Widget build(BuildContext context) {
    final event = phase;
    return Column(
      key: const Key('nextPhaseSection'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          approaching ? 'APPROACHING PHASE' : 'NEXT LUNAR PHASE',
          key: const Key('nextPhaseHeading'),
          style: AppTextStyles.label(size: 9).copyWith(
            letterSpacing: 1.25,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (approaching) ...[
          const SizedBox(height: 3),
          Text('WITHIN 24 HOURS',
              key: const Key('nextPhaseWithin'),
              style: AppTextStyles.label(size: 8)
                  .copyWith(color: AppColors.accent, letterSpacing: .7)),
        ],
        const SizedBox(height: 10),
        if (event == null)
          Text('No upcoming phase available',
              key: const Key('nextPhaseName'),
              style: AppTextStyles.value(size: 13))
        else
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border:
                      Border.all(color: AppColors.accent.withValues(alpha: .35)),
                  color: AppColors.accentFaint,
                ),
                child: Center(
                  child: MoonPhaseIcon(
                    elongation: _elongation(event.kind),
                    isNorthernHemisphere: state.isNorthernHemisphere,
                    size: 42,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(event.kind.label,
                        key: const Key('nextPhaseName'),
                        style: AppTextStyles.heading(size: 17)),
                    const SizedBox(height: 4),
                    Text(formatEventDateTime(event.time),
                        style: AppTextStyles.label(size: 10)),
                    const SizedBox(height: 4),
                    Text(
                      formatCountdownPhrase(remaining!),
                      key: const Key('nextPhaseCountdown'),
                      style: AppTextStyles.label(size: 11).copyWith(
                        color: approaching
                            ? AppColors.accent
                            : AppColors.accentDim,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _UpcomingEventRow extends StatelessWidget {
  final MoonState state;
  final UpcomingLunarEvent event;

  const _UpcomingEventRow({required this.state, required this.event});

  String? _detail() {
    switch (event.kind) {
      case LunarEventKind.solarEclipse:
        return state.nextSolarEclipse?.typeLabel;
      case LunarEventKind.lunarEclipse:
        return state.nextLunarEclipse?.typeLabel;
      default:
        return null;
    }
  }

  String? _emphasisLabel(EventEmphasis emphasis) => switch (emphasis) {
        EventEmphasis.imminent => 'WITHIN 24 HOURS',
        EventEmphasis.soon => 'WITHIN A WEEK',
        EventEmphasis.normal => null,
      };

  @override
  Widget build(BuildContext context) {
    final detail = _detail();
    final emphasis = eventEmphasis(event, state.displayTime);
    final emphasisLabel = _emphasisLabel(emphasis);
    final countdownColor =
        emphasis == EventEmphasis.normal ? AppColors.accentDim : AppColors.accent;
    return Row(
      key: Key('upcomingRow_${event.kind.name}'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.accentFaint,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(child: EventIcon(kind: event.kind, size: 22)),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(event.kind.label,
                  style: AppTextStyles.value(size: 12)),
              const SizedBox(height: 3),
              Text(
                [formatEventDateTime(event.time), if (detail != null) detail]
                    .join(' · '),
                style: AppTextStyles.label(size: 10),
              ),
              if (emphasisLabel != null) ...[
                const SizedBox(height: 3),
                Text(emphasisLabel,
                    key: const Key('upcomingEmphasis'),
                    style: AppTextStyles.label(size: 8).copyWith(
                        color: AppColors.accent, letterSpacing: .7)),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .35),
          child: Text(
            formatShortCountdown(event.time.difference(state.displayTime)),
            textAlign: TextAlign.right,
            style:
                AppTextStyles.label(size: 10).copyWith(color: countdownColor),
          ),
        ),
      ],
    );
  }
}
