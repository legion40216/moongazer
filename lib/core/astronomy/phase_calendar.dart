import 'moon_calculator.dart';

/// One day of the monthly phase calendar.
class CalendarDay {
  /// The calendar date (a local date; the time of day is not meaningful).
  final DateTime date;

  /// Illuminated fraction of the disc, 0.0–1.0.
  final double illumination;

  /// True elongation in degrees (0 = new, 90 = first quarter, 180 = full,
  /// 270 = last quarter). Drives the drawn shape and the waxing/waning side.
  final double elongation;

  final MoonPhase phase;

  /// Set when the new, quarter or full moon happens on this (local) day.
  final PhaseEventType? event;

  /// The exact moment of [event], in local time.
  final DateTime? eventTime;

  const CalendarDay({
    required this.date,
    required this.illumination,
    required this.elongation,
    required this.phase,
    this.event,
    this.eventTime,
  });
}

/// Phase of the Moon for every day of a month, plus the days on which the four
/// principal phases happen. A pure function of the calendar month and the
/// phone's time zone; the astronomy comes from [MoonCalculator].
class PhaseCalendar {
  PhaseCalendar._();

  /// The days of [month] (1–12) of [year], in order.
  ///
  /// Each ordinary day shows the Moon at local noon. A day that holds a new,
  /// quarter or full moon shows the Moon at that exact moment instead, so the
  /// picture agrees with the label.
  static List<CalendarDay> month(int year, int month) {
    final events = _eventsIn(year, month);
    final lastDay = DateTime(year, month + 1, 0).day;

    return [
      for (var d = 1; d <= lastDay; d++)
        _day(DateTime(year, month, d), events[d]),
    ];
  }

  static CalendarDay _day(DateTime date, _Event? event) {
    final at = event?.local ?? DateTime(date.year, date.month, date.day, 12);
    final pos = MoonCalculator.calculate(at);
    return CalendarDay(
      date: date,
      illumination: pos.illumination,
      elongation: pos.elongation,
      phase: pos.phase,
      event: event?.type,
      eventTime: event?.local,
    );
  }

  /// Principal phases that fall on a local day of the month, keyed by day.
  static Map<int, _Event> _eventsIn(int year, int month) {
    final first = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);
    final found = <int, _Event>{};

    for (final type in PhaseEventType.values) {
      // Start a little early: nextPhaseEvent skips events within a couple of
      // hours of its argument, and local time can shift an event across
      // midnight.
      var t = first.subtract(const Duration(days: 2));
      for (var i = 0; i < 6; i++) {
        final utc = MoonCalculator.nextPhaseEvent(t, type);
        final local = utc.toLocal();
        if (!local.isBefore(end)) break;
        if (!local.isBefore(first)) {
          found[local.day] = _Event(type, local);
        }
        t = utc;
      }
    }
    return found;
  }
}

class _Event {
  final PhaseEventType type;
  final DateTime local;
  const _Event(this.type, this.local);
}
