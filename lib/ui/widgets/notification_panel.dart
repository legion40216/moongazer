import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/next_lunar_event.dart';
import '../../providers/event_feed_provider.dart';
import '../../providers/providers.dart';
import '../../providers/tonight_notification_provider.dart';
import '../format.dart';
import '../theme/app_theme.dart';
import 'detail_sheet.dart';
import 'event_icon.dart';
import 'header_icon_button.dart';

/// The bell beside the hemisphere toggle. It carries a red dot while something
/// due in the next five minutes hasn't been looked at.
class NotificationBell extends ConsumerWidget {
  /// Called when an event in the panel is tapped, after the panel closes.
  final ValueChanged<LunarEventKind> onEventTap;
  final VoidCallback onTonightTap;

  const NotificationBell({
    super.key,
    required this.onEventTap,
    required this.onTonightTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unseenEvents = ref.watch(hasUnseenEventProvider);
    final tonight = ref.watch(tonightNotificationProvider);
    final unseen = unseenEvents || tonight.unread;

    return HeaderIconButton(
      icon: Icons.notifications_outlined,
      tooltip: unseen ? 'Notifications, new' : 'Notifications',
      showDot: unseen,
      onPressed: () async {
        final kind = await showNotificationPanel(
          context,
          onTonightTap: onTonightTap,
        );
        if (kind != null && context.mounted) onEventTap(kind);
      },
    );
  }
}

/// Drops the notifications panel from the top of the screen. Completes with the
/// kind of the event that was tapped, or null if the panel was just closed.
Future<LunarEventKind?> showNotificationPanel(
  BuildContext context, {
  required VoidCallback onTonightTap,
}) {
  return showGeneralDialog<LunarEventKind>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close notifications',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (_, __, ___) => NotificationPanel(onTonightTap: onTonightTap),
    transitionBuilder: (_, animation, __, child) => SlideTransition(
      position: Tween(begin: const Offset(0, -1), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
  );
}

/// What is due in the next five minutes, above what has passed. Swipe it up,
/// tap outside it or press the cross to close it.
class NotificationPanel extends ConsumerStatefulWidget {
  final VoidCallback onTonightTap;

  const NotificationPanel({super.key, required this.onTonightTap});

  @override
  ConsumerState<NotificationPanel> createState() => _NotificationPanelState();
}

class _NotificationPanelState extends ConsumerState<NotificationPanel> {
  @override
  void initState() {
    super.initState();
    // Providers can't be changed while the tree is building.
    WidgetsBinding.instance.addPostFrameCallback((_) => _markSeen());
  }

  void _markSeen() {
    if (!mounted) return;
    ref
        .read(seenEventsProvider.notifier)
        .markSeen(ref.read(eventFeedProvider).dueSoon);
  }

  @override
  Widget build(BuildContext context) {
    // Anything that falls due while the panel is open has been seen too.
    ref.listen(eventFeedProvider, (_, __) => Future.microtask(_markSeen));

    final feed = ref.watch(eventFeedProvider);
    final tonight = ref.watch(tonightNotificationProvider);
    final now = ref.watch(realTimeProvider).value ?? DateTime.now();
    final north = ref
        .watch(moonStateProvider.select((s) => s.isNorthernHemisphere));
    final hasLocation = ref.watch(locationProvider).location != null;

    Widget tile(UpcomingLunarEvent event, {required bool due}) => _EventTile(
          event: event,
          now: now,
          due: due,
          isNorthernHemisphere: north,
        );

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: GestureDetector(
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) < -150) {
                Navigator.of(context).pop();
              }
            },
            child: Material(
              key: const Key('notificationPanel'),
              color: AppColors.card,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: AppColors.cardBorder),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 520,
                  maxHeight: MediaQuery.sizeOf(context).height * .75,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 16, right: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('Notifications',
                                style: AppTextStyles.heading(size: 18)),
                          ),
                          IconButton(
                            key: const Key('closeNotifications'),
                            tooltip: 'Close',
                            icon: const Icon(Icons.close,
                                size: 20, color: AppColors.textDim),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (tonight.dismissed) ...[
                              const SheetSectionTitle('Tonight'),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: InkWell(
                                  key: const Key('tonightSummaryNotification'),
                                  borderRadius: BorderRadius.circular(9),
                                  onTap: () {
                                    ref.read(tonightNotificationProvider.notifier).markRead();
                                    Navigator.of(context).pop();
                                    WidgetsBinding.instance.addPostFrameCallback((_) {
                                      widget.onTonightTap();
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentFaint,
                                      border: Border.all(
                                        color: AppColors.accent.withValues(alpha: .5),
                                      ),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.nights_stay_outlined,
                                            size: 20, color: AppColors.accent),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            "Tonight's summary",
                                            style: AppTextStyles.heading(size: 13),
                                          ),
                                        ),
                                        const Icon(Icons.arrow_forward,
                                            size: 16, color: AppColors.accentDim),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SheetSectionTitle('In 5 minutes'),
                            if (feed.dueSoon.isEmpty)
                              const SheetText(
                                  'Nothing due in the next 5 minutes.'),
                            for (final event in feed.dueSoon)
                              tile(event, due: true),
                            const SizedBox(height: 8),
                            const Divider(
                                key: Key('notificationSeparator'), height: 1),
                            const SheetSectionTitle('Past'),
                            if (feed.past.isEmpty)
                              const SheetText('Nothing has passed recently.'),
                            for (final event in feed.past)
                              tile(event, due: false),
                            if (!hasLocation) ...[
                              const SizedBox(height: 4),
                              const SheetText(
                                  'Set a location to include moonrise and '
                                  'moonset.'),
                            ],
                          ],
                        ),
                      ),
                    ),
                    // Drag handle, at the edge the panel is swiped up by.
                    Padding(
                      key: const Key('notificationHandle'),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.textDim.withValues(alpha: .5),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  final UpcomingLunarEvent event;
  final DateTime now;
  final bool due;
  final bool isNorthernHemisphere;

  const _EventTile({
    required this.event,
    required this.now,
    required this.due,
    required this.isNorthernHemisphere,
  });

  @override
  Widget build(BuildContext context) {
    final minutes =
        (event.time.difference(now).inSeconds / Duration.secondsPerMinute)
            .ceil();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: () => Navigator.of(context).pop(event.kind),
            child: Container(
              key: Key('${due ? 'due' : 'past'}_${event.kind.name}'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(
                  color: due
                      ? AppColors.accent.withValues(alpha: .55)
                      : AppColors.cardBorder,
                ),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                children: [
                  EventIcon(
                    kind: event.kind,
                    isNorthernHemisphere: isNorthernHemisphere,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(event.kind.label,
                            style: AppTextStyles.value(size: 12)),
                        const SizedBox(height: 2),
                        Text(formatEventDateTime(event.time),
                            style: AppTextStyles.label(size: 10)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    due
                        ? 'in $minutes min'
                        : formatAgo(now.difference(event.time)),
                    style: AppTextStyles.label(size: 10).copyWith(
                        color: due ? AppColors.accent : AppColors.textDim),
                  ),
                  const Icon(Icons.chevron_right,
                      size: 18, color: AppColors.textDim),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
