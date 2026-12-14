import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/models/geo_location.dart';
import 'package:moongazer/core/models/next_lunar_event.dart';
import 'package:moongazer/core/tonight/plain_language.dart';
import 'package:moongazer/core/tonight/tonight_summary.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

const _karachi = GeoLocation(
  latitude: 24.8607,
  longitude: 67.0011,
  name: 'Karachi',
  timeZoneName: 'Asia/Karachi',
  source: LocationSource.manual,
);

const _svalbard = GeoLocation(
  latitude: 78.22,
  longitude: 15.65,
  name: 'Longyearbyen',
  timeZoneName: 'Arctic/Longyearbyen',
  source: LocationSource.manual,
);

/// A Karachi wall-clock time (UTC+5) as a UTC instant.
DateTime _pk(int month, int day, int hour, [int year = 2026]) =>
    DateTime.utc(year, month, day, hour - 5);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('at 3 am "tonight" is the night already in progress', () {
    final s = TonightSummary.compute(_pk(12, 13, 3), _karachi);

    expect(s.eveningDate.day, 12);
    expect(s.startUtc.isBefore(_pk(12, 13, 3)), isTrue);
    expect(s.endUtc.isAfter(_pk(12, 13, 3)), isTrue);
  });

  test('during the day "tonight" is the coming night', () {
    final s = TonightSummary.compute(_pk(12, 13, 14), _karachi);

    expect(s.eveningDate.day, 13);
    expect(s.startUtc.isAfter(_pk(12, 13, 14)), isTrue);
    expect(s.covers(_pk(12, 13, 14)), isTrue);
  });

  test('just after sunrise it moves on to the coming night', () {
    final s = TonightSummary.compute(_pk(12, 13, 9), _karachi);

    expect(s.eveningDate.day, 13);
    expect(s.covers(_pk(12, 13, 9)), isTrue);
    expect(s.covers(_pk(12, 13, 3)), isFalse);
  });

  test('dark sky spans stay inside the night and have no Moon in them', () {
    for (var day = 1; day <= 30; day++) {
      final s = TonightSummary.compute(_pk(12, day, 20), _karachi);
      for (final span in s.darkSpans) {
        expect(span.start.isBefore(s.startUtc), isFalse);
        expect(span.end.isAfter(s.endUtc), isFalse);
        final middle = span.start.add(span.end.difference(span.start) ~/ 2);
        expect(s.moon.at(middle).isUp, isFalse, reason: 'night of $day');
      }
    }
  });

  test('an event from earlier in the night is still listed', () {
    // Total lunar eclipse of 3 March 2026, greatest at 11:34 UTC, which is
    // early evening in Tokyo. Viewed later that night, it is still "tonight".
    const tokyo = GeoLocation(
      latitude: 35.68,
      longitude: 139.69,
      name: 'Tokyo',
      timeZoneName: 'Asia/Tokyo',
      source: LocationSource.manual,
    );
    final s = TonightSummary.compute(DateTime.utc(2026, 3, 3, 16), tokyo);

    expect(s.events.map((e) => e.kind), contains(LunarEventKind.lunarEclipse));
    final eclipse = s.events
        .firstWhere((e) => e.kind == LunarEventKind.lunarEclipse);
    expect(eventExplanation(s, eclipse), contains('above your horizon'));
  });

  test('polar day and polar night', () {
    final summer =
        TonightSummary.compute(DateTime.utc(2027, 6, 21, 20), _svalbard);
    expect(summer.kind, NightKind.sunAlwaysUp);
    expect(summer.darkSpans, isEmpty);
    expect(tonightHeadline(summer, (_) => ''), contains('does not set'));

    final winter =
        TonightSummary.compute(DateTime.utc(2026, 12, 21, 20), _svalbard);
    expect(winter.kind, NightKind.sunAlwaysDown);
  });

  test('every night of a year gives a headline and a later next phase', () {
    for (var day = 0; day < 365; day++) {
      final now = DateTime.utc(2026, 1, 1, 15).add(Duration(days: day));
      final s = TonightSummary.compute(now, _karachi);
      expect(tonightHeadline(s, (_) => '21:00'), isNotEmpty);
      expect(s.nextPhase.time.isBefore(s.endUtc), isFalse);
      expect(s.covers(now), isTrue);
    }
  });
}
