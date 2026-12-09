import 'package:flutter/material.dart';

import '../../core/models/moon_state.dart';
import '../../core/models/next_lunar_event.dart';
import '../theme/app_theme.dart';
import 'moon_phase_icon.dart';

/// Highlights the next major lunar phase from the currently viewed time.
/// Moonrise and moonset remain in their own dedicated card.
class NextEventCard extends StatelessWidget {
  final MoonState state;
  const NextEventCard({super.key, required this.state});

  UpcomingLunarEvent? _nextPhase() {
    final candidates = <LunarEventKind, DateTime>{
      LunarEventKind.firstQuarter: state.firstQuarter,
      LunarEventKind.fullMoon: state.fullMoon,
      LunarEventKind.lastQuarter: state.lastQuarter,
      LunarEventKind.newMoon: state.nextNewMoon,
    };
    UpcomingLunarEvent? next;
    for (final entry in candidates.entries) {
      if (!entry.value.isAfter(state.displayTime)) continue;
      if (next == null || entry.value.isBefore(next.time)) {
        next = UpcomingLunarEvent(entry.key, entry.value);
      }
    }
    return next;
  }

  double _elongation(LunarEventKind kind) => switch (kind) {
        LunarEventKind.newMoon => 0,
        LunarEventKind.firstQuarter => 90,
        LunarEventKind.fullMoon => 180,
        LunarEventKind.lastQuarter => 270,
        _ => 0,
      };

  @override
  Widget build(BuildContext context) {
    final event = _nextPhase();
    final remaining = event?.time.difference(state.displayTime);
    final approaching = remaining != null &&
        remaining <= kApproachingWindow &&
        !remaining.isNegative;

    return Container(
      key: const Key('nextEventCard'),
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
          Row(
            children: [
              Expanded(
                child: Text(
                  approaching ? 'APPROACHING PHASE' : 'NEXT LUNAR PHASE',
                  key: const Key('nextEventHeading'),
                  style: AppTextStyles.label(size: 9).copyWith(
                    letterSpacing: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (approaching)
                Text('WITHIN 24 HOURS',
                    style: AppTextStyles.label(size: 8)
                        .copyWith(color: AppColors.accent)),
            ],
          ),
          const SizedBox(height: 13),
          if (event == null)
            Text('No upcoming phase available',
                key: const Key('nextEventName'),
                style: AppTextStyles.value(size: 13))
          else ...[
            Row(
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: AppColors.accent.withValues(alpha: .35)),
                    color: AppColors.accentFaint,
                  ),
                  child: Center(
                    child: MoonPhaseIcon(
                      elongation: _elongation(event.kind),
                      isNorthernHemisphere: state.isNorthernHemisphere,
                      size: 58,
                    ),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(event.kind.label,
                          key: const Key('nextEventName'),
                          style: AppTextStyles.heading(size: 18)),
                      const SizedBox(height: 5),
                      Text(
                        '${event.time.toLocal().day.toString().padLeft(2, '0')}/'
                        '${event.time.toLocal().month.toString().padLeft(2, '0')}/'
                        '${event.time.toLocal().year}  ·  '
                        '${TimeOfDay.fromDateTime(event.time.toLocal()).format(context)}',
                        style: AppTextStyles.label(size: 10),
                      ),
                      const SizedBox(height: 4),
                      Text('Next major phase',
                          style: AppTextStyles.label(size: 9)
                              .copyWith(color: AppColors.textDim)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(height: 1, color: AppColors.cardBorder),
            const SizedBox(height: 10),
            Text('TIME REMAINING',
                style: AppTextStyles.label(size: 9)
                    .copyWith(letterSpacing: 1)),
            const SizedBox(height: 7),
            _CountdownDisplay(duration: remaining!, approaching: approaching),
          ],
        ],
      ),
    );
  }
}

class _CountdownDisplay extends StatelessWidget {
  final Duration duration;
  final bool approaching;

  const _CountdownDisplay({
    required this.duration,
    required this.approaching,
  });

  @override
  Widget build(BuildContext context) {
    final values = [
      (duration.inDays.toString().padLeft(2, '0'), 'DAYS'),
      ((duration.inHours % 24).toString().padLeft(2, '0'), 'HOURS'),
      ((duration.inMinutes % 60).toString().padLeft(2, '0'), 'MINUTES'),
    ];

    return Row(
      key: const Key('nextEventCountdown'),
      children: [
        for (var i = 0; i < values.length; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(':',
                  style: AppTextStyles.hero(size: 18)
                      .copyWith(color: AppColors.textDim)),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(values[i].$1,
                    style: AppTextStyles.hero(size: 23).copyWith(
                      color: approaching ? AppColors.accent : AppColors.accentDim,
                    )),
                Text(values[i].$2,
                    style: AppTextStyles.label(size: 8)
                        .copyWith(letterSpacing: .7)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
