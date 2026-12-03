import 'package:intl/intl.dart';

import '../astronomy/eclipse_calculator.dart';
import '../astronomy/julian_date.dart';
import '../astronomy/moon_calculator.dart';
import '../astronomy/rise_set_calculator.dart';
import '../models/geo_location.dart';
import 'reminder_models.dart';

/// Converts a UTC instant to the user's local wall-clock time. Injectable so
/// tests are independent of the machine's time zone.
typedef LocalConverter = DateTime Function(DateTime utc);

/// Decides *what* to notify about and *when*. Pure Dart: no plugins, no
/// platform calls, fully unit-testable.
///
/// Rules:
///  • New / full moons: next 120 days. Eclipses: next 400 days.
///  • Delivery = event time minus the chosen lead, but never during quiet
///    hours (22:00–07:00 local). A reminder that would land then is moved
///    earlier, to 21:00 the previous evening, so it is always before the event.
///  • Lunar eclipses: penumbral ones are skipped (barely visible). When a
///    location is set, eclipses whose greatest phase happens with the Moon
///    below the horizon are skipped too.
///  • Solar eclipses are announced as global events: visibility depends on
///    where you are and the path isn't computed here, and the text says so.
///  • A new/full moon reminder is dropped when an eclipse reminder for the
///    same event is being scheduled, so you get one notification, not two.
class NotificationPlanner {
  NotificationPlanner._();

  static const Duration phaseHorizon = Duration(days: 120);
  static const Duration eclipseHorizon = Duration(days: 400);

  /// Well under iOS's 64-pending cap and Android OEM alarm limits.
  static const int maxNotifications = 40;

  static const int _quietStartHour = 22;
  static const int _quietEndHour = 7;
  static const int _eveningHour = 21;

  /// When a reminder for [eventUtc] should be shown, honouring quiet hours.
  static DateTime deliveryTime(
    DateTime eventUtc,
    Duration lead,
    LocalConverter toLocal,
  ) {
    var t = eventUtc.subtract(lead);
    final local = toLocal(t);
    final minutes = local.hour * 60 + local.minute;
    if (minutes >= _quietStartHour * 60) {
      // Late evening → back to 21:00 the same evening.
      t = t.subtract(Duration(minutes: minutes - _eveningHour * 60));
    } else if (minutes < _quietEndHour * 60) {
      // Small hours → back to 21:00 the previous evening.
      t = t.subtract(Duration(minutes: minutes + (24 - _eveningHour) * 60));
    }
    return t;
  }

  static List<PlannedNotification> plan({
    required DateTime nowUtc,
    required ReminderPrefs prefs,
    GeoLocation? location,
    LocalConverter? toLocal,
  }) {
    if (!prefs.anyEnabled) return const [];

    final local = toLocal ?? ((DateTime d) => d.toLocal());
    final now = nowUtc.toUtc();
    final lead = prefs.lead.duration;
    // Start a little in the past: the phase search skips events within ~2.4 h
    // of its start time, and a 1-hour reminder can still be pending for an
    // event only 90 minutes away.
    final searchFrom = now.subtract(const Duration(hours: 3));

    final drafts = <_Draft>[];

    void add(ReminderKind kind, DateTime event, String title,
        String Function(String at) body) {
      final due = deliveryTime(event, lead, local);
      if (!due.isAfter(now.add(const Duration(minutes: 1)))) return;
      drafts.add(_Draft(
        kind: kind,
        eventUtc: event,
        whenUtc: due,
        title: title,
        body: body(_whenText(event, due, local)),
      ));
    }

    // ── Eclipses first, so plain phase reminders can defer to them ────────
    final eclipseTimes = <DateTime>[];

    if (prefs.solarEclipse) {
      for (final e in _eclipses(searchFrom, now.add(eclipseHorizon),
          solar: true)) {
        final before = drafts.length;
        add(
          ReminderKind.solarEclipse,
          e.date,
          '☀️ ${e.typeLabel} solar eclipse',
          (at) => 'Greatest eclipse $at. Only visible from part of the '
              'world — check where it can be seen.',
        );
        if (drafts.length > before) eclipseTimes.add(e.date);
      }
    }

    if (prefs.lunarEclipse) {
      for (final e in _eclipses(searchFrom, now.add(eclipseHorizon),
          solar: false)) {
        if (e.type == EclipseType.penumbral) continue;
        if (location != null) {
          final jd = JulianDate.fromDateTime(e.date);
          final margin = RiseSetCalculator.horizonMargin(
              jd, location.latitude, location.longitude);
          if (margin <= 0) continue; // Moon is below the horizon for you
        }
        final before = drafts.length;
        add(
          ReminderKind.lunarEclipse,
          e.date,
          '🌕 ${e.typeLabel} lunar eclipse',
          (at) => location != null
              ? 'Greatest eclipse $at. The Moon is above your horizon.'
              : 'Greatest eclipse $at. Visible wherever the Moon is up.',
        );
        if (drafts.length > before) eclipseTimes.add(e.date);
      }
    }

    bool nearScheduledEclipse(DateTime t) => eclipseTimes
        .any((e) => e.difference(t).abs() < const Duration(hours: 24));

    // ── New / full moon ───────────────────────────────────────────────────
    if (prefs.fullMoon) {
      for (final t in _phases(searchFrom, now.add(phaseHorizon),
          PhaseEventType.fullMoon)) {
        if (nearScheduledEclipse(t)) continue;
        add(ReminderKind.fullMoon, t, '🌕 Full moon',
            (at) => 'The Moon is full $at.');
      }
    }
    if (prefs.newMoon) {
      for (final t in _phases(searchFrom, now.add(phaseHorizon),
          PhaseEventType.newMoon)) {
        if (nearScheduledEclipse(t)) continue;
        add(ReminderKind.newMoon, t, '🌑 New moon',
            (at) => 'New moon $at — the darkest skies of the month.');
      }
    }

    drafts.sort((a, b) => a.whenUtc.compareTo(b.whenUtc));
    final kept = drafts.take(maxNotifications).toList();
    return [
      for (int i = 0; i < kept.length; i++)
        PlannedNotification(
          id: i + 1,
          whenUtc: kept[i].whenUtc,
          eventUtc: kept[i].eventUtc,
          title: kept[i].title,
          body: kept[i].body,
          kind: kept[i].kind,
        ),
    ];
  }

  // ─── Event enumeration ────────────────────────────────────────────────────

  static Iterable<DateTime> _phases(
      DateTime from, DateTime until, PhaseEventType type) sync* {
    var cursor = from;
    for (int i = 0; i < 12; i++) {
      final t = MoonCalculator.nextPhaseEvent(cursor, type);
      if (t.isAfter(until)) return;
      yield t;
      cursor = t.add(const Duration(days: 1));
    }
  }

  static Iterable<EclipseEvent> _eclipses(DateTime from, DateTime until,
      {required bool solar}) sync* {
    var cursor = from;
    for (int i = 0; i < 12; i++) {
      final e = solar
          ? EclipseCalculator.nextSolarEclipse(cursor)
          : EclipseCalculator.nextLunarEclipse(cursor);
      if (e == null || e.date.isAfter(until)) return;
      yield e;
      cursor = e.date.add(const Duration(days: 10));
    }
  }

  // ─── Text ─────────────────────────────────────────────────────────────────

  /// "today at 21:44 PKT", "tomorrow at 05:10", or "12 Mar at 21:44",
  /// relative to the day the reminder is delivered.
  static String _whenText(
      DateTime eventUtc, DateTime deliveryUtc, LocalConverter toLocal) {
    final ev = toLocal(eventUtc);
    final dl = toLocal(deliveryUtc);
    final days = DateTime.utc(ev.year, ev.month, ev.day)
        .difference(DateTime.utc(dl.year, dl.month, dl.day))
        .inDays;
    final day = days == 0
        ? 'today'
        : days == 1
            ? 'tomorrow'
            : DateFormat('d MMM').format(ev);
    // A real local DateTime knows its zone abbreviation; the UTC-kind values
    // used in tests do not, so the label is simply omitted there.
    final zone = ev.isUtc ? '' : ' ${ev.timeZoneName}';
    return '$day at ${DateFormat('HH:mm').format(ev)}$zone';
  }
}

class _Draft {
  final ReminderKind kind;
  final DateTime eventUtc;
  final DateTime whenUtc;
  final String title;
  final String body;

  const _Draft({
    required this.kind,
    required this.eventUtc,
    required this.whenUtc,
    required this.title,
    required this.body,
  });
}
