import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/event_feed.dart';
import '../core/models/geo_location.dart';
import '../core/models/next_lunar_event.dart';
import 'providers.dart';

/// The events the feed draws from, worked out again only when they go stale:
/// the eclipse and moonrise searches are too slow to repeat every second.
class _EventSchedule {
  DateTime? _anchor;
  GeoLocation? _location;
  List<UpcomingLunarEvent> _events = const [];

  List<UpcomingLunarEvent> at(DateTime now, GeoLocation? location) {
    final anchor = _anchor;
    if (anchor == null ||
        location != _location ||
        now.isBefore(anchor) ||
        now.difference(anchor) > kEventRefreshInterval) {
      _anchor = now;
      _location = location;
      _events = eventsAround(now, location: location);
    }
    return _events;
  }
}

final _eventScheduleProvider = Provider((ref) => _EventSchedule());

/// What is due and what has passed by the device clock. Browsing another date
/// never changes it.
final eventFeedProvider = Provider<EventFeed>((ref) {
  final now = ref.watch(realTimeProvider).value;
  if (now == null) return const EventFeed();
  final location = ref.watch(locationProvider).location;
  return EventFeed.at(
      now, ref.watch(_eventScheduleProvider).at(now, location));
});

/// Due events the person has already had the panel open on.
class SeenEventsNotifier extends StateNotifier<List<UpcomingLunarEvent>> {
  SeenEventsNotifier() : super(const []);

  void markSeen(List<UpcomingLunarEvent> events) {
    final fresh = [
      for (final e in events)
        if (!state.any((s) => isSameEvent(s, e))) e,
    ];
    if (fresh.isNotEmpty) state = [...state, ...fresh];
  }
}

final seenEventsProvider =
    StateNotifierProvider<SeenEventsNotifier, List<UpcomingLunarEvent>>(
  (ref) => SeenEventsNotifier(),
);

/// Whether something is due that hasn't been looked at: the bell's red dot.
final hasUnseenEventProvider = Provider<bool>((ref) {
  final seen = ref.watch(seenEventsProvider);
  return ref
      .watch(eventFeedProvider)
      .dueSoon
      .any((e) => !seen.any((s) => isSameEvent(s, e)));
});
