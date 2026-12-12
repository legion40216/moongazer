import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/ui/format.dart';

void main() {
  group('formatKm', () {
    test('shows the full value with thousands separators', () {
      expect(formatKm(384400), '384,400 km');
      expect(formatKm(356569.4), '356,569 km');
      expect(formatKm(149597870.7), '149,597,871 km');
    });

    test('keeps the perigee/apogee difference visible', () {
      expect(formatKm(357000), isNot(formatKm(406000)));
      expect(formatKm(357400), isNot(formatKm(357900)));
    });
  });

  group('formatEventDateTime', () {
    test('is day, short month, 24 hour time', () {
      expect(formatEventDateTime(DateTime(2023, 1, 9, 23, 8)), '9 Jan · 23:08');
      expect(formatEventDateTime(DateTime(2026, 12, 24, 3, 5)), '24 Dec · 03:05');
    });

    test('converts UTC moments to local time', () {
      final utc = DateTime.utc(2023, 1, 6, 23, 8);
      expect(formatEventDateTime(utc), formatEventDateTime(utc.toLocal()));
    });
  });
}
