import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_config.dart';
import '../clock/company_clock.dart';
import '../db/app_database.dart';
import '../dio_api_service/api_service.dart';
import '../dio_api_service/interface/api_service_interface.dart';
import '../location/location_service.dart';
import '../network/connectivity_service.dart';

/// Provides the opened [AppDatabase] instance.
///
/// Must be overridden at application bootstrap in `main.dart` (or in tests).
final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('databaseProvider must be overridden at startup.');
});

/// Provides the organization-timezone [CompanyClock].
final companyClockProvider = Provider<CompanyClock>((ref) {
  return SystemCompanyClock(timezoneName: AppConfig.companyTimezone);
});

/// Provides the configured HTTP client implementing [IApiService].
final apiServiceProvider = Provider<IApiService>((ref) {
  return DioApiService(baseUrl: AppConfig.baseUrl);
});

/// Provides the platform GPS [LocationService].
final locationServiceProvider = Provider<LocationService>((ref) {
  return const GeolocatorLocationService();
});

/// Provides reactive OS network availability via [ConnectivityService].
final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  final service = AppConnectivityService();
  ref.onDispose(service.dispose);
  return service;
});
