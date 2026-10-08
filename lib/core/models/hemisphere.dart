import 'geo_location.dart';

/// How the moon's orientation (northern vs southern sky) is chosen.
enum HemisphereMode {
  /// Follow the saved location's latitude; northern if no location is set.
  auto,
  north,
  south,
}

/// True when the moon should be drawn as seen from the northern hemisphere.
bool resolveNorthern(HemisphereMode mode, GeoLocation? location) {
  switch (mode) {
    case HemisphereMode.north:
      return true;
    case HemisphereMode.south:
      return false;
    case HemisphereMode.auto:
      return location?.isNorthern ?? true;
  }
}
