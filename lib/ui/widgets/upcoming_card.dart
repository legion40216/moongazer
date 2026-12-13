import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/models/moon_state.dart';
import '../../core/models/next_lunar_event.dart';
import '../format.dart';
import '../theme/app_theme.dart';
import 'event_icon.dart';
import 'moon_phase_icon.dart';

/// What is coming up, in one card.
///
/// Shows upcoming events first, expandable recent history in the middle,
/// and the next lunar phase at the bottom. Up to three upcoming events are
/// shown, soonest first, each from its own source.
class UpcomingCard extends StatelessWidget {
  final MoonState state;

  /// Called when an event is tapped, to show the card with its details.
  final ValueChanged<LunarEventKind>? onEventTap;

  /// Called when the upcoming lunar phase is tapped, to show its details.
  final ValueChanged<UpcomingLunarEvent>? onPhaseTap;

  /// Called by the calendar link under the lunar phase. No callback, no link.
  final VoidCallback? onViewCalendar;

  const UpcomingCard({
    super.key,
    required this.state,
    this.onEventTap,
    this.onPhaseTap,
    this.onViewCalendar,
  });

  Widget _link(LunarEventKind kind, Widget child) => _EventLink(
        onTap: onEventTap == null ? null : () => onEventTap!(kind),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final events = upcomingEvents(state);
    final phase = nextPhase(state);
    final following = followingPhase(state);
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
          if (events.isNotEmpty) ...[
            _link(events.first.kind,
                _FeaturedEventRow(state: state, event: events.first)),
            for (var i = 1; i < events.length; i++) ...[
              const SizedBox(height: 10),
              Container(height: 1, color: AppColors.separator),
              const SizedBox(height: 10),
              _link(events[i].kind,
                  _UpcomingEventRow(state: state, event: events[i])),
            ],
            const SizedBox(height: 10),
            Container(height: 1, color: AppColors.separator),
            const SizedBox(height: 10),
          ],
          if (recentEvents(state).isNotEmpty) ...[
            _RecentEventsSection(state: state, link: _link),
            const SizedBox(height: 10),
            Container(height: 1, color: AppColors.separator),
            const SizedBox(height: 10),
          ],
          // With no phase there is nothing to link to.
          if (phase == null)
            _PhaseSection(
              state: state,
              phase: phase,
              following: following,
              remaining: remaining,
              approaching: approaching,
              tappable: false,
            )
          else
            _EventLink(
              onTap: onPhaseTap == null ? null : () => onPhaseTap!(phase),
              chevron: false,
              child: _PhaseSection(
                state: state,
                phase: phase,
                following: following,
                remaining: remaining,
                approaching: approaching,
                tappable: onPhaseTap != null,
              ),
            ),
          // Outside the phase link above: this one leads to the calendar.
          if (onViewCalendar != null) ...[
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                key: const Key('viewLunarCalendar'),
                onPressed: onViewCalendar,
                style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        'View lunar calendar',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.label(size: 12).copyWith(
                          color: AppColors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward_rounded, size: 16),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}


/// Marks an entry as one that leads somewhere.
class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(left: 4),
      child: Icon(Icons.chevron_right, size: 18, color: AppColors.textDim),
    );
  }
}

/// Makes an event tappable, with a ripple over the card and a chevron so it can
/// be seen to be tappable.
class _EventLink extends StatelessWidget {
  final VoidCallback? onTap;

  /// False when [child] places the chevron itself.
  final bool chevron;
  final Widget child;

  const _EventLink({
    required this.onTap,
    required this.child,
    this.chevron = true,
  });

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(9),
            child: chevron
                ? Row(children: [Expanded(child: child), const _Chevron()])
                : child,
          ),
        ),
      ),
    );
  }
}

/// The existing Just Passed divider and expandable history, now inside
/// [UpcomingCard] between upcoming events and the next lunar phase.
class _RecentEventsSection extends StatefulWidget {
  final MoonState state;

  final Widget Function(LunarEventKind kind, Widget child) link;

  const _RecentEventsSection({required this.state, required this.link});

  @override
  State<_RecentEventsSection> createState() => _RecentEventsSectionState();
}

class _RecentEventsSectionState extends State<_RecentEventsSection>
    with TickerProviderStateMixin {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final events = recentEvents(widget.state);
    if (events.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                // A label sitting on a line, rather than a row of two lines and
                // a fixed-width label: the text can shrink at large text sizes
                // instead of pushing the row past the card.
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Divider(color: AppColors.separator, height: 1),
                    Container(
                      color: AppColors.card,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _expanded ? Icons.history : Icons.history_outlined,
                            size: 13,
                            color: AppColors.textDim,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              'JUST PASSED',
                              key: const Key('recentHeading'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.label(size: 9).copyWith(
                                color: AppColors.textDim,
                                letterSpacing: 1.35,
                                fontWeight: FontWeight.w700,
                              ),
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
                          Container(height: 1, color: AppColors.separator),
                          const SizedBox(height: 8),
                        ],
                        widget.link(
                            events[i].kind,
                            _RecentEventRow(
                                state: widget.state, event: events[i])),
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


/// The next lunar phase: ringed moon, name, date and how long to go.
class _PhaseSection extends StatelessWidget {
  final MoonState state;
  final UpcomingLunarEvent? phase;
  final UpcomingLunarEvent? following;
  final Duration? remaining;
  final bool approaching;
  final bool tappable;

  const _PhaseSection({
    required this.state,
    required this.phase,
    required this.following,
    required this.remaining,
    required this.approaching,
    required this.tappable,
  });

  @override
  Widget build(BuildContext context) {
    // A public field can't be null-promoted, so read it once.
    final next = following;
    final event = phase;
    return Column(
      key: const Key('nextPhaseSection'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          approaching ? 'APPROACHING PHASE' : 'UPCOMING LUNAR PHASE',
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
                    elongation: phaseElongation(event.kind) ?? 0,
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
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // On the right, like the countdowns of the rows above.
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * .35),
                child: Text(
                  formatShortCountdown(remaining!),
                  key: const Key('nextPhaseCountdown'),
                  textAlign: TextAlign.right,
                  style: AppTextStyles.label(size: 11).copyWith(
                    color:
                        approaching ? AppColors.accent : AppColors.accentDim,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (tappable) const _Chevron(),
            ],
          ),
        const SizedBox(height: 14),
        Container(height: 1, color: AppColors.separator),
        const SizedBox(height: 10),
        Row(
          key: const Key('nextPhaseSummary'),
          children: [
            Text(
              'Next',
              key: const Key('nextPhaseSummaryLabel'),
              style: AppTextStyles.label(size: 10).copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (next != null) ...[
                    MoonPhaseIcon(
                      key: const Key('nextPhaseSummaryIcon'),
                      elongation: phaseElongation(next.kind) ?? 0,
                      isNorthernHemisphere: state.isNorthernHemisphere,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text('•',
                        style: AppTextStyles.value(size: 11)
                            .copyWith(color: AppColors.textPrimary)),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      next == null
                          ? 'Unavailable'
                          : '${next.kind.label} • ${DateFormat('d MMM', 'en_US').format(next.time.toLocal())}',
                      key: const Key('nextPhaseSummaryValue'),
                      textAlign: TextAlign.right,
                      style: AppTextStyles.value(size: 11).copyWith(
                        color: AppColors.textPrimary,
                      ),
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

/// The next event stays featured, but with a restrained treatment:
/// a soft surface, compact icon and countdown, and no decorative progress bar.
class _FeaturedEventRow extends StatelessWidget {
  final MoonState state;
  final UpcomingLunarEvent event;

  const _FeaturedEventRow({required this.state, required this.event});

  @override
  Widget build(BuildContext context) {
    final detail = switch (event.kind) {
      LunarEventKind.solarEclipse => state.nextSolarEclipse?.typeLabel,
      LunarEventKind.lunarEclipse => state.nextLunarEclipse?.typeLabel,
      _ => null,
    };
    final emphasis = eventEmphasis(event, state.displayTime);
    final emphasisLabel = switch (emphasis) {
      EventEmphasis.imminent => 'WITHIN 24 HOURS',
      EventEmphasis.soon => 'WITHIN A WEEK',
      EventEmphasis.normal => null,
    };

    return Container(
      key: Key('upcomingFeatured_${event.kind.name}'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: .55),
        border: Border.all(
          color: AppColors.accent.withValues(
            alpha: emphasis == EventEmphasis.normal ? .18 : .38,
          ),
        ),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.accentFaint.withValues(alpha: .75),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(child: EventIcon(kind: event.kind, size: 24)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.kind.label,
                  key: const Key('upcomingFeaturedName'),
                  style: AppTextStyles.heading(size: 14),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    formatEventDateTime(event.time),
                    if (detail != null) detail,
                  ].join(' · '),
                  style: AppTextStyles.label(size: 10),
                ),
                if (emphasisLabel != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    emphasisLabel,
                    key: const Key('upcomingEmphasis'),
                    style: AppTextStyles.label(size: 8).copyWith(
                      color: AppColors.accent,
                      letterSpacing: .7,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .29,
            ),
            child: Text(
              formatShortCountdown(event.time.difference(state.displayTime)),
              key: const Key('upcomingFeaturedCountdown'),
              textAlign: TextAlign.right,
              style: AppTextStyles.hero(size: 16).copyWith(
                color: emphasis == EventEmphasis.normal
                    ? AppColors.accentDim
                    : AppColors.accent,
              ),
            ),
          ),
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
