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

  /// The UTC instants bounding the calendar day that contains [utc] in
  /// [tzName] (null → the device's zone): local midnight to the next local
  /// midnight. The span is 23 or 25 hours on a daylight-saving change day.
  static ({DateTime startUtc, DateTime endUtc}) localDayBounds(
      DateTime utc, String? tzName) {
    tz.Location? loc;
    if (tzName != null) {
      try {
        loc = tz.getLocation(tzName);
      } catch (_) {
        loc = null; // unknown name or tz data not loaded: use the device zone
      }
    }
    final local = loc == null
        ? utc.toLocal()
        : tz.TZDateTime.from(utc.toUtc(), loc);
    DateTime midnight(int dayOffset) => loc == null
        ? DateTime(local.year, local.month, local.day + dayOffset)
        : tz.TZDateTime(loc, local.year, local.month, local.day + dayOffset);
    // TZDateTime.toUtc() stays a TZDateTime, and TZDateTime == only matches
    // other TZDateTimes. Hand back plain UTC DateTimes, as the type says, so
    // `==` behaves the same for named zones and the device-zone fallback.
    DateTime plainUtc(DateTime t) =>
        DateTime.fromMicrosecondsSinceEpoch(t.microsecondsSinceEpoch,
            isUtc: true);
    return (
      startUtc: plainUtc(midnight(0)),
      endUtc: plainUtc(midnight(1)),
    );
  }
}
