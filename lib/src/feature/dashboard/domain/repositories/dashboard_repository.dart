import '../models/dashboard_snapshot.dart';

/// Domain repository contract for loading cached or refreshed dashboard data.
abstract interface class DashboardRepository {
  /// Reads the cached [DashboardSnapshot] from SQLite, or `null` on cold start.
  Future<DashboardSnapshot?> loadCachedSnapshot({
    bool isOffline = false,
    String? remoteError,
  });

  /// Fetches fresh data from the remote API, persists it into SQLite, and
  /// returns the updated [DashboardSnapshot].
  Future<DashboardSnapshot> refreshFromRemote();
}
