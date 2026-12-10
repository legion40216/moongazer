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

/// The countdown as a screen reader should say it: "in 3 hours and 8
/// minutes", "in 1 day". Zero-valued parts are left out.
String phaseCountdownSpoken(Duration remaining) {
  final minutes = remaining.inMinutes;
  if (minutes < 1) return 'in less than a minute';

  String unit(int n, String name) => '$n $name${n == 1 ? '' : 's'}';
  final days = minutes ~/ (24 * 60);
  final hours = (minutes % (24 * 60)) ~/ 60;
  final mins = minutes % 60;

  final parts = minutes >= 24 * 60
      ? [unit(days, 'day'), if (hours > 0) unit(hours, 'hour')]
      : [if (hours > 0) unit(hours, 'hour'), if (mins > 0) unit(mins, 'minute')];
  return 'in ${parts.join(' and ')}';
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
    // One announcement for the card. The icon and the visible texts would
    // otherwise each be read out, repeating the phase name.
    final spoken = event == null
        ? null
        : 'Next phase: ${event.kind.label}, ${phaseCountdownSpoken(remaining!)}, '
            '${formatEventDateTime(event.time)}';

    return Semantics(
      container: true,
      label: spoken,
      excludeSemantics: spoken != null,
      child: Container(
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
              style: AppTextStyles.label(size: 9).copyWith(
                color: AppColors.textDim,
                letterSpacing: 1.35,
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
      ),
    );
  }
}
