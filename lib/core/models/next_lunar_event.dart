import 'moon_state.dart';

/// Which upcoming moment an [UpcomingLunarEvent] is.
enum LunarEventKind {
  firstQuarter('First Quarter', '🌓'),
  fullMoon('Full Moon', '🌕'),
  lastQuarter('Last Quarter', '🌗'),
  newMoon('New Moon', '🌑'),
  perigee('Perigee', '🛸'),
  apogee('Apogee', '🛸'),
  moonrise('Moonrise', '🌅'),
  moonset('Moonset', '🌅'),
  solarEclipse('Solar Eclipse', '☀️'),
  lunarEclipse('Lunar Eclipse', '🌘');

  final String label;
  final String emoji;
  const LunarEventKind(this.label, this.emoji);
}

class UpcomingLunarEvent {
  final LunarEventKind kind;
  final DateTime time;

  const UpcomingLunarEvent(this.kind, this.time);
}

/// An event this close to the viewed time is "approaching".
const Duration kApproachingWindow = Duration(hours: 24);

/// The soonest phase, perigee or apogee after the viewed time.
///
/// Nothing is calculated here: the times are the ones [MoonState] already
/// holds for the data cards, so the two always agree.
UpcomingLunarEvent? nextMajorEvent(MoonState state) =>
    _soonestAfter(state.displayTime, {
      LunarEventKind.firstQuarter: state.firstQuarter,
      LunarEventKind.fullMoon: state.fullMoon,
      LunarEventKind.lastQuarter: state.lastQuarter,
      LunarEventKind.newMoon: state.nextNewMoon,
      LunarEventKind.perigee: state.nextPerigee,
      LunarEventKind.apogee: state.nextApogee,
    });

/// The soonest of the four major phases (new, first quarter, full, last
/// quarter) after the viewed time. Perigee and apogee are left out, so a
/// phase card never shows an apsis. Shares [_soonestAfter] with
/// [nextMajorEvent], so both always agree on the underlying times.
UpcomingLunarEvent? nextPhase(MoonState state) =>
    _soonestAfter(state.displayTime, {
      LunarEventKind.firstQuarter: state.firstQuarter,
      LunarEventKind.fullMoon: state.fullMoon,
      LunarEventKind.lastQuarter: state.lastQuarter,
      LunarEventKind.newMoon: state.nextNewMoon,
    });

/// The next moonrise or moonset, whichever comes first. Null without a
/// location, or when neither happens within the search window.
///
/// Kept apart from [nextMajorEvent]: one of these is due every few hours, so
/// in a single list they would almost always hide the phases.
UpcomingLunarEvent? nextRiseOrSet(MoonState state) =>
    _soonestAfter(state.displayTime, {
      LunarEventKind.moonrise: state.nextMoonrise,
      LunarEventKind.moonset: state.nextMoonset,
    });

/// The next perigee or apogee, whichever comes first.
UpcomingLunarEvent? nextApsis(MoonState state) =>
    _soonestAfter(state.displayTime, {
      LunarEventKind.perigee: state.nextPerigee,
      LunarEventKind.apogee: state.nextApogee,
    });

/// How far ahead an eclipse is worth a row of its own.
const Duration kEclipseLookahead = Duration(days: 60);

/// An eclipse this close is called out as "within a week".
const Duration kEclipseSoonWindow = Duration(days: 7);

/// The next solar or lunar eclipse, only when it is within
/// [kEclipseLookahead]; a distant one is not shown at all.
UpcomingLunarEvent? nextEclipse(MoonState state) {
  final soonest = _soonestAfter(state.displayTime, {
    LunarEventKind.solarEclipse: state.nextSolarEclipse?.date,
    LunarEventKind.lunarEclipse: state.nextLunarEclipse?.date,
  });
  if (soonest == null) return null;
  return soonest.time.difference(state.displayTime) > kEclipseLookahead
      ? null
      : soonest;
}

/// Most rows the Upcoming card shows above the phase.
const int kMaxUpcomingRows = 3;

/// Each source returns its own next qualifying event, or null. A new kind of
/// event (a meteor shower, say) is one more entry here.
typedef UpcomingEventSource = UpcomingLunarEvent? Function(MoonState state);

const List<UpcomingEventSource> kUpcomingEventSources = [
  nextRiseOrSet,
  nextApsis,
  nextEclipse,
];

/// What the Upcoming card lists above the phase: one event from each source
/// that has one, soonest first. Phases are not here: the card shows the next
/// phase in its own section.
List<UpcomingLunarEvent> upcomingEvents(MoonState state) {
  final events = <UpcomingLunarEvent>[];
  for (final source in kUpcomingEventSources) {
    final event = source(state);
    if (event != null) events.add(event);
  }
  events.sort((a, b) => a.time.compareTo(b.time));
  return events.take(kMaxUpcomingRows).toList(growable: false);
}

/// How strongly a row is called out.
enum EventEmphasis { normal, soon, imminent }

/// Only eclipses get emphasis, and only as they close in: "soon" within a
/// week, "imminent" within [kApproachingWindow].
EventEmphasis eventEmphasis(UpcomingLunarEvent event, DateTime from) {
  final isEclipse = event.kind == LunarEventKind.solarEclipse ||
      event.kind == LunarEventKind.lunarEclipse;
  if (!isEclipse) return EventEmphasis.normal;
  final left = event.time.difference(from);
  if (left <= kApproachingWindow) return EventEmphasis.imminent;
  if (left <= kEclipseSoonWindow) return EventEmphasis.soon;
  return EventEmphasis.normal;
}

UpcomingLunarEvent? _soonestAfter(
  DateTime from,
  Map<LunarEventKind, DateTime?> candidates,
) {
  UpcomingLunarEvent? soonest;
  for (final entry in candidates.entries) {
    final time = entry.value;
    // The current lunation's phases include ones already past.
    if (time == null || !time.isAfter(from)) continue;
    if (soonest == null || time.isBefore(soonest.time)) {
      soonest = UpcomingLunarEvent(entry.key, time);
    }
  }
  return soonest;
}
