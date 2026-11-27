import 'dart:async';

import 'package:employee_workspace_offline_capable/src/core/location/location_service.dart';
import 'package:employee_workspace_offline_capable/src/core/network/connectivity_service.dart';

/// Deterministic [LocationService] test double kept strictly inside `test/`.
class FakeLocationService implements LocationService {
  FakeLocationService({LocationResult? result})
      : result = result ??
            const LocationSuccess(
              GeoPoint(
                latitude: 10.0102,
                longitude: 76.3638,
                accuracyMeters: 8.0,
              ),
            );

  LocationResult result;

  @override
  Future<LocationResult> getCurrentLocation() async => result;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

/// Controllable [ConnectivityService] test double supporting live stream
/// transitions.
class FakeConnectivityService implements ConnectivityService {
  FakeConnectivityService({bool initialOnline = true})
      : _online = initialOnline;

  bool _online;
  final _controller = StreamController<bool>.broadcast();

  void setOnline(bool value) {
    _online = value;
    if (!_controller.isClosed) {
      _controller.add(value);
    }
  }

  @override
  Future<bool> isOnline() async => _online;

  @override
  Stream<bool> get onOnlineChanged => _controller.stream;

  void dispose() {
    _controller.close();
  }
}
