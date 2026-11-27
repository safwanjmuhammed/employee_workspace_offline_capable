import 'package:geolocator/geolocator.dart';

/// Immutable WGS-84 geographic coordinate with horizontal accuracy.
class GeoPoint {
  /// Creates a coordinate reading.
  const GeoPoint({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters = 10.0,
  });

  /// Latitude in decimal degrees.
  final double latitude;

  /// Longitude in decimal degrees.
  final double longitude;

  /// Estimated horizontal accuracy radius in metres.
  final double accuracyMeters;
}

/// Sealed outcome of attempting to read the device's current GPS position.
sealed class LocationResult {
  const LocationResult();
}

/// Position fix acquired successfully.
class LocationSuccess extends LocationResult {
  /// Wraps the acquired [point].
  const LocationSuccess(this.point);

  /// Acquired coordinate.
  final GeoPoint point;
}

/// User denied location permission for this request.
class LocationPermissionDenied extends LocationResult {
  const LocationPermissionDenied();
}

/// User permanently denied location permission; OS app settings are required.
class LocationPermissionPermanentlyDenied extends LocationResult {
  const LocationPermissionPermanentlyDenied();
}

/// Device location services (GPS) are disabled at the OS level.
class LocationServiceDisabled extends LocationResult {
  const LocationServiceDisabled();
}

/// Location could not be obtained (e.g. timeout or hardware failure).
class LocationUnavailable extends LocationResult {
  /// Creates an unavailable outcome with an optional diagnostic [reason].
  const LocationUnavailable([this.reason]);

  /// Optional diagnostic error message.
  final String? reason;
}

/// Abstraction over platform GPS services for geofence verification.
abstract interface class LocationService {
  /// Attempts to obtain the device's current location.
  Future<LocationResult> getCurrentLocation();

  /// Opens the operating system's application permission settings screen.
  Future<bool> openAppSettings();

  /// Opens the operating system's location / GPS settings screen.
  Future<bool> openLocationSettings();
}

/// Production [LocationService] backed by the `geolocator` plugin.
class GeolocatorLocationService implements LocationService {
  /// Creates a geolocator-backed location service.
  const GeolocatorLocationService();

  @override
  Future<LocationResult> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationServiceDisabled();
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const LocationPermissionDenied();
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationPermissionPermanentlyDenied();
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return LocationSuccess(
        GeoPoint(
          latitude: pos.latitude,
          longitude: pos.longitude,
          accuracyMeters: pos.accuracy,
        ),
      );
    } catch (e) {
      return LocationUnavailable(e.toString());
    }
  }

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}
