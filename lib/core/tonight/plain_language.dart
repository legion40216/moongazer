/// Beginner wording for the Tonight sheet. Written for someone who has never
/// read anything else in the app: every astronomy term is explained.
library;

import '../astronomy/eclipse_calculator.dart';
import '../astronomy/moon_calculator.dart';
import '../models/next_lunar_event.dart';
import 'tonight_summary.dart';

/// What the phase name means.
String phaseExplanation(MoonPhase phase) => switch (phase) {
      MoonPhase.newMoon =>
        'New Moon: the Moon is roughly between us and the Sun, so its lit '
            'side faces away. You will hardly see it, if at all.',
      MoonPhase.waxingCrescent =>
        'Waxing means getting bigger. A crescent is a thin, curved slice of '
            'light.',
      MoonPhase.firstQuarter =>
        'You see half the face lit. It is called a "quarter" because the Moon '
            'is a quarter of the way through its monthly cycle.',
      MoonPhase.waxingGibbous =>
        'Waxing means getting bigger. Gibbous means more than half lit, but '
            'not full yet.',
      MoonPhase.fullMoon =>
        'Full Moon: the whole face you see is lit by the Sun.',
      MoonPhase.waningGibbous =>
        'Waning means getting smaller. Gibbous means more than half lit.',
      MoonPhase.lastQuarter =>
        'You see half the face lit. The Moon is three quarters of the way '
            'through its monthly cycle.',
      MoonPhase.waningCrescent =>
        'Waning means getting smaller. A crescent is a thin, curved slice of '
            'light.',
    };

String _moonNickname(double illumination) {
  if (illumination >= 0.95) return 'A full, bright Moon';
  if (illumination >= 0.6) return 'A bright Moon';
  if (illumination >= 0.4) return 'A half-lit Moon';
  return 'A thin Moon';
}

/// The one-line answer to "what will I get tonight?". [clock] formats an
/// instant as local time. The sheet is offline and knows nothing about the
/// weather, so nothing here promises that the Moon will be seen.
String tonightHeadline(TonightSummary s, String Function(DateTime) clock) {
  if (s.kind == NightKind.sunAlwaysUp) {
    return 'The Sun does not set tonight, so the sky stays light.';
  }
  if (s.moonUpShare == 0) {
    return 'No Moon in the sky tonight.';
  }
  if (s.illumination < 0.03) {
    return 'The Moon is practically invisible tonight.';
  }
  final moon = _moonNickname(s.illumination);
  if (s.moonUpShare >= 0.9) return '$moon is up almost all night.';

  final upAtStart = s.moon.samples.first.isUp;
  final upAtEnd = s.moon.samples.last.isUp;
  if (upAtStart && !upAtEnd && s.moon.hasSet) {
    return '$moon. Look early: it goes down at ${clock(s.moon.sets.first)}.';
  }
  if (!upAtStart && upAtEnd && s.moon.hasRise) {
    return '$moon. Look late: it comes up at ${clock(s.moon.rises.first)}.';
  }
  return '$moon is up for part of the night.';
}

/// How high [altitudeDeg] is, in everyday words.
String heightInWords(double altitudeDeg) {
  if (altitudeDeg < 15) return 'low, near the horizon';
  if (altitudeDeg < 40) return 'fairly low';
  if (altitudeDeg < 65) return 'high up';
  return 'almost overhead';
}

/// What an event is and whether there is anything to look at.
String eventExplanation(TonightSummary s, UpcomingLunarEvent event) {
  switch (event.kind) {
    case LunarEventKind.newMoon:
      return 'The Moon starts a new monthly cycle. Nothing to see.';
    case LunarEventKind.firstQuarter:
      return 'The exact moment of the half Moon in its growing half of the '
          'month.';
    case LunarEventKind.fullMoon:
      return 'The exact moment the Moon is fullest.';
    case LunarEventKind.lastQuarter:
      return 'The exact moment of the half Moon in its shrinking half of the '
          'month.';
    case LunarEventKind.perigee:
      return 'Perigee: the Moon is at its closest to Earth this orbit. It '
          'looks very slightly bigger.';
    case LunarEventKind.apogee:
      return 'Apogee: the Moon is at its farthest from Earth this orbit. It '
          'looks very slightly smaller.';
    case LunarEventKind.lunarEclipse:
      final what = switch (s.lunarEclipse?.type) {
        EclipseType.total =>
          "The Moon passes fully into Earth's shadow and can turn reddish.",
        EclipseType.partial => "Earth's shadow covers part of the Moon.",
        _ => "A faint shading from Earth's outer shadow, easy to miss.",
      };
      return s.moon.at(event.time).isUp
          ? '$what The Moon is above your horizon then.'
          : '$what The Moon is below your horizon then, so you cannot see it.';
    case LunarEventKind.moonrise:
    case LunarEventKind.moonset:
    case LunarEventKind.solarEclipse:
      return ''; // never listed as a tonight event
  }
}
