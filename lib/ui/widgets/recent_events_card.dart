import 'package:flutter/material.dart';

import '../../core/models/moon_state.dart';
import '../../core/models/next_lunar_event.dart';
import '../format.dart';
import '../theme/app_theme.dart';
import 'event_icon.dart';

/// A quiet, expandable look back at events that happened recently. Its
/// centered divider separates history from the forward-looking timeline.
class RecentEventsCard extends StatefulWidget {
  final MoonState state;

  const RecentEventsCard({super.key, required this.state});

  @override
  State<RecentEventsCard> createState() => _RecentEventsCardState();
}

class _RecentEventsCardState extends State<RecentEventsCard>
    with TickerProviderStateMixin {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final events = recentEvents(widget.state);
    if (events.isEmpty) return const SizedBox.shrink();

    return Container(
      key: const Key('recentCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Semantics(
            button: true,
            expanded: _expanded,
            label: 'Just passed, ${events.length} recent events',
            child: InkWell(
              key: const Key('recentToggle'),
              borderRadius: BorderRadius.circular(6),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    const Expanded(
                      child: Divider(color: AppColors.cardBorder, height: 1),
                    ),
                    const SizedBox(width: 10),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _expanded ? Icons.history : Icons.history_outlined,
                          size: 13,
                          color: AppColors.textDim,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'JUST PASSED',
                          key: const Key('recentHeading'),
                          style: AppTextStyles.label(size: 9).copyWith(
                            color: AppColors.textDim,
                            letterSpacing: 1.35,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${events.length}',
                            key: const Key('recentCount'),
                            style: AppTextStyles.label(size: 8)
                                .copyWith(color: AppColors.textDim),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(
                          _expanded
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          size: 15,
                          color: AppColors.textDim,
                        ),
                      ],
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Divider(color: AppColors.cardBorder, height: 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Column(
                    key: const Key('recentEventsExpanded'),
                    children: [
                      const SizedBox(height: 8),
                      for (var i = 0; i < events.length; i++) ...[
                        if (i > 0) ...[
                          const SizedBox(height: 8),
                          Container(height: 1, color: AppColors.cardBorder),
                          const SizedBox(height: 8),
                        ],
                        _RecentEventRow(state: widget.state, event: events[i]),
                      ],
                      const SizedBox(height: 4),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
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
