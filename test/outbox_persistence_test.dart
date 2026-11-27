import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:employee_workspace_offline_capable/src/core/clock/company_clock.dart';
import 'package:employee_workspace_offline_capable/src/core/db/app_database.dart';
import 'package:employee_workspace_offline_capable/src/core/dio_api_service/api_service.dart';
import 'package:employee_workspace_offline_capable/src/core/sync/sync_engine.dart';
import 'package:employee_workspace_offline_capable/src/feature/attendance/data/datasources/attendance_remote_datasource.dart';
import 'package:employee_workspace_offline_capable/src/feature/attendance/data/datasources/outbox_store.dart';
import 'package:employee_workspace_offline_capable/src/feature/attendance/data/repositories/attendance_repository_impl.dart';
import 'package:employee_workspace_offline_capable/src/feature/attendance/domain/models/attendance.dart';
import 'package:employee_workspace_offline_capable/src/feature/attendance/domain/usecases/attendance_service.dart';
import 'package:employee_workspace_offline_capable/src/feature/dashboard/data/datasources/cache_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/test_fakes.dart';

class _OrderedRecordingAdapter implements HttpClientAdapter {
  _OrderedRecordingAdapter({this.statusToReturn = 201});

  final int statusToReturn;
  final List<String> receivedTypes = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = options.data as Map<String, dynamic>;
    receivedTypes.add(body['type'] as String);

    if (statusToReturn == 409) {
      return ResponseBody.fromString(
        jsonEncode({
          'code': 'ATTENDANCE_EXISTS',
          'message': 'Attendance already recorded on server.',
        }),
        409,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }

    if (statusToReturn == 500) {
      return ResponseBody.fromString(
        jsonEncode({
          'code': 'SERVER_ERROR',
          'message': 'Temporary internal server error.',
        }),
        500,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }

    return ResponseBody.fromString(
      jsonEncode({
        'status': 'accepted',
        'replayed': false,
        'serverEventId': options.headers['Idempotency-Key'],
      }),
      statusToReturn,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  sqfliteFfiInit();

  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('shiftsync_persist_test_');
    dbPath = p.join(tempDir.path, 'persist.db');
  });

  tearDown(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  test('pending check-in and check-out survive restart and sync in order',
      () async {
    final clock = SystemCompanyClock(
      timezoneName: 'Asia/Kolkata',
      nowProvider: () => DateTime.utc(2026, 11, 27, 4, 0),
    );
    final offline = FakeConnectivityService(initialOnline: false);

    // Session 1: create check-in and check-out while offline, then close DB.
    final db1 = await AppDatabase.open(
      customPath: dbPath,
      factory: databaseFactoryFfi,
    );
    final adapter1 = _OrderedRecordingAdapter();
    final outbox1 = OutboxStore(db1);
    final service1 = AttendanceService(
      clock: clock,
      locationService: FakeLocationService(),
      repository: AttendanceRepositoryImpl(
        cache: CacheStore(db1),
        outbox: outbox1,
      ),
      syncEngine: SyncEngine<AttendanceEvent>(
        outbox: outbox1,
        transport: AttendanceRemoteDataSource(
          DioApiService(
            dio: Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
              ..httpClientAdapter = adapter1,
          ),
        ),
        connectivity: offline,
      ),
    );

    expect(
      (await service1.performAction(AttendanceEventType.checkIn)).isSuccess,
      isTrue,
    );
    expect(
      (await service1.performAction(AttendanceEventType.checkOut)).isSuccess,
      isTrue,
    );
    await db1.close();

    // Session 2: reopen DB from disk, come online, and sync.
    final db2 = await AppDatabase.open(
      customPath: dbPath,
      factory: databaseFactoryFfi,
    );
    final outbox2 = OutboxStore(db2);
    expect(await outbox2.pendingCount(), 2);

    final adapter2 = _OrderedRecordingAdapter();
    final online = FakeConnectivityService(initialOnline: true);
    final sync2 = SyncEngine<AttendanceEvent>(
      outbox: outbox2,
      transport: AttendanceRemoteDataSource(
        DioApiService(
          dio: Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
            ..httpClientAdapter = adapter2,
        ),
      ),
      connectivity: online,
    );

    final summary = await sync2.syncPending();
    expect(summary.syncedCount, 2);
    expect(summary.remainingPendingCount, 0);
    expect(adapter2.receivedTypes, ['check_in', 'check_out']);

    final all = await outbox2.getAllEvents();
    expect(all.every((e) => e.syncStatus == SyncStatus.synced), isTrue);
    await db2.close();
    offline.dispose();
    online.dispose();
  });

  test('409 conflict marks outbox event as rejected', () async {
    final db = await AppDatabase.open(
      customPath: dbPath,
      factory: databaseFactoryFfi,
    );
    final outbox = OutboxStore(db);
    await outbox.enqueue(
      AttendanceEvent(
        eventId: 'ev-409',
        type: AttendanceEventType.checkIn,
        workDate: '2026-11-27',
        occurredAtUtc: DateTime.utc(2026, 11, 27, 4, 0),
        latitude: 10.0101,
        longitude: 76.3637,
        accuracyMeters: 10,
        syncStatus: SyncStatus.pending,
        createdAtUtc: DateTime.utc(2026, 11, 27, 4, 0),
      ),
    );

    final adapter = _OrderedRecordingAdapter(statusToReturn: 409);
    final online = FakeConnectivityService(initialOnline: true);
    final sync = SyncEngine<AttendanceEvent>(
      outbox: outbox,
      transport: AttendanceRemoteDataSource(
        DioApiService(
          dio: Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
            ..httpClientAdapter = adapter,
        ),
      ),
      connectivity: online,
    );

    final summary = await sync.syncPending();
    expect(summary.rejectedCount, 1);
    expect(summary.remainingPendingCount, 0);

    final saved = (await outbox.getAllEvents()).single;
    expect(saved.syncStatus, SyncStatus.rejected);
    expect(saved.rejectReason, contains('already recorded'));
    await db.close();
    online.dispose();
  });

  test('transient 500 halts sync immediately to preserve check-in/out order',
      () async {
    final db = await AppDatabase.open(
      customPath: dbPath,
      factory: databaseFactoryFfi,
    );
    final outbox = OutboxStore(db);
    await outbox.enqueue(
      AttendanceEvent(
        eventId: 'ev-in',
        type: AttendanceEventType.checkIn,
        workDate: '2026-11-27',
        occurredAtUtc: DateTime.utc(2026, 11, 27, 4, 0),
        latitude: 10.0101,
        longitude: 76.3637,
        accuracyMeters: 10,
        syncStatus: SyncStatus.pending,
        createdAtUtc: DateTime.utc(2026, 11, 27, 4, 0),
      ),
    );
    await outbox.enqueue(
      AttendanceEvent(
        eventId: 'ev-out',
        type: AttendanceEventType.checkOut,
        workDate: '2026-11-27',
        occurredAtUtc: DateTime.utc(2026, 11, 27, 12, 0),
        latitude: 10.0101,
        longitude: 76.3637,
        accuracyMeters: 10,
        syncStatus: SyncStatus.pending,
        createdAtUtc: DateTime.utc(2026, 11, 27, 12, 0),
      ),
    );

    final adapter = _OrderedRecordingAdapter(statusToReturn: 500);
    final online = FakeConnectivityService(initialOnline: true);
    final sync = SyncEngine<AttendanceEvent>(
      outbox: outbox,
      transport: AttendanceRemoteDataSource(
        DioApiService(
          dio: Dio(BaseOptions(baseUrl: 'http://localhost:8080'))
            ..httpClientAdapter = adapter,
        ),
      ),
      connectivity: online,
    );

    final summary = await sync.syncPending();
    expect(summary.stoppedOnTransientError, isTrue);
    expect(summary.remainingPendingCount, 2);
    // Only check_in was attempted; check_out never overtook it.
    expect(adapter.receivedTypes, ['check_in']);

    await db.close();
    online.dispose();
  });
}
