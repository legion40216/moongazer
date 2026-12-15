import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/moon_calculator.dart';
import 'package:moongazer/core/astronomy/rise_set_calculator.dart';
import 'package:moongazer/core/data/cities.dart';
import 'package:moongazer/core/models/event_feed.dart';
import 'package:moongazer/core/models/next_lunar_event.dart';

void main() {
  // 6 Jan 2023, about 23:08 UTC.
  final fullMoon =
      MoonCalculator.lunation(DateTime.utc(2023, 1, 6, 20)).fullMoon;

  EventFeed feedAt(DateTime now) => EventFeed.at(now, eventsAround(now));

  Iterable<LunarEventKind> kinds(List<UpcomingLunarEvent> events) =>
      events.map((e) => e.kind);

  group('the full moon', () {
    test('is not announced six minutes ahead', () {
      final feed =
          feedAt(fullMoon.subtract(const Duration(minutes: 6)));
      expect(feed.dueSoon, isEmpty);
    });

    test('is due within five minutes', () {
      final feed =
          feedAt(fullMoon.subtract(const Duration(minutes: 4)));
      expect(kinds(feed.dueSoon), [LunarEventKind.fullMoon]);
      expect(kinds(feed.past), isNot(contains(LunarEventKind.fullMoon)));
    });

    test('moves to the past once it happens', () {
      final feed = feedAt(fullMoon.add(const Duration(minutes: 1)));
      expect(feed.dueSoon, isEmpty);
      expect(kinds(feed.past), contains(LunarEventKind.fullMoon));
    });

    test('is dropped after a day', () {
      final feed = feedAt(fullMoon.add(const Duration(hours: 25)));
      expect(kinds(feed.past), isNot(contains(LunarEventKind.fullMoon)));
    });

    test('is still found from events worked out before it', () {
      final events =
          eventsAround(fullMoon.subtract(const Duration(minutes: 20)));
      final feed =
          EventFeed.at(fullMoon.add(const Duration(minutes: 5)), events);
      expect(kinds(feed.past), contains(LunarEventKind.fullMoon));
    });
  });

  test('moonrise needs a location', () {
    final location = kCities.first.toLocation();
    final rise = RiseSetCalculator.next(DateTime.utc(2023, 1, 6, 12),
            location.latitude, location.longitude)
        .nextRise!;
    final now = rise.subtract(const Duration(minutes: 3));

    final here =
        EventFeed.at(now, eventsAround(now, location: location));
    expect(kinds(here.dueSoon), contains(LunarEventKind.moonrise));
    expect(kinds(feedAt(now).dueSoon),
        isNot(contains(LunarEventKind.moonrise)));
  });

  test('sorts and applies each kind\'s own window', () {
    final now = DateTime.utc(2023, 1, 1, 12);
    UpcomingLunarEvent at(LunarEventKind kind, Duration d) =>
        UpcomingLunarEvent(kind, now.add(d));

    final feed = EventFeed.at(now, [
      at(LunarEventKind.apogee, const Duration(minutes: 4)),
      at(LunarEventKind.moonset, const Duration(minutes: 2)),
      at(LunarEventKind.moonrise, const Duration(hours: -7)),
      at(LunarEventKind.solarEclipse, const Duration(days: -2)),
      at(LunarEventKind.fullMoon, const Duration(hours: -3)),
    ]);

    expect(kinds(feed.dueSoon),
        [LunarEventKind.moonset, LunarEventKind.apogee]);
    // The moonrise is older than its six hours.
    expect(kinds(feed.past),
        [LunarEventKind.fullMoon, LunarEventKind.solarEclipse]);
  });

  test('recognises an event found twice', () {
    final time = DateTime.utc(2023, 1, 1);
    final rise = UpcomingLunarEvent(LunarEventKind.moonrise, time);
    expect(
        isSameEvent(
            rise,
            UpcomingLunarEvent(LunarEventKind.moonrise,
                time.add(const Duration(seconds: 2)))),
        isTrue);
    expect(
        isSameEvent(
            rise, UpcomingLunarEvent(LunarEventKind.moonset, time)),
        isFalse);
  });
}
