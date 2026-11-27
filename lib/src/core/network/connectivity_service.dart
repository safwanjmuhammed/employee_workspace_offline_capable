import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Abstraction reporting current and reactive network availability.
abstract interface class ConnectivityService {
  /// Returns `true` when the device has an active network interface.
  Future<bool> isOnline();

  /// Broadcast stream emitting `true` when connectivity is available and
  /// `false` when all network interfaces disconnect.
  Stream<bool> get onOnlineChanged;
}

/// Production [ConnectivityService] backed by `connectivity_plus`.
class AppConnectivityService implements ConnectivityService {
  /// Creates a connectivity monitor wrapping [connectivity].
  AppConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity() {
    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      _emit(_hasNetwork(results));
    });
  }

  final Connectivity _connectivity;
  final _controller = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  bool _hasNetwork(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  void _emit(bool online) {
    if (!_controller.isClosed) {
      _controller.add(online);
    }
  }

  @override
  Future<bool> isOnline() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return _hasNetwork(results);
    } catch (_) {
      return true;
    }
  }

  @override
  Stream<bool> get onOnlineChanged => _controller.stream;

  /// Cancels the platform subscription and closes the broadcast stream.
  void dispose() {
    _subscription?.cancel();
    _controller.close();
  }
}
