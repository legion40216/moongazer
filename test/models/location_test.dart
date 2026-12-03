import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/data/cities.dart';
import 'package:moongazer/core/models/geo_location.dart';
import 'package:moongazer/core/models/hemisphere.dart';
import 'package:moongazer/services/time_zone_service.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  group('City list', () {
    test('has a reasonable number of cities', () {
      expect(kCities.length, greaterThanOrEqualTo(60));
    });

    test('every city has valid coordinates', () {
      for (final c in kCities) {
        expect(c.latitude, inInclusiveRange(-90, 90), reason: c.label);
        expect(c.longitude, inInclusiveRange(-180, 180), reason: c.label);
      }
    });

    test('every city time-zone name exists in the tz database', () {
      for (final c in kCities) {
        expect(() => tz.getLocation(c.timeZoneName), returnsNormally,
            reason: '${c.label}: ${c.timeZoneName}');
      }
    });

    test('city labels are unique', () {
      final labels = kCities.map((c) => c.label).toSet();
      expect(labels.length, equals(kCities.length));
    });

    test('search matches city and country, case-insensitively', () {
      expect(searchCities('karachi').map((c) => c.name), contains('Karachi'));
      expect(searchCities('PAKISTAN').length, greaterThanOrEqualTo(5));
      expect(searchCities('zzzz'), isEmpty);
      expect(searchCities('  ').length, equals(kCities.length));
    });
  });

  group('GeoLocation', () {
    test('JSON round trip preserves everything', () {
      const loc = GeoLocation(
        latitude: 24.8607,
        longitude: 67.0011,
        name: 'Karachi',
        timeZoneName: 'Asia/Karachi',
        source: LocationSource.manual,
      );
      expect(GeoLocation.decode(loc.encode()), equals(loc));
    });

    test('GPS location keeps a null time zone (device zone)', () {
      const loc = GeoLocation(
        latitude: -33.9,
        longitude: 18.4,
        name: 'Current location',
        source: LocationSource.gps,
      );
      final back = GeoLocation.decode(loc.encode())!;
      expect(back.timeZoneName, isNull);
      expect(back.source, equals(LocationSource.gps));
    });

    test('corrupt or out-of-range saved data is rejected, not thrown', () {
      expect(GeoLocation.decode(null), isNull);
      expect(GeoLocation.decode('not json'), isNull);
      expect(GeoLocation.decode('{"lat": 95, "lon": 0, "name": "x"}'), isNull);
      expect(GeoLocation.decode('{"lat": 0, "lon": 200, "name": "x"}'), isNull);
    });

    test('coordinate label formats hemispheres correctly', () {
      const loc = GeoLocation(
          latitude: -33.87,
          longitude: -70.67,
          name: 'x',
          source: LocationSource.gps);
      expect(loc.coordinateLabel, equals('33.87°S, 70.67°W'));
    });
  });

  group('Hemisphere resolution', () {
    const north = GeoLocation(
        latitude: 51.5, longitude: 0, name: 'London', source: LocationSource.manual);
    const south = GeoLocation(
        latitude: -33.9, longitude: 151.2, name: 'Sydney', source: LocationSource.manual);

    test('auto follows the location latitude', () {
      expect(resolveNorthern(HemisphereMode.auto, north), isTrue);
      expect(resolveNorthern(HemisphereMode.auto, south), isFalse);
    });

    test('auto defaults to northern with no location', () {
      expect(resolveNorthern(HemisphereMode.auto, null), isTrue);
    });

    test('explicit mode overrides the location', () {
      expect(resolveNorthern(HemisphereMode.north, south), isTrue);
      expect(resolveNorthern(HemisphereMode.south, north), isFalse);
    });

    test('equator counts as northern', () {
      const eq = GeoLocation(
          latitude: 0, longitude: 0, name: 'x', source: LocationSource.manual);
      expect(eq.isNorthern, isTrue);
    });
  });

  group('TimeZoneService', () {
    test('Karachi is UTC+5 year-round', () {
      final t = TimeZoneService.toZone(DateTime.utc(2026, 10, 8, 12), 'Asia/Karachi');
      expect(t.hour, equals(17));
      expect(t.minute, equals(0));
    });

    test('London shifts with daylight saving', () {
      final summer = TimeZoneService.toZone(DateTime.utc(2026, 7, 1, 12), 'Europe/London');
      final winter = TimeZoneService.toZone(DateTime.utc(2026, 12, 1, 12), 'Europe/London');
      expect(summer.hour, equals(13)); // BST
      expect(winter.hour, equals(12)); // GMT
    });

    test('unknown zone name falls back instead of throwing', () {
      expect(() => TimeZoneService.toZone(DateTime.utc(2026, 1, 1), 'Not/AZone'),
          returnsNormally);
    });

    test('null zone name uses the device zone', () {
      final utc = DateTime.utc(2026, 1, 1, 12);
      expect(TimeZoneService.toZone(utc, null).isAtSameMomentAs(utc), isTrue);
    });
  });
}
