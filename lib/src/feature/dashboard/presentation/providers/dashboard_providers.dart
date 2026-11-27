import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/core_providers.dart';
import '../../../../core/sync/sync_engine.dart';
import '../../../attendance/domain/models/attendance.dart';
import '../../../attendance/domain/usecases/attendance_service.dart';
import '../../../attendance/presentation/providers/attendance_providers.dart';
import '../../data/datasources/dashboard_remote_datasource.dart';
import '../../data/repositories/dashboard_repository_impl.dart';
import '../../domain/models/dashboard_snapshot.dart';
import '../../domain/repositories/dashboard_repository.dart';

/// Immutable UI state exposed by [DashboardController].
///
/// Combines the latest SQLite-backed [snapshot] with explicit reactive flags
/// ([isSyncing], [isRecordingAttendance]) so widgets never track duplicate
/// async loading booleans locally.
class DashboardState {
  /// Creates a [DashboardState].
  const DashboardState({
    required this.snapshot,
    this.isSyncing = false,
    this.isRecordingAttendance = false,
  });

  /// Latest merged employee profile, attendance records, and sync outbox.
  final DashboardSnapshot snapshot;

  /// `true` while [SyncEngine.syncPending] is draining the outbox.
  final bool isSyncing;

  /// `true` while an attendance check-in/check-out action is executing.
  final bool isRecordingAttendance;

  /// Returns a copy with selectively updated fields.
  DashboardState copyWith({
    DashboardSnapshot? snapshot,
    bool? isSyncing,
    bool? isRecordingAttendance,
  }) {
    return DashboardState(
      snapshot: snapshot ?? this.snapshot,
      isSyncing: isSyncing ?? this.isSyncing,
      isRecordingAttendance:
          isRecordingAttendance ?? this.isRecordingAttendance,
    );
  }
}

/// Provides the remote employee profile data source.
final dashboardRemoteDataSourceProvider = Provider<DashboardRemoteDataSource>(
  (ref) => DashboardRemoteDataSource(ref.watch(apiServiceProvider)),
);

/// Provides the offline-first [DashboardRepository].
final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepositoryImpl(
    clock: ref.watch(companyClockProvider),
    dashboardRemote: ref.watch(dashboardRemoteDataSourceProvider),
    attendanceRemote: ref.watch(attendanceRemoteDataSourceProvider),
    cache: ref.watch(cacheStoreProvider),
    outbox: ref.watch(outboxStoreProvider),
    connectivity: ref.watch(connectivityServiceProvider),
  );
});

/// Coordinates offline-first dashboard loading, reactive connectivity updates,
/// attendance capture, and outbox synchronization.
class DashboardController extends AsyncNotifier<DashboardState> {
  StreamSubscription<bool>? _connectivitySub;

  @override
  Future<DashboardState> build() async {
    final connectivity = ref.watch(connectivityServiceProvider);
    _connectivitySub?.cancel();
    _connectivitySub = connectivity.onOnlineChanged.listen((online) {
      if (online) {
        unawaited(syncNow());
      } else {
        unawaited(reloadFromCache(forceOffline: true));
      }
    });
    ref.onDispose(() {
      _connectivitySub?.cancel();
    });

    final repo = ref.read(dashboardRepositoryProvider);
    final online = await connectivity.isOnline();
    final cached = await repo.loadCachedSnapshot(isOffline: !online);

    if (cached != null) {
      // Stale-while-revalidate: emit SQLite snapshot immediately, then sync.
      unawaited(_syncAndRefreshQuietly());
      return DashboardState(snapshot: cached);
    }

    // Cold start with empty SQLite: await initial remote load.
    final fresh = await repo.refreshFromRemote();
    unawaited(_syncPendingOnly());
    return DashboardState(snapshot: fresh);
  }

  Future<void> _syncAndRefreshQuietly() async {
    await _syncPendingOnly();
    await refresh();
  }

  Future<void> _syncPendingOnly() async {
    try {
      await ref.read(syncEngineProvider).syncPending();
    } catch (_) {}
  }

  /// Refreshes attendance data from the remote API (falling back gracefully to
  /// SQLite when offline or unreachable).
  Future<void> refresh() async {
    final repo = ref.read(dashboardRepositoryProvider);
    try {
      final snapshot = await repo.refreshFromRemote();
      final current = state.value;
      state = AsyncData(
        current != null
            ? current.copyWith(snapshot: snapshot)
            : DashboardState(snapshot: snapshot),
      );
    } catch (e, st) {
      if (!state.hasValue) {
        state = AsyncError(e, st);
      }
    }
  }

  /// Re-reads the current SQLite snapshot and updates UI state immediately.
  Future<void> reloadFromCache({bool? forceOffline}) async {
    final repo = ref.read(dashboardRepositoryProvider);
    final online = forceOffline != null
        ? !forceOffline
        : await ref.read(connectivityServiceProvider).isOnline();
    final cached = await repo.loadCachedSnapshot(isOffline: !online);
    if (cached != null) {
      final current = state.value;
      state = AsyncData(
        current != null
            ? current.copyWith(snapshot: cached)
            : DashboardState(snapshot: cached),
      );
    }
  }

  /// Records a geofenced check-in or check-out through [AttendanceService],
  /// updating reactive button busy state and reloading SQLite immediately.
  Future<AttendanceActionResult> performAttendanceAction(
    AttendanceEventType type,
  ) async {
    final before = state.value;
    if (before != null) {
      state = AsyncData(before.copyWith(isRecordingAttendance: true));
    }

    try {
      final result =
          await ref.read(attendanceServiceProvider).performAction(type);
      await reloadFromCache();
      return result;
    } finally {
      final after = state.value;
      if (after != null) {
        state = AsyncData(after.copyWith(isRecordingAttendance: false));
      }
    }
  }

  /// Triggers an explicit ordered synchronization pass followed by a refresh.
  Future<SyncSummary> syncNow() async {
    final before = state.value;
    if (before != null) {
      state = AsyncData(before.copyWith(isSyncing: true));
    }

    try {
      final summary = await ref.read(syncEngineProvider).syncPending();
      await refresh();
      return summary;
    } finally {
      final after = state.value;
      if (after != null) {
        state = AsyncData(after.copyWith(isSyncing: false));
      }
    }
  }
}

/// Primary dashboard state provider watched by ShiftSync screens.
final dashboardControllerProvider =
    AsyncNotifierProvider<DashboardController, DashboardState>(
  DashboardController.new,
);
