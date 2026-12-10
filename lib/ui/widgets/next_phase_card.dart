import 'package:flutter/material.dart';

import '../../core/models/moon_state.dart';
import '../../core/models/next_lunar_event.dart';
import '../format.dart';
import '../theme/app_theme.dart';
import 'moon_phase_icon.dart';

/// Formats a positive phase countdown without repeating the large event
/// treatment used by Upcoming Events.
///
/// Under one minute: "less than 1m".
/// From one minute to under 24 hours: "3h 08m".
/// At 24 hours and above: "2d 13h".
String formatPhaseCountdown(Duration remaining) {
  final minutes = remaining.inMinutes;
  if (minutes < 1) return 'less than 1m';

  if (minutes >= 24 * 60) {
    final days = minutes ~/ (24 * 60);
    final hours = (minutes % (24 * 60)) ~/ 60;
    return '${days}d ${hours}h';
  }

  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return '${hours}h ${rest.toString().padLeft(2, '0')}m';
}

String _phaseCountdownSpoken(Duration remaining) {
  final minutes = remaining.inMinutes;
  if (minutes < 1) return 'in less than a minute';
  if (minutes >= 24 * 60) {
    final days = minutes ~/ (24 * 60);
    final hours = (minutes % (24 * 60)) ~/ 60;
    return 'in $days ${days == 1 ? 'day' : 'days'} and '
        '$hours ${hours == 1 ? 'hour' : 'hours'}';
  }

  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return 'in $rest ${rest == 1 ? 'minute' : 'minutes'}';
  if (rest == 0) return 'in $hours ${hours == 1 ? 'hour' : 'hours'}';
  return 'in $hours ${hours == 1 ? 'hour' : 'hours'} and '
      '$rest ${rest == 1 ? 'minute' : 'minutes'}';
}

/// A compact, persistent summary of the next major lunar phase.
/// Moonrise and moonset remain in their own dedicated card.
class NextPhaseCard extends StatelessWidget {
  final MoonState state;

  const NextPhaseCard({super.key, required this.state});

  double _elongation(LunarEventKind kind) => switch (kind) {
        LunarEventKind.newMoon => 0,
        LunarEventKind.firstQuarter => 90,
        LunarEventKind.fullMoon => 180,
        LunarEventKind.lastQuarter => 270,
        _ => 0,
      };

  @override
  Widget build(BuildContext context) {
    final event = nextPhase(state);
    final remaining = event?.time.difference(state.displayTime);

    return Container(
      key: const Key('nextPhaseCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'NEXT PHASE',
            key: const Key('nextPhaseHeading'),
            style: AppTextStyles.label(size: 11).copyWith(
              color: AppColors.textDim,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (event == null)
            Text(
              'No upcoming phase available',
              key: const Key('nextPhaseName'),
              style: AppTextStyles.value(size: 12),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                MoonPhaseIcon(
                  elongation: _elongation(event.kind),
                  isNorthernHemisphere: state.isNorthernHemisphere,
                  size: 28,
                  semanticLabel:
                      '${event.kind.label}, ${_phaseCountdownSpoken(remaining!)}',
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.kind.label,
                        key: const Key('nextPhaseName'),
                        style: AppTextStyles.value(size: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatEventDateTime(event.time),
                        style: AppTextStyles.label(size: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                formatPhaseCountdown(remaining!),
                key: const Key('nextPhaseCountdown'),
                style: AppTextStyles.label(size: 12).copyWith(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
