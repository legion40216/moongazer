import 'package:flutter/material.dart';

import '../../core/models/moon_state.dart';
import '../../core/models/next_lunar_event.dart';
import '../theme/app_theme.dart';
import 'info_cards.dart' show formatCountdown;

/// What the Moon does next, counted from the viewed time (so it follows the
/// time offset, a picked date and Skip Time).
class NextEventCard extends StatelessWidget {
  final MoonState state;

  const NextEventCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final major = nextMajorEvent(state);
    final riseOrSet = nextRiseOrSet(state);
    final approaching = major != null &&
        major.time.difference(state.displayTime) <= kApproachingWindow;

    return Container(
      key: const Key('nextEventCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(
          color: approaching
              ? AppColors.accent.withValues(alpha: 0.55)
              : AppColors.cardBorder,
        ),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            approaching ? 'APPROACHING' : 'NEXT LUNAR EVENT',
            key: const Key('nextEventHeading'),
            style: AppTextStyles.heading(size: 11).copyWith(
              color: AppColors.textPrimary,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          _line('nextEvent', major, AppTextStyles.cardValue(size: 14)),
          // The row stays whenever there is a location, so the card does not
          // change height as events pass.
          if (state.location != null) ...[
            const SizedBox(height: 4),
            _line('nextRiseSet', riseOrSet, AppTextStyles.label(size: 11),
                ifNone: 'No moonrise or moonset soon'),
          ],
        ],
      ),
    );
  }

  Widget _line(
    String keyPrefix,
    UpcomingLunarEvent? event,
    TextStyle style, {
    String ifNone = '—',
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            event == null
                ? ifNone
                : '${event.kind.emoji}  ${event.kind.label}',
            key: Key('${keyPrefix}Name'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        if (event != null) ...[
          const SizedBox(width: 8),
          Text(
            formatCountdown(state.displayTime, event.time),
            key: Key('${keyPrefix}Countdown'),
            style: style,
          ),
        ],
      ],
    );
  }
}
