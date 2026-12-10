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

/// The next two future non-phase events, ordered by occurrence.
/// Lunar phases and location-dependent rise/set events deliberately stay out
/// of this list; an eclipse may share a date with a phase and remains distinct.
List<UpcomingLunarEvent> upcomingNonPhaseEvents(MoonState state) {
  final candidates = <LunarEventKind, DateTime?>{
    LunarEventKind.perigee: state.nextPerigee,
    LunarEventKind.apogee: state.nextApogee,
    LunarEventKind.solarEclipse: state.nextSolarEclipse?.date,
    LunarEventKind.lunarEclipse: state.nextLunarEclipse?.date,
  };

  final events = candidates.entries
      .where((entry) =>
          entry.value != null && entry.value!.isAfter(state.displayTime))
      .map((entry) => UpcomingLunarEvent(entry.key, entry.value!))
      .toList()
    ..sort((a, b) => a.time.compareTo(b.time));

  return events.take(2).toList(growable: false);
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
