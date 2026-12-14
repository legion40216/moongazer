import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/astronomy/sun_times.dart';

void main() {
  final rows = (jsonDecode(
          File('test/fixtures/sun_events.json').readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();

  test('sunrise, sunset and darkness match an independent ephemeris', () {
    for (final row in rows) {
      final from = DateTime.parse(row['from'] as String);
      final expected = DateTime.parse(row['utc'] as String);
      final actual = SunTimes.crossing(
        from,
        from.add(const Duration(hours: 24, minutes: 10)),
        (row['lat'] as num).toDouble(),
        (row['lon'] as num).toDouble(),
        altitudeDeg: (row['altitude'] as num).toDouble(),
        rising: row['rising'] as bool,
      );
      expect(actual, isNotNull, reason: '$row');
      expect(actual!.difference(expected).inSeconds.abs(), lessThan(180),
          reason: '$row got $actual');
    }
  });

  test('there is no sunset during the Arctic midnight sun', () {
    final from = DateTime.utc(2027, 6, 21, 12);
    expect(
      SunTimes.crossing(from, from.add(const Duration(hours: 24)), 78.22, 15.65,
          altitudeDeg: SunTimes.horizon, rising: false),
      isNull,
    );
  });
}
