import '../astronomy/eclipse_calculator.dart';
import '../astronomy/periapsis_calculator.dart';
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

/// The Sun-Moon angle at a phase, for drawing its moon; null for events that
/// are not a phase.
double? phaseElongation(LunarEventKind kind) => switch (kind) {
      LunarEventKind.newMoon => 0,
      LunarEventKind.firstQuarter => 90,
      LunarEventKind.fullMoon => 180,
      LunarEventKind.lastQuarter => 270,
      _ => null,
    };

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

/// The phase after [nextPhase], for the Upcoming Lunar Phase card's
/// compact "Next" preview. Returns null when the current state does not
/// contain a second future phase.
UpcomingLunarEvent? followingPhase(MoonState state) {
  final phases = [
    if (state.firstQuarter.isAfter(state.displayTime))
      UpcomingLunarEvent(LunarEventKind.firstQuarter, state.firstQuarter),
    if (state.fullMoon.isAfter(state.displayTime))
      UpcomingLunarEvent(LunarEventKind.fullMoon, state.fullMoon),
    if (state.lastQuarter.isAfter(state.displayTime))
      UpcomingLunarEvent(LunarEventKind.lastQuarter, state.lastQuarter),
    if (state.nextNewMoon.isAfter(state.displayTime))
      UpcomingLunarEvent(LunarEventKind.newMoon, state.nextNewMoon),
  ]..sort((a, b) => a.time.compareTo(b.time));

  return phases.length > 1 ? phases[1] : null;
}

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

/// How far a bar should be filled for [event]: 0 when it is a full typical
/// gap away, 1 when it arrives. Each kind uses the usual gap between two of
/// its own, so no earlier occurrence has to be known.
///
/// Moonrise and moonset repeat every lunar day (24 h 50 min), perigee and
/// apogee alternate every 13.8 days, and an eclipse enters the list at
/// [kEclipseLookahead].
double eventProgress(UpcomingLunarEvent event, DateTime from) {
  final horizon = switch (event.kind) {
    LunarEventKind.moonrise ||
    LunarEventKind.moonset =>
      const Duration(hours: 24, minutes: 50),
    LunarEventKind.perigee ||
    LunarEventKind.apogee =>
      const Duration(days: 13, hours: 19),
    LunarEventKind.solarEclipse ||
    LunarEventKind.lunarEclipse =>
      kEclipseLookahead,
    _ => const Duration(days: 7),
  };
  final left = event.time.difference(from);
  final fraction = 1 - left.inSeconds / horizon.inSeconds;
  return fraction.clamp(0.0, 1.0).toDouble();
}

// ─── What just happened ─────────────────────────────────────────────────────

/// How long a moonrise or moonset stays listed after it happens.
const Duration kRecentRiseSetWindow = Duration(hours: 6);

/// How long a phase or an apsis stays listed after it happens.
const Duration kRecentPhaseWindow = Duration(hours: 24);

/// How long an eclipse stays listed after it happens.
const Duration kRecentEclipseWindow = Duration(days: 3);

/// Most rows the "Just passed" card shows.
const int kMaxRecentRows = 2;

/// The latest of [candidates] at or before [now], if it was no longer ago
/// than [window].
UpcomingLunarEvent? _latestWithin(
  DateTime now,
  Duration window,
  Map<LunarEventKind, DateTime?> candidates,
) {
  UpcomingLunarEvent? best;
  for (final entry in candidates.entries) {
    final time = entry.value;
    if (time == null || time.isAfter(now)) continue;
    if (now.difference(time) > window) continue;
    if (best == null || time.isAfter(best.time)) {
      best = UpcomingLunarEvent(entry.key, time);
    }
  }
  return best;
}

/// The moonrise or moonset that just happened.
UpcomingLunarEvent? previousRiseOrSet(MoonState state) => _latestWithin(
      state.displayTime,
      kRecentRiseSetWindow,
      {
        LunarEventKind.moonrise: state.lastMoonrise,
        LunarEventKind.moonset: state.lastMoonset,
      },
    );

/// The perigee or apogee that just happened.
UpcomingLunarEvent? previousApsis(MoonState state) => _latestWithin(
      state.displayTime,
      kRecentPhaseWindow,
      {
        LunarEventKind.perigee:
            PeriapsisCalculator.previousPerigee(state.displayTime),
        LunarEventKind.apogee:
            PeriapsisCalculator.previousApogee(state.displayTime),
      },
    );

/// The eclipse that just happened.
UpcomingLunarEvent? previousEclipse(MoonState state) {
  final eclipse = EclipseCalculator.recent(state.displayTime,
      within: kRecentEclipseWindow);
  if (eclipse == null) return null;
  return UpcomingLunarEvent(
    eclipse.isSolar
        ? LunarEventKind.solarEclipse
        : LunarEventKind.lunarEclipse,
    eclipse.date,
  );
}

/// The phase that just happened. The state holds this lunation's phases, so
/// the latest of them that is not in the future is the one just passed.
UpcomingLunarEvent? previousPhase(MoonState state) => _latestWithin(
      state.displayTime,
      kRecentPhaseWindow,
      {
        LunarEventKind.newMoon: state.lastNewMoon,
        LunarEventKind.firstQuarter: state.firstQuarter,
        LunarEventKind.fullMoon: state.fullMoon,
        LunarEventKind.lastQuarter: state.lastQuarter,
      },
    );

/// Like [UpcomingEventSource], for events that already happened.
typedef RecentEventSource = UpcomingLunarEvent? Function(MoonState state);

const List<RecentEventSource> kRecentEventSources = [
  previousRiseOrSet,
  previousApsis,
  previousEclipse,
  previousPhase,
];

/// What the "Just passed" card lists: the latest event from each source that
/// is still inside its window, newest first, at most [kMaxRecentRows].
List<UpcomingLunarEvent> recentEvents(MoonState state) {
  final events = <UpcomingLunarEvent>[];
  for (final source in kRecentEventSources) {
    final event = source(state);
    if (event != null) events.add(event);
  }
  events.sort((a, b) => b.time.compareTo(a.time));
  return events.take(kMaxRecentRows).toList(growable: false);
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
