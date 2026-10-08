import 'dart:async';
import 'package:geolocator/geolocator.dart';

class GpsFix {
  final double latitude;
  final double longitude;
  const GpsFix(this.latitude, this.longitude);
}

enum LocationFailureReason {
  servicesDisabled,
  permissionDenied,
  permissionDeniedForever,
  timeout,
  unknown,
}

class LocationFailure implements Exception {
  final LocationFailureReason reason;
  const LocationFailure(this.reason);

  String get message {
    switch (reason) {
      case LocationFailureReason.servicesDisabled:
        return 'Location services are turned off. Turn them on, or pick a city instead.';
      case LocationFailureReason.permissionDenied:
        return 'Location permission was denied. You can pick a city instead.';
      case LocationFailureReason.permissionDeniedForever:
        return 'Location permission is blocked. Enable it in system settings, or pick a city instead.';
      case LocationFailureReason.timeout:
        return 'Could not get a location fix in time. Try again, or pick a city.';
      case LocationFailureReason.unknown:
        return 'Could not get your location. You can pick a city instead.';
    }
  }
}

/// Abstracted so the rest of the app (and tests) never touch the plugin.
abstract class LocationService {
  Future<GpsFix> currentFix();
}

/// Uses *approximate* location only: moonrise changes by under a minute per
/// ~15 km, so there is no reason to ask for precise tracking.
class GeolocatorLocationService implements LocationService {
  @override
  Future<GpsFix> currentFix() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw const LocationFailure(LocationFailureReason.servicesDisabled);
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(LocationFailureReason.permissionDeniedForever);
    }
    if (permission == LocationPermission.denied) {
      throw const LocationFailure(LocationFailureReason.permissionDenied);
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return GpsFix(pos.latitude, pos.longitude);
    } on TimeoutException {
      throw const LocationFailure(LocationFailureReason.timeout);
    } catch (_) {
      throw const LocationFailure(LocationFailureReason.unknown);
    }
  }
}
