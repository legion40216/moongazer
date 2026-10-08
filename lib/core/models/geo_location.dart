import 'dart:convert';

enum LocationSource { gps, manual }

/// An observer position on Earth plus how it should be labelled and which
/// time zone its local times belong to.
class GeoLocation {
  final double latitude; // degrees, north positive
  final double longitude; // degrees, east positive
  final String name;

  /// IANA time-zone name (e.g. "Asia/Karachi"). Null means "use the device's
  /// own time zone", which is right for a GPS fix.
  final String? timeZoneName;
  final LocationSource source;

  const GeoLocation({
    required this.latitude,
    required this.longitude,
    required this.name,
    this.timeZoneName,
    required this.source,
  });

  bool get isNorthern => latitude >= 0;

  String get coordinateLabel =>
      '${latitude.abs().toStringAsFixed(2)}°${latitude >= 0 ? 'N' : 'S'}, '
      '${longitude.abs().toStringAsFixed(2)}°${longitude >= 0 ? 'E' : 'W'}';

  Map<String, Object?> toJson() => {
        'lat': latitude,
        'lon': longitude,
        'name': name,
        'tz': timeZoneName,
        'source': source.name,
      };

  String encode() => jsonEncode(toJson());

  /// Returns null if [raw] is not a valid saved location.
  static GeoLocation? decode(String? raw) {
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final lat = (m['lat'] as num).toDouble();
      final lon = (m['lon'] as num).toDouble();
      if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
      return GeoLocation(
        latitude: lat,
        longitude: lon,
        name: m['name'] as String,
        timeZoneName: m['tz'] as String?,
        source: m['source'] == 'gps' ? LocationSource.gps : LocationSource.manual,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is GeoLocation &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.name == name &&
      other.timeZoneName == timeZoneName &&
      other.source == source;

  @override
  int get hashCode =>
      Object.hash(latitude, longitude, name, timeZoneName, source);
}
