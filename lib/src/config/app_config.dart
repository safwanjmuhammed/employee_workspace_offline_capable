/// Compile-time application configuration resolved via `--dart-define` or
/// `--dart-define-from-file`.
abstract final class AppConfig {
  /// Base URL of the ShiftSync attendance API.
  ///
  /// Defaults to `http://10.0.2.2:8080` so Android emulators reach a local
  /// host server out of the box.
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  /// IANA timezone identifier defining the organization's workday boundary.
  static const String companyTimezone = String.fromEnvironment(
    'COMPANY_TZ',
    defaultValue: 'Asia/Kolkata',
  );

  /// Fallback office latitude used only if no server profile is cached yet.
  static const double defaultOfficeLat = 10.0101;

  /// Fallback office longitude used only if no server profile is cached yet.
  static const double defaultOfficeLng = 76.3637;

  /// Default permitted check-in/check-out geofence radius in metres.
  static const double defaultOfficeRadiusMeters = 200.0;

  /// HTTP TCP connection timeout.
  static const Duration connectTimeout = Duration(seconds: 8);

  /// HTTP response receive timeout.
  static const Duration receiveTimeout = Duration(seconds: 10);
}
