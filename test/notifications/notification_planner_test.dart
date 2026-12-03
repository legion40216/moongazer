// Reminder planning, validated against an independent ephemeris.
//
// Every expected delivery time below was produced by a separate Python
// implementation of the same scheduling rules, fed by Astronomy Engine's
// event times — not by the Dart code under test.

import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/models/geo_location.dart';
import 'package:moongazer/core/notifications/notification_planner.dart';
import 'package:moongazer/core/notifications/reminder_models.dart';

class _Exp {
  final ReminderKind kind;
  final DateTime when;
  final String title;
  const _Exp(this.kind, this.when, this.title);
}

/// A fixed "device time zone" of UTC+5 (e.g. Pakistan), independent of the
/// machine running the tests. Returns a UTC-kind value, so the planner omits
/// the zone abbreviation from message text.
DateTime plus5(DateTime utc) => utc.add(const Duration(hours: 5));

const karachi = GeoLocation(
    latitude: 24.8607,
    longitude: 67.0011,
    name: 'Karachi',
    timeZoneName: 'Asia/Karachi',
    source: LocationSource.manual);
const newYork = GeoLocation(
    latitude: 40.7128,
    longitude: -74.0060,
    name: 'New York',
    timeZoneName: 'America/New_York',
    source: LocationSource.manual);

final _dec3 = DateTime.utc(2026, 12, 3);
final _dec2027 = DateTime.utc(2027, 12, 1);

List<PlannedNotification> _plan(
  DateTime now, {
  bool full = false,
  bool newMoon = false,
  bool solar = false,
  bool lunar = false,
  ReminderLead lead = ReminderLead.threeHours,
  GeoLocation? location,
}) =>
    NotificationPlanner.plan(
      nowUtc: now,
      prefs: ReminderPrefs(
        fullMoon: full,
        newMoon: newMoon,
        solarEclipse: solar,
        lunarEclipse: lunar,
        lead: lead,
        loaded: true,
      ),
      location: location,
      toLocal: plus5,
    );

void _expectPlan(List<PlannedNotification> actual, List<_Exp> expected) {
  final got = actual.map((n) => '${n.kind.name}@${n.whenUtc.toIso8601String()}').toList();
  expect(actual.length, equals(expected.length), reason: 'got $got');
  for (int i = 0; i < expected.length; i++) {
    final a = actual[i];
    final e = expected[i];
    expect(a.kind, equals(e.kind), reason: 'item $i: got $got');
    final diff = a.whenUtc.difference(e.when).abs();
    expect(diff <= const Duration(minutes: 3), isTrue,
        reason: 'item $i expected ${e.when}, got ${a.whenUtc} (off ${diff.inSeconds}s)');
    expect(a.title.contains(e.title), isTrue,
        reason: 'item $i title "${a.title}" should contain "${e.title}"');
  }
}

void main() {
  // Expected plans (generated independently):
  final s1Phases3h = <_Exp>[
        _Exp(ReminderKind.newMoon, DateTime.utc(2026, 12, 8, 16, 0, 31), 'New moon'),
        _Exp(ReminderKind.fullMoon, DateTime.utc(2026, 12, 23, 16, 0, 45), 'Full moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 1, 7, 16, 0, 5), 'New moon'),
        _Exp(ReminderKind.fullMoon, DateTime.utc(2027, 1, 22, 9, 17, 50), 'Full moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 2, 6, 12, 56, 47), 'New moon'),
        _Exp(ReminderKind.fullMoon, DateTime.utc(2027, 2, 20, 16, 0, 7), 'Full moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 3, 8, 6, 30, 7), 'New moon'),
        _Exp(ReminderKind.fullMoon, DateTime.utc(2027, 3, 22, 7, 44, 19), 'Full moon'),
      ];
  final s2Phases1h = <_Exp>[
        _Exp(ReminderKind.newMoon, DateTime.utc(2026, 12, 8, 16, 0, 31), 'New moon'),
        _Exp(ReminderKind.fullMoon, DateTime.utc(2026, 12, 23, 16, 0, 45), 'Full moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 1, 7, 16, 0, 5), 'New moon'),
        _Exp(ReminderKind.fullMoon, DateTime.utc(2027, 1, 22, 11, 17, 50), 'Full moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 2, 6, 14, 56, 47), 'New moon'),
        _Exp(ReminderKind.fullMoon, DateTime.utc(2027, 2, 20, 16, 0, 7), 'Full moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 3, 8, 8, 30, 7), 'New moon'),
        _Exp(ReminderKind.fullMoon, DateTime.utc(2027, 3, 22, 9, 44, 19), 'Full moon'),
      ];
  final s3Solar1d = <_Exp>[
        _Exp(ReminderKind.solarEclipse, DateTime.utc(2027, 2, 5, 15, 59, 32), 'Annular solar eclipse'),
        _Exp(ReminderKind.solarEclipse, DateTime.utc(2027, 8, 1, 10, 6, 34), 'Total solar eclipse'),
      ];
  final s4NewPlusSolar1d = <_Exp>[
        _Exp(ReminderKind.newMoon, DateTime.utc(2026, 12, 7, 16, 0, 31), 'New moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 1, 6, 16, 0, 5), 'New moon'),
        _Exp(ReminderKind.solarEclipse, DateTime.utc(2027, 2, 5, 15, 59, 32), 'Annular solar eclipse'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 3, 7, 9, 30, 7), 'New moon'),
        _Exp(ReminderKind.solarEclipse, DateTime.utc(2027, 8, 1, 10, 6, 34), 'Total solar eclipse'),
      ];
  final s4bNewOnly1d = <_Exp>[
        _Exp(ReminderKind.newMoon, DateTime.utc(2026, 12, 7, 16, 0, 31), 'New moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 1, 6, 16, 0, 5), 'New moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 2, 5, 15, 56, 47), 'New moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 3, 7, 9, 30, 7), 'New moon'),
      ];
  final s5LunarAllPenumbral = <_Exp>[];
  final s6LunarNoloc = <_Exp>[
        _Exp(ReminderKind.lunarEclipse, DateTime.utc(2028, 1, 11, 4, 13, 0), 'Partial lunar eclipse'),
        _Exp(ReminderKind.lunarEclipse, DateTime.utc(2028, 7, 5, 16, 0, 38), 'Partial lunar eclipse'),
        _Exp(ReminderKind.lunarEclipse, DateTime.utc(2028, 12, 30, 16, 51, 54), 'Total lunar eclipse'),
      ];
  final s7LunarKarachi = <_Exp>[
        _Exp(ReminderKind.lunarEclipse, DateTime.utc(2028, 7, 5, 16, 0, 38), 'Partial lunar eclipse'),
        _Exp(ReminderKind.lunarEclipse, DateTime.utc(2028, 12, 30, 16, 51, 54), 'Total lunar eclipse'),
      ];
  final s8LunarNewyork = <_Exp>[
        _Exp(ReminderKind.lunarEclipse, DateTime.utc(2028, 1, 11, 4, 13, 0), 'Partial lunar eclipse'),
      ];
  final s11PastSkipped = <_Exp>[
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 1, 7, 16, 0, 5), 'New moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 2, 6, 12, 56, 47), 'New moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 3, 8, 6, 30, 7), 'New moon'),
        _Exp(ReminderKind.newMoon, DateTime.utc(2027, 4, 6, 16, 0, 45), 'New moon'),
      ];

  group('Delivery time and quiet hours', () {
    DateTime d(int h, int m, {int day = 10}) => DateTime.utc(2026, 12, day, h, m);
    DateTime local(DateTime utc) => plus5(utc);

    test('daytime/evening events keep their lead exactly', () {
      // 21:44 local (= 16:44Z), 3 h lead -> 18:44 local
      final t = NotificationPlanner.deliveryTime(
          d(16, 44), const Duration(hours: 3), local);
      expect(t, equals(d(13, 44)));
    });

    test('a lead landing in the small hours moves to 21:00 the evening before', () {
      // event 03:00 local (= 22:00Z previous day), 1 h lead -> 02:00 local
      // -> moved to 21:00 local of the previous evening (= 16:00Z)
      final event = DateTime.utc(2026, 12, 9, 22, 0);
      final t = NotificationPlanner.deliveryTime(
          event, const Duration(hours: 1), local);
      expect(t, equals(DateTime.utc(2026, 12, 9, 16, 0)));
    });

    test('a lead landing late at night moves back to 21:00 the same evening', () {
      // event 23:30 local (= 18:30Z), 1 h lead -> 22:30 local -> 21:00 local
      final event = DateTime.utc(2026, 12, 10, 18, 30);
      final t = NotificationPlanner.deliveryTime(
          event, const Duration(hours: 1), local);
      expect(t, equals(DateTime.utc(2026, 12, 10, 16, 0)));
    });

    test('exactly 22:00 and exactly 07:00 are handled at the boundaries', () {
      // 22:00 local is quiet -> 21:00 ; 07:00 local is allowed -> unchanged
      final lateEvening = NotificationPlanner.deliveryTime(
          DateTime.utc(2026, 12, 10, 17, 0), Duration.zero, local); // 22:00 local
      expect(lateEvening, equals(DateTime.utc(2026, 12, 10, 16, 0)));
      final earlyMorning = NotificationPlanner.deliveryTime(
          DateTime.utc(2026, 12, 10, 2, 0), Duration.zero, local); // 07:00 local
      expect(earlyMorning, equals(DateTime.utc(2026, 12, 10, 2, 0)));
    });

    test('a delivery time is never later than the event', () {
      for (int h = 0; h < 24; h++) {
        for (final lead in ReminderLead.values) {
          final event = DateTime.utc(2026, 12, 10, h, 17);
          final t = NotificationPlanner.deliveryTime(event, lead.duration, local);
          expect(t.isBefore(event), isTrue, reason: 'hour $h, ${lead.name}');
          final lh = local(t).hour;
          expect(lh >= 7 && lh < 22, isTrue,
              reason: 'delivery at local hour $lh (event hour $h, ${lead.name})');
        }
      }
    });
  });

  group('New and full moon reminders', () {
    test('3 hours before, next 120 days', () {
      _expectPlan(_plan(_dec3, full: true, newMoon: true), s1Phases3h);
    });

    test('1 hour before', () {
      _expectPlan(
          _plan(_dec3, full: true, newMoon: true, lead: ReminderLead.oneHour),
          s2Phases1h);
    });

    test('a reminder whose time has already passed is skipped', () {
      // 9 Dec new moon: its 3 h reminder (8 Dec 21:00 local) is already gone
      _expectPlan(
          _plan(DateTime.utc(2026, 12, 8, 17, 0), newMoon: true), s11PastSkipped);
    });

    test('message text names the day relative to delivery', () {
      final plan = _plan(_dec3, newMoon: true);
      final first = plan.first; // 9 Dec 05:52 local, delivered 8 Dec evening
      expect(first.title, contains('New moon'));
      expect(first.body, contains('tomorrow at 05:5'));
    });

    test('nothing enabled -> nothing planned', () {
      expect(_plan(_dec3), isEmpty);
    });
  });

  group('Solar eclipse reminders', () {
    test('next two eclipses, 1 day before', () {
      _expectPlan(_plan(_dec3, solar: true, lead: ReminderLead.oneDay), s3Solar1d);
    });

    test('message is honest that visibility depends on location', () {
      final plan = _plan(_dec3, solar: true, lead: ReminderLead.oneDay);
      expect(plan.first.body, contains('part of the world'));
    });

    test('a new-moon reminder is dropped when a solar eclipse reminder covers it',
        () {
      _expectPlan(
          _plan(_dec3, newMoon: true, solar: true, lead: ReminderLead.oneDay),
          s4NewPlusSolar1d);
    });

    test('without the eclipse switch, that new moon keeps its own reminder', () {
      _expectPlan(
          _plan(_dec3, newMoon: true, lead: ReminderLead.oneDay), s4bNewOnly1d);
    });
  });

  group('Lunar eclipse reminders', () {
    test('penumbral eclipses are skipped (all of the next year are penumbral)',
        () {
      _expectPlan(
          _plan(_dec3, lunar: true, lead: ReminderLead.oneDay), s5LunarAllPenumbral);
    });

    test('a full moon that is a skipped penumbral eclipse keeps its own reminder',
        () {
      // 20 Feb 2027 is a penumbral lunar eclipse AND a full moon
      final plan =
          _plan(_dec3, full: true, lunar: true, lead: ReminderLead.threeHours);
      final feb = plan.where((n) =>
          n.eventUtc.year == 2027 && n.eventUtc.month == 2 && n.eventUtc.day == 20);
      expect(feb.length, equals(1));
      expect(feb.first.kind, equals(ReminderKind.fullMoon));
    });

    test('no location: every partial/total eclipse is announced', () {
      _expectPlan(
          _plan(_dec2027, lunar: true, lead: ReminderLead.oneDay), s6LunarNoloc);
    });

    test('Karachi: only eclipses with the Moon up there', () {
      _expectPlan(
          _plan(_dec2027,
              lunar: true, lead: ReminderLead.oneDay, location: karachi),
          s7LunarKarachi);
    });

    test('New York: a different subset of the same eclipses', () {
      _expectPlan(
          _plan(_dec2027,
              lunar: true, lead: ReminderLead.oneDay, location: newYork),
          s8LunarNewyork);
    });

    test('text reflects whether a location is known', () {
      final withLoc = _plan(_dec2027,
          lunar: true, lead: ReminderLead.oneDay, location: karachi);
      expect(withLoc.first.body, contains('above your horizon'));
      final noLoc =
          _plan(_dec2027, lunar: true, lead: ReminderLead.oneDay);
      expect(noLoc.first.body, contains('wherever the Moon is up'));
    });
  });

  group('Plan invariants', () {
    test('ids are unique and sequential, times ascending, all in the future', () {
      final now = DateTime.utc(2026, 12, 3, 12);
      final plan = _plan(now,
          full: true, newMoon: true, solar: true, lunar: true);
      expect(plan, isNotEmpty);
      for (int i = 0; i < plan.length; i++) {
        expect(plan[i].id, equals(i + 1));
        expect(plan[i].whenUtc.isAfter(now), isTrue);
        if (i > 0) {
          expect(!plan[i].whenUtc.isBefore(plan[i - 1].whenUtc), isTrue);
        }
        expect(plan[i].whenUtc.isBefore(plan[i].eventUtc), isTrue);
      }
    });

    test('never exceeds the platform-safe maximum', () {
      final plan = _plan(DateTime.utc(2026, 12, 3),
          full: true, newMoon: true, solar: true, lunar: true);
      expect(plan.length, lessThanOrEqualTo(NotificationPlanner.maxNotifications));
    });

    test('works from any date: the plan is never empty for full-moon reminders',
        () {
      for (int i = 0; i < 24; i++) {
        final now = DateTime.utc(2026, 1, 1).add(Duration(days: i * 17, hours: 7));
        final plan = _plan(now, full: true, lead: ReminderLead.oneHour);
        expect(plan.length, greaterThanOrEqualTo(3), reason: 'from $now');
      }
    });
  });

  group('ReminderPrefs', () {
    test('everything is off by default (opt-in)', () {
      const p = ReminderPrefs();
      expect(p.anyEnabled, isFalse);
      expect(p.summary, equals('Off'));
    });

    test('summary lists enabled reminders and the lead time', () {
      const p = ReminderPrefs(
          fullMoon: true, lunarEclipse: true, lead: ReminderLead.oneDay);
      expect(p.summary, equals('Full moon, Lunar eclipses · 1 day before'));
    });
  });
}
