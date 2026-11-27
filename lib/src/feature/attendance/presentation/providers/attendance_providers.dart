import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/core_providers.dart';
import '../../../../core/sync/sync_engine.dart';
import '../../../dashboard/data/datasources/cache_store.dart';
import '../../data/datasources/attendance_remote_datasource.dart';
import '../../data/datasources/outbox_store.dart';
import '../../data/repositories/attendance_repository_impl.dart';
import '../../domain/models/attendance.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../../domain/usecases/attendance_service.dart';

/// Provides the read-through SQLite [CacheStore].
final cacheStoreProvider = Provider<CacheStore>((ref) {
  return CacheStore(ref.watch(databaseProvider));
});

/// Provides the SQLite-backed FIFO [OutboxStore].
final outboxStoreProvider = Provider<OutboxStore>((ref) {
  return OutboxStore(ref.watch(databaseProvider));
});

/// Provides the attendance REST data source (also implementing [SyncTransport]).
final attendanceRemoteDataSourceProvider = Provider<AttendanceRemoteDataSource>(
  (ref) => AttendanceRemoteDataSource(ref.watch(apiServiceProvider)),
);

/// Provides the concrete [AttendanceRepository].
final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepositoryImpl(
    cache: ref.watch(cacheStoreProvider),
    outbox: ref.watch(outboxStoreProvider),
  );
});

/// Provides the single-flight FIFO [SyncEngine] for [AttendanceEvent] items.
final syncEngineProvider = Provider<SyncEngine<AttendanceEvent>>((ref) {
  return SyncEngine<AttendanceEvent>(
    outbox: ref.watch(outboxStoreProvider),
    transport: ref.watch(attendanceRemoteDataSourceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
  );
});

/// Provides the [AttendanceService] use case.
final attendanceServiceProvider = Provider<AttendanceService>((ref) {
  return AttendanceService(
    clock: ref.watch(companyClockProvider),
    locationService: ref.watch(locationServiceProvider),
    repository: ref.watch(attendanceRepositoryProvider),
    syncEngine: ref.watch(syncEngineProvider),
  );
});
