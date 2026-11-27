import 'package:employee_workspace_offline_capable/src/feature/attendance/domain/models/attendance.dart';
import 'package:employee_workspace_offline_capable/src/feature/attendance/domain/rules/attendance_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AttendanceRules', () {
    test('rejects check-out without prior check-in', () {
      final result = AttendanceRules.validateAction(
        type: AttendanceEventType.checkOut,
        currentStatus: TodayAttendanceStatus.notCheckedIn,
      );

      expect(result.isValid, isFalse);
      expect(result.errorMessage, contains('after check-in'));
    });

    test('rejects second check-in on the same day', () {
      final result = AttendanceRules.validateAction(
        type: AttendanceEventType.checkIn,
        currentStatus: TodayAttendanceStatus.checkedIn,
      );

      expect(result.isValid, isFalse);
      expect(result.errorMessage, contains('already checked in'));
    });

    test('permits check-out only when checked in', () {
      final result = AttendanceRules.validateAction(
        type: AttendanceEventType.checkOut,
        currentStatus: TodayAttendanceStatus.checkedIn,
      );

      expect(result.isValid, isTrue);
    });

    test('rejects attendance outside 200 m geofence', () {
      final outside = AttendanceRules.validateGeofence(
        distanceMeters: 245,
        radiusMeters: 200,
      );
      final inside = AttendanceRules.validateGeofence(
        distanceMeters: 180,
        radiusMeters: 200,
      );

      expect(outside.isValid, isFalse);
      expect(inside.isValid, isTrue);
    });

    test('mergeHistoryWithOutbox ignores rejected events and orders newest first',
        () {
      final server = [
        AttendanceRecord(
          date: '2026-11-26',
          checkInAtUtc: DateTime.utc(2026, 11, 26, 4, 0),
          checkOutAtUtc: DateTime.utc(2026, 11, 26, 12, 0),
          checkInSyncStatus: SyncStatus.synced,
          checkOutSyncStatus: SyncStatus.synced,
        ),
      ];
      final outbox = [
        AttendanceEvent(
          seq: 1,
          eventId: 'ev-rejected',
          type: AttendanceEventType.checkIn,
          workDate: '2026-11-27',
          occurredAtUtc: DateTime.utc(2026, 11, 27, 4, 0),
          latitude: 10.0101,
          longitude: 76.3637,
          accuracyMeters: 8,
          syncStatus: SyncStatus.rejected,
          rejectReason: 'Conflict',
          createdAtUtc: DateTime.utc(2026, 11, 27, 4, 0),
        ),
      ];

      final merged = AttendanceRules.mergeHistoryWithOutbox(
        serverRecords: server,
        outboxEvents: outbox,
      );

      expect(merged.length, 1);
      expect(merged.single.date, '2026-11-26');
    });

    test('computeStats calculates logged days and average shift duration', () {
      final records = [
        AttendanceRecord(
          date: '2026-11-26',
          checkInAtUtc: DateTime.utc(2026, 11, 26, 4, 0),
          checkOutAtUtc: DateTime.utc(2026, 11, 26, 12, 0), // 8h
        ),
        AttendanceRecord(
          date: '2026-11-25',
          checkInAtUtc: DateTime.utc(2026, 11, 25, 4, 0),
          checkOutAtUtc: DateTime.utc(2026, 11, 25, 14, 0), // 10h
        ),
        AttendanceRecord(
          date: '2026-11-27',
          checkInAtUtc: DateTime.utc(2026, 11, 27, 4, 0), // active shift
        ),
      ];

      final stats = AttendanceRules.computeStats(records);
      expect(stats.daysRecorded, 3);
      expect(stats.completedShifts, 2);
      expect(stats.averageShiftDuration, const Duration(hours: 9));
    });
  });
}
