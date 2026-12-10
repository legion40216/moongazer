import 'package:flutter/material.dart';

import '../../core/models/moon_state.dart';
import '../../core/models/next_lunar_event.dart';
import '../format.dart';
import '../theme/app_theme.dart';

/// Lists up to three upcoming events, soonest first: the next moonrise or
/// moonset (with a location), the next perigee or apogee, and an eclipse
/// within 60 days. Lunar phases stay in [NextPhaseCard].
class UpcomingEventsCard extends StatelessWidget {
  final MoonState state;

  const UpcomingEventsCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final events = upcomingEvents(state);

    return Container(
      key: const Key('upcomingEventsCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'UPCOMING EVENTS',
            key: const Key('upcomingEventsHeading'),
            style: AppTextStyles.label(size: 9).copyWith(
              color: AppColors.textDim,
              letterSpacing: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text('Soonest first, beyond the lunar phases',
              style: AppTextStyles.label(size: 10)),
          const SizedBox(height: 12),
          if (events.isEmpty)
            Text('No upcoming events available',
                key: const Key('upcomingEventsEmpty'),
                style: AppTextStyles.value(size: 12))
          else
            for (var i = 0; i < events.length; i++) ...[
              if (i > 0) ...[
                const SizedBox(height: 10),
                Container(height: 1, color: AppColors.cardBorder),
                const SizedBox(height: 10),
              ],
              _UpcomingEventRow(state: state, event: events[i]),
            ],
        ],
      ),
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

  IconData _icon() {
    switch (event.kind) {
      case LunarEventKind.perigee:
        return Icons.south_east;
      case LunarEventKind.apogee:
        return Icons.north_east;
      case LunarEventKind.solarEclipse:
        return Icons.wb_sunny_outlined;
      case LunarEventKind.lunarEclipse:
        return Icons.nights_stay_outlined;
      case LunarEventKind.moonrise:
      case LunarEventKind.moonset:
        return Icons.nightlight_outlined;
      default:
        return Icons.event;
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
          child: Icon(_icon(), size: 18, color: AppColors.accentDim),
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
        Text(
          formatShortCountdown(event.time.difference(state.displayTime)),
          textAlign: TextAlign.right,
          style: AppTextStyles.label(size: 10).copyWith(color: countdownColor),
        ),
      ],
    );
  }
}
