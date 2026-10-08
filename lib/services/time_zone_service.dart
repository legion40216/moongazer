import 'package:timezone/timezone.dart' as tz;

/// Converts UTC instants into a named IANA zone. Requires
/// `tzdata.initializeTimeZones()` to have run (done in main.dart).
class TimeZoneService {
  TimeZoneService._();

  /// [tzName] null → the device's own zone.
  static DateTime toZone(DateTime utc, String? tzName) {
    if (tzName == null) return utc.toLocal();
    try {
      return tz.TZDateTime.from(utc.toUtc(), tz.getLocation(tzName));
    } catch (_) {
      return utc.toLocal(); // unknown name or tz data not loaded
    }
  }
}
