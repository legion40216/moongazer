import 'package:flutter/material.dart';

import '../../core/models/moon_state.dart';
import '../../core/models/next_lunar_event.dart';
import '../format.dart';
import '../theme/app_theme.dart';
import 'event_icon.dart';

/// What has just happened: up to two events that passed recently, newest
/// first, so an event is not simply gone the moment it is over. Quiet on
/// purpose (muted colours, no countdown) so it never competes with
/// [UpcomingCard], and absent when nothing has happened lately.
///
/// "Recently" is per kind: a few hours for a moonrise or moonset, a day for a
/// phase or an apsis, a few days for an eclipse. It follows the viewed time,
/// so scrubbing the time slider shows what had just passed at that moment.
class RecentEventsCard extends StatelessWidget {
  final MoonState state;

  const RecentEventsCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final events = recentEvents(state);
    if (events.isEmpty) return const SizedBox.shrink();

    return Container(
      key: const Key('recentCard'),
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
            'JUST PASSED',
            key: const Key('recentHeading'),
            style: AppTextStyles.label(size: 9).copyWith(
              color: AppColors.textDim,
              letterSpacing: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < events.length; i++) ...[
            if (i > 0) ...[
              const SizedBox(height: 8),
              Container(height: 1, color: AppColors.cardBorder),
              const SizedBox(height: 8),
            ],
            _RecentEventRow(state: state, event: events[i]),
          ],
        ],
      ),
    );
  }
}

class _RecentEventRow extends StatelessWidget {
  final MoonState state;
  final UpcomingLunarEvent event;

  const _RecentEventRow({required this.state, required this.event});

  @override
  Widget build(BuildContext context) {
    final ago = state.displayTime.difference(event.time);

    return Row(
      key: Key('recentRow_${event.kind.name}'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Opacity(
          opacity: .7,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: EventIcon(
                kind: event.kind,
                size: 20,
                isNorthernHemisphere: state.isNorthernHemisphere,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(event.kind.label,
                  style: AppTextStyles.value(size: 12)
                      .copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 2),
              Text(formatEventDateTime(event.time),
                  style: AppTextStyles.label(size: 10)
                      .copyWith(color: AppColors.textDim)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ExcludeSemantics(
                child: Icon(Icons.check_circle_outline,
                    size: 13, color: AppColors.textDim),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  formatAgo(ago),
                  key: Key('recentAgo_${event.kind.name}'),
                  textAlign: TextAlign.right,
                  style: AppTextStyles.label(size: 10)
                      .copyWith(color: AppColors.textDim),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
