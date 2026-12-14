import '../astronomy/eclipse_calculator.dart';
import '../astronomy/moon_calculator.dart';
import '../astronomy/periapsis_calculator.dart';
import '../astronomy/rise_set_calculator.dart';
import 'geo_location.dart';
import 'next_lunar_event.dart';

/// How close an event must be to be announced.
const Duration kDueSoonWindow = Duration(minutes: 5);

/// How long the events worked out by [eventsAround] stay good for.
const Duration kEventRefreshInterval = Duration(minutes: 30);

/// Every event that could belong in the notifications panel from [anchor] until
/// [kEventRefreshInterval] later: what happened lately, and the next of each
/// kind. Moonrise and moonset need a [location].
List<UpcomingLunarEvent> eventsAround(DateTime anchor, {GeoLocation? location}) {
  final lunation = MoonCalculator.lunation(anchor);
  final recentEclipse =
      EclipseCalculator.recent(anchor, within: kRecentEclipseWindow);
  final riseSet = location == null
      ? null
      : RiseSetCalculator.withRecent(
          anchor.toUtc(),
          location.latitude,
          location.longitude,
          lookBack: kRecentRiseSetWindow,
        );

  final candidates = <(LunarEventKind, DateTime?)>[
    (LunarEventKind.newMoon, lunation.lastNewMoon),
    (LunarEventKind.firstQuarter, lunation.firstQuarter),
    (LunarEventKind.fullMoon, lunation.fullMoon),
    (LunarEventKind.lastQuarter, lunation.lastQuarter),
    (LunarEventKind.newMoon, lunation.nextNewMoon),
    (LunarEventKind.perigee, PeriapsisCalculator.previousPerigee(anchor)),
    (LunarEventKind.perigee, PeriapsisCalculator.nextPerigee(anchor)),
    (LunarEventKind.apogee, PeriapsisCalculator.previousApogee(anchor)),
    (LunarEventKind.apogee, PeriapsisCalculator.nextApogee(anchor)),
    if (recentEclipse != null)
      (
        recentEclipse.isSolar
            ? LunarEventKind.solarEclipse
            : LunarEventKind.lunarEclipse,
        recentEclipse.date,
      ),
    (
      LunarEventKind.solarEclipse,
      EclipseCalculator.nextSolarEclipse(anchor)?.date
    ),
    (
      LunarEventKind.lunarEclipse,
      EclipseCalculator.nextLunarEclipse(anchor)?.date
    ),
    (LunarEventKind.moonrise, riseSet?.lastRise),
    (LunarEventKind.moonset, riseSet?.lastSet),
    (LunarEventKind.moonrise, riseSet?.nextRise),
    (LunarEventKind.moonset, riseSet?.nextSet),
  ];

  return [
    for (final (kind, time) in candidates)
      if (time != null) UpcomingLunarEvent(kind, time),
  ];
}

/// How long an event stays in the past list.
Duration pastWindow(LunarEventKind kind) => switch (kind) {
      LunarEventKind.moonrise ||
      LunarEventKind.moonset =>
        kRecentRiseSetWindow,
      LunarEventKind.solarEclipse ||
      LunarEventKind.lunarEclipse =>
        kRecentEclipseWindow,
      _ => kRecentPhaseWindow,
    };

/// Whether two calculations found the same event. Times worked out from
/// different starting points can differ very slightly.
bool isSameEvent(UpcomingLunarEvent a, UpcomingLunarEvent b) =>
    a.kind == b.kind &&
    a.time.difference(b.time).abs() < const Duration(minutes: 30);

/// What the notifications panel shows at one moment.
class EventFeed {
  /// Due within [kDueSoonWindow], soonest first.
  final List<UpcomingLunarEvent> dueSoon;

  /// Already happened and still inside [pastWindow], newest first.
  final List<UpcomingLunarEvent> past;

  const EventFeed({this.dueSoon = const [], this.past = const []});

  factory EventFeed.at(DateTime now, Iterable<UpcomingLunarEvent> events) {
    final dueSoon = <UpcomingLunarEvent>[];
    final past = <UpcomingLunarEvent>[];
    for (final event in events) {
      if (event.time.isAfter(now)) {
        if (event.time.difference(now) <= kDueSoonWindow) dueSoon.add(event);
      } else if (now.difference(event.time) <= pastWindow(event.kind)) {
        past.add(event);
      }
    }
    dueSoon.sort((a, b) => a.time.compareTo(b.time));
    past.sort((a, b) => b.time.compareTo(a.time));
    return EventFeed(dueSoon: dueSoon, past: past);
  }
}
