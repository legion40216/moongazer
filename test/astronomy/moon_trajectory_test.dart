// MoonTrajectory: the Moon's altitude over a day, with rise/set crossings.
//
// Reference rise/set instants come from the independently validated cases in
// rise_set_test.dart; everything else is an invariant that must hold anywhere
// on Earth, so no expected value here is a guess.

import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/moon_trajectory.dart';
import 'package:moongazer/core/astronomy/rise_set_calculator.dart';

MoonTrajectory _day(DateTime startUtc, double lat, double lon,
        {Duration length = const Duration(hours: 24)}) =>
    MoonTrajectory.compute(
      startUtc: startUtc,
      endUtc: startUtc.add(length),
      latitude: lat,
      longitude: lon,
    );

void main() {
  const karachiLat = 24.8607, karachiLon = 67.0011;
  const longyearbyenLat = 78.2232, longyearbyenLon = 15.6267;

  group('sampling', () {
    test('24 h at 15 min gives 97 samples from start to end inclusive', () {
      final start = DateTime.utc(2026, 10, 8);
      final t = _day(start, karachiLat, karachiLon);
      expect(t.samples, hasLength(97));
      expect(t.samples.first.timeUtc, start);
      expect(t.samples.last.timeUtc, start.add(const Duration(hours: 24)));
      expect(t.samples[1].timeUtc.difference(start), const Duration(minutes: 15));
    });

    test('a 23 h or 25 h window (DST day) is sampled to its true end', () {
      final start = DateTime.utc(2026, 3, 29);
      final short = _day(start, 51.5074, -0.1278,
          length: const Duration(hours: 23));
      final long = _day(start, 51.5074, -0.1278,
          length: const Duration(hours: 25));
      expect(short.samples, hasLength(93));
      expect(long.samples, hasLength(101));
      expect(short.samples.last.timeUtc, start.add(const Duration(hours: 23)));
      expect(long.samples.last.timeUtc, start.add(const Duration(hours: 25)));
    });

    test('altitude is continuous: no jump of 4.5 deg between samples', () {
      final t = _day(DateTime.utc(2026, 10, 8), karachiLat, karachiLon);
      for (var i = 1; i < t.samples.length; i++) {
        final jump =
            (t.samples[i].altitudeDeg - t.samples[i - 1].altitudeDeg).abs();
        expect(jump, lessThan(4.5), reason: 'between samples ${i - 1} and $i');
      }
    });

    test('at() reproduces a sample exactly (the "now" marker agrees)', () {
      final t = _day(DateTime.utc(2026, 10, 8), karachiLat, karachiLon);
      final s = t.samples[37];
      final again = t.at(s.timeUtc);
      expect(again.altitudeDeg, s.altitudeDeg);
      expect(again.isUp, s.isUp);
    });

    test('fractionOf maps the window onto 0..1', () {
      final start = DateTime.utc(2026, 10, 8);
      final t = _day(start, karachiLat, karachiLon);
      expect(t.fractionOf(start), 0);
      expect(t.fractionOf(start.add(const Duration(hours: 12))), 0.5);
      expect(t.fractionOf(t.endUtc), 1);
      expect(t.contains(start.subtract(const Duration(seconds: 1))), isFalse);
      expect(t.contains(t.endUtc), isTrue);
    });
  });

  group('rise and set crossings', () {
    test('Karachi 8 Oct 2026 (UTC day): set 11:43:42, and no moonrise', () {
      // Reference: next rise after 00:00Z is 9 Oct 00:02:23Z, which is just
      // outside this window; the set is 11:43:42Z.
      final t = _day(DateTime.utc(2026, 10, 8), karachiLat, karachiLon);
      expect(t.rises, isEmpty);
      expect(t.sets, hasLength(1));
      expect(
        t.sets.single.difference(DateTime.utc(2026, 10, 8, 11, 43, 42)).abs(),
        lessThan(const Duration(seconds: 60)),
      );
      expect(t.staysAbove, isFalse);
      expect(t.staysBelow, isFalse);
    });

    test('first crossings equal RiseSetCalculator.next, or are absent', () {
      const places = <(String, double, double)>[
        ('Karachi', 24.8607, 67.0011),
        ('London', 51.5074, -0.1278),
        ('Sydney', -33.8688, 151.2093),
        ('New York', 40.7128, -74.006),
        ('Quito', -0.1807, -78.4678),
        ('Tromso', 69.6492, 18.9553),
      ];
      for (final start in [DateTime.utc(2026, 10, 8), DateTime.utc(2027, 1, 15)]) {
        for (final (name, lat, lon) in places) {
          final t = _day(start, lat, lon);
          final next = RiseSetCalculator.next(start, lat, lon);

          final rise = next.nextRise;
          if (rise != null && rise.isBefore(t.endUtc)) {
            expect(t.rises.first, rise, reason: '$name $start rise');
          } else {
            expect(t.rises, isEmpty, reason: '$name $start rise');
          }
          final set = next.nextSet;
          if (set != null && set.isBefore(t.endUtc)) {
            expect(t.sets.first, set, reason: '$name $start set');
          } else {
            expect(t.sets, isEmpty, reason: '$name $start set');
          }
        }
      }
    });

    test('each up/down flip between samples is exactly one rise or set', () {
      final t = _day(DateTime.utc(2026, 10, 8), karachiLat, karachiLon);
      var flips = 0;
      for (var i = 1; i < t.samples.length; i++) {
        if (t.samples[i].isUp != t.samples[i - 1].isUp) flips++;
      }
      expect(flips, t.rises.length + t.sets.length);
    });

    test('at a rise the Moon is down just before and up just after', () {
      final t = _day(DateTime.utc(2027, 1, 15), karachiLat, karachiLon);
      expect(t.rises, isNotEmpty);
      final rise = t.rises.first;
      expect(t.at(rise.subtract(const Duration(minutes: 5))).isUp, isFalse);
      expect(t.at(rise.add(const Duration(minutes: 5))).isUp, isTrue);
    });
  });

  group('days without a rise or set', () {
    test('mid-latitudes: a month always has a day with no rise and one with no set',
        () {
      // The Moon rises ~50 min later each day, so 30 consecutive 24 h windows
      // (~29 rises and ~29 sets) must leave at least one window without each.
      var noRise = 0, noSet = 0;
      for (var d = 0; d < 30; d++) {
        final t = _day(DateTime.utc(2026, 11, 1).add(Duration(days: d)),
            karachiLat, karachiLon);
        if (!t.hasRise) noRise++;
        if (!t.hasSet) noSet++;
        // A normal latitude never stays up or down for a whole day.
        expect(t.staysAbove, isFalse);
        expect(t.staysBelow, isFalse);
      }
      expect(noRise, greaterThanOrEqualTo(1));
      expect(noSet, greaterThanOrEqualTo(1));
    });

    test('78 N: within a month the Moon stays up all day and down all day', () {
      // Longyearbyen. When the Moon's declination is beyond ~12 deg it is
      // circumpolar (or never rises) for days; it swings +-18..28 deg a month.
      var allUp = 0, allDown = 0;
      for (var d = 0; d < 30; d++) {
        final t = _day(DateTime.utc(2026, 12, 1).add(Duration(days: d)),
            longyearbyenLat, longyearbyenLon);
        if (t.staysAbove) {
          allUp++;
          expect(t.samples.every((s) => s.isUp), isTrue);
          expect(t.rises, isEmpty);
          expect(t.sets, isEmpty);
        }
        if (t.staysBelow) {
          allDown++;
          expect(t.samples.every((s) => !s.isUp), isTrue);
          expect(t.rises, isEmpty);
          expect(t.sets, isEmpty);
        }
      }
      expect(allUp, greaterThanOrEqualTo(1));
      expect(allDown, greaterThanOrEqualTo(1));
    });
  });

  group('altitude convention', () {
    test('the curve is geometric altitude; isUp lags it by ~0.8 deg', () {
      final t = _day(DateTime.utc(2027, 1, 15), karachiLat, karachiLon);
      final rise = t.rises.first;
      final atRise = t.at(rise);
      // Centre is ~0.81-0.85 deg below the geometric horizon at moonrise.
      expect(atRise.altitudeDeg, inInclusiveRange(-0.86, -0.80));
      expect(t.maxAltitudeDeg, greaterThan(t.minAltitudeDeg));
    });
  });
}
