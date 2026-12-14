import '../../services/time_zone_service.dart';
import '../astronomy/eclipse_calculator.dart';
import '../astronomy/moon_calculator.dart';
import '../astronomy/moon_trajectory.dart';
import '../astronomy/periapsis_calculator.dart';
import '../astronomy/sun_times.dart';
import '../models/geo_location.dart';
import '../models/next_lunar_event.dart';

/// A stretch of time, in UTC.
typedef TimeSpan = ({DateTime start, DateTime end});

/// What the Sun does during the night being summarised.
enum NightKind {
  /// An ordinary night, bounded by sunset and sunrise.
  normal,

  /// Polar day: the Sun does not set.
  sunAlwaysUp,

  /// Polar night: the Sun does not rise.
  sunAlwaysDown,
}

/// Everything the Tonight sheet shows for one observer and one night.
///
/// "Tonight" is the night in progress when there is one (so at 3 am it is the
/// night that started the previous evening), otherwise the coming night.
class TonightSummary {
  final NightKind kind;

  /// Sunset to sunrise. On polar days and nights, local noon to local noon.
  final DateTime startUtc;
  final DateTime endUtc;

  /// The calendar date of the evening, in the observer's time zone.
  final DateTime eveningDate;

  /// This summary holds for any viewed time in [validFrom, endUtc).
  final DateTime validFrom;

  /// The Moon's path from [startUtc] to [endUtc].
  final MoonTrajectory moon;

  /// Phase and lit fraction (0–1) in the middle of the night.
  final MoonPhase phase;
  final double illumination;
  final double elongation;

  /// When the sky is fully dark *and* the Moon is down.
  final List<TimeSpan> darkSpans;

  /// False when the Sun never gets 18° below the horizon that night.
  final bool getsFullyDark;

  /// Phases, perigee, apogee and lunar eclipses falling inside the night.
  final List<UpcomingLunarEvent> events;

  /// The lunar eclipse in [events], if any.
  final EclipseEvent? lunarEclipse;

  /// The first principal phase after the night ends.
  final UpcomingLunarEvent nextPhase;

  const TonightSummary({
    required this.kind,
    required this.startUtc,
    required this.endUtc,
    required this.eveningDate,
    required this.validFrom,
    required this.moon,
    required this.phase,
    required this.illumination,
    required this.elongation,
    required this.darkSpans,
    required this.getsFullyDark,
    required this.events,
    required this.lunarEclipse,
    required this.nextPhase,
  });

  bool covers(DateTime utc) =>
      !utc.isBefore(validFrom) && utc.isBefore(endUtc);

  /// The highest point of the Moon during the night, or null if it never
  /// comes above the horizon.
  MoonSkySample? get moonPeak {
    MoonSkySample? best;
    for (final s in moon.samples) {
      if (s.isUp && (best == null || s.altitudeDeg > best.altitudeDeg)) {
        best = s;
      }
    }
    return best;
  }

  /// Share of the night (0–1) the Moon spends above the horizon.
  double get moonUpShare =>
      moon.samples.where((s) => s.isUp).length / moon.samples.length;

  factory TonightSummary.compute(DateTime now, GeoLocation location) {
    final utc = now.toUtc();
    final lat = location.latitude;
    final lon = location.longitude;
    const day = Duration(hours: 24);

    DateTime? sun(DateTime from, DateTime to,
            {required bool rising, double alt = SunTimes.horizon}) =>
        SunTimes.crossing(from, to, lat, lon,
            altitudeDeg: alt, rising: rising);

    // Nights are counted from one local noon to the next.
    var noon = TimeZoneService.localDayBounds(utc, location.timeZoneName)
        .startUtc
        .add(const Duration(hours: 12));
    if (utc.isBefore(noon)) noon = noon.subtract(day);
    var validFrom = noon;

    var sunset = sun(noon, noon.add(day), rising: false);
    var sunrise = sun(sunset ?? noon, noon.add(day), rising: true);

    // Last night is over: move on to the coming one.
    if (sunrise != null && !utc.isBefore(sunrise)) {
      validFrom = sunrise;
      noon = noon.add(day);
      sunset = sun(noon, noon.add(day), rising: false);
      sunrise = sun(sunset ?? noon, noon.add(day), rising: true);
    }

    final kind = sunset != null || sunrise != null
        ? NightKind.normal
        : SunTimes.altitude(noon.add(const Duration(hours: 12)), lat, lon) >
                SunTimes.horizon
            ? NightKind.sunAlwaysUp
            : NightKind.sunAlwaysDown;
    final start = sunset ?? noon;
    final end = sunrise ?? noon.add(day);

    final moon = MoonTrajectory.compute(
      startUtc: start,
      endUtc: end,
      latitude: lat,
      longitude: lon,
      step: const Duration(minutes: 10),
    );

    // Full darkness, then cut out the time the Moon is up.
    final dusk = SunTimes.altitude(start, lat, lon) < SunTimes.fullDarkness
        ? start
        : sun(start, end, rising: false, alt: SunTimes.fullDarkness);
    final dawn = dusk == null
        ? null
        : sun(dusk, end, rising: true, alt: SunTimes.fullDarkness) ?? end;
    final dark = <TimeSpan>[];
    if (dusk != null && dawn != null) {
      final changes = [...moon.rises, ...moon.sets]..sort();
      var from = dusk;
      var up = moon.at(dusk).isUp;
      for (final t in changes) {
        if (!t.isAfter(dusk) || !t.isBefore(dawn)) continue;
        if (!up) dark.add((start: from, end: t));
        from = t;
        up = !up;
      }
      if (!up) dark.add((start: from, end: dawn));
    }

    final middle = start.add(end.difference(start) ~/ 2);
    final position = MoonCalculator.calculate(middle);

    bool tonight(DateTime t) => !t.isBefore(start) && t.isBefore(end);

    // Search from the start of the night, so that something which happened
    // earlier this evening is still listed.
    final lunation = MoonCalculator.lunation(start);
    final phases = [
      UpcomingLunarEvent(LunarEventKind.newMoon, lunation.lastNewMoon),
      UpcomingLunarEvent(LunarEventKind.firstQuarter, lunation.firstQuarter),
      UpcomingLunarEvent(LunarEventKind.fullMoon, lunation.fullMoon),
      UpcomingLunarEvent(LunarEventKind.lastQuarter, lunation.lastQuarter),
      UpcomingLunarEvent(LunarEventKind.newMoon, lunation.nextNewMoon),
    ];
    final perigee = PeriapsisCalculator.nextPerigee(start);
    final apogee = PeriapsisCalculator.nextApogee(start);
    final eclipse = EclipseCalculator.nextLunarEclipse(start);
    final eclipseTonight =
        eclipse != null && tonight(eclipse.date) ? eclipse : null;

    final events = [
      ...phases.where((e) => tonight(e.time)),
      if (tonight(perigee))
        UpcomingLunarEvent(LunarEventKind.perigee, perigee),
      if (tonight(apogee)) UpcomingLunarEvent(LunarEventKind.apogee, apogee),
      if (eclipseTonight != null)
        UpcomingLunarEvent(LunarEventKind.lunarEclipse, eclipseTonight.date),
    ]..sort((a, b) => a.time.compareTo(b.time));

    // The lunation above can end before the night does.
    final following = MoonCalculator.lunation(end);
    final nextPhase = [
      UpcomingLunarEvent(LunarEventKind.firstQuarter, following.firstQuarter),
      UpcomingLunarEvent(LunarEventKind.fullMoon, following.fullMoon),
      UpcomingLunarEvent(LunarEventKind.lastQuarter, following.lastQuarter),
      UpcomingLunarEvent(LunarEventKind.newMoon, following.nextNewMoon),
    ].firstWhere((e) => !e.time.isBefore(end));

    return TonightSummary(
      kind: kind,
      startUtc: start,
      endUtc: end,
      eveningDate: TimeZoneService.toZone(noon, location.timeZoneName),
      validFrom: validFrom,
      moon: moon,
      phase: position.phase,
      illumination: position.illumination,
      elongation: position.elongation,
      darkSpans: List.unmodifiable(dark),
      getsFullyDark: dusk != null,
      events: List.unmodifiable(events),
      lunarEclipse: eclipseTonight,
      nextPhase: nextPhase,
    );
  }
}
