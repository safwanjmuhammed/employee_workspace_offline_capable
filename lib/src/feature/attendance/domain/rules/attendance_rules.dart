import '../../../../core/location/geo.dart';
import '../models/attendance.dart';

/// Outcome of evaluating a pure domain validation rule.
class RuleResult {
  /// Indicates that the rule passed.
  const RuleResult.ok()
      : isValid = true,
        errorMessage = null;

  /// Indicates that the rule failed with a user-facing [errorMessage].
  const RuleResult.fail(this.errorMessage) : isValid = false;

  /// `true` when the rule is satisfied.
  final bool isValid;

  /// Human-readable reason for failure, or `null` when [isValid] is `true`.
  final String? errorMessage;
}

/// Pure aggregate statistics computed from locally available attendance
/// records without requiring network access.
class AttendanceStats {
  /// Creates an attendance metrics snapshot.
  const AttendanceStats({
    required this.daysRecorded,
    required this.completedShifts,
    required this.averageShiftDuration,
  });

  /// Total distinct workdays containing at least a check-in.
  final int daysRecorded;

  /// Number of shifts having both check-in and check-out timestamps.
  final int completedShifts;

  /// Average duration across [completedShifts], or [Duration.zero] if none.
  final Duration averageShiftDuration;
}

/// Pure, side-effect-free attendance domain policies.
abstract final class AttendanceRules {
  /// Validates whether [type] is permitted given today's [currentStatus].
  static RuleResult validateAction({
    required AttendanceEventType type,
    required TodayAttendanceStatus currentStatus,
  }) {
    switch (type) {
      case AttendanceEventType.checkIn:
        if (currentStatus == TodayAttendanceStatus.checkedIn) {
          return const RuleResult.fail('You have already checked in today.');
        }
        if (currentStatus == TodayAttendanceStatus.checkedOut) {
          return const RuleResult.fail(
            'Attendance is already completed for today.',
          );
        }
        return const RuleResult.ok();

      case AttendanceEventType.checkOut:
        if (currentStatus == TodayAttendanceStatus.notCheckedIn) {
          return const RuleResult.fail(
            'Check-out is only permitted after check-in.',
          );
        }
        if (currentStatus == TodayAttendanceStatus.checkedOut) {
          return const RuleResult.fail('You have already checked out today.');
        }
        return const RuleResult.ok();
    }
  }

  /// Validates that [distanceMeters] lies within [radiusMeters] of the office.
  static RuleResult validateGeofence({
    required double distanceMeters,
    required double radiusMeters,
  }) {
    if (distanceMeters <= radiusMeters) {
      return const RuleResult.ok();
    }
    final distLabel = Geo.formatDistance(distanceMeters);
    return RuleResult.fail(
      'You are $distLabel from the office. '
      'Attendance is permitted only within ${radiusMeters.round()} m.',
    );
  }

  /// Reconciles server-confirmed [serverRecords] with local [outboxEvents].
  ///
  /// Non-rejected outbox events are applied chronologically (`seq ASC`) over
  /// server records so pending and recently synced local taps appear
  /// immediately in today's summary and history.
  static List<AttendanceRecord> mergeHistoryWithOutbox({
    required List<AttendanceRecord> serverRecords,
    required List<AttendanceEvent> outboxEvents,
  }) {
    final byDate = <String, AttendanceRecord>{
      for (final rec in serverRecords) rec.date: rec,
    };

    final ordered = [...outboxEvents]
      ..sort((a, b) => (a.seq ?? 0).compareTo(b.seq ?? 0));

    for (final ev in ordered) {
      if (ev.syncStatus == SyncStatus.rejected) {
        continue;
      }
      final existing = byDate[ev.workDate];
      if (ev.type == AttendanceEventType.checkIn) {
        byDate[ev.workDate] = AttendanceRecord(
          date: ev.workDate,
          checkInAtUtc: ev.occurredAtUtc,
          checkOutAtUtc: existing?.checkOutAtUtc,
          checkInSyncStatus: ev.syncStatus,
          checkOutSyncStatus: existing?.checkOutSyncStatus,
        );
      } else {
        byDate[ev.workDate] = AttendanceRecord(
          date: ev.workDate,
          checkInAtUtc: existing?.checkInAtUtc,
          checkOutAtUtc: ev.occurredAtUtc,
          checkInSyncStatus: existing?.checkInSyncStatus,
          checkOutSyncStatus: ev.syncStatus,
        );
      }
    }

    final merged = byDate.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return merged;
  }

  /// Computes offline-ready summary statistics from merged [records].
  static AttendanceStats computeStats(List<AttendanceRecord> records) {
    var daysRecorded = 0;
    var completedShifts = 0;
    var totalSeconds = 0;

    for (final record in records) {
      if (record.checkInAtUtc != null) {
        daysRecorded++;
      }
      if (record.checkInAtUtc != null && record.checkOutAtUtc != null) {
        final diff = record.checkOutAtUtc!.difference(record.checkInAtUtc!);
        if (!diff.isNegative) {
          completedShifts++;
          totalSeconds += diff.inSeconds;
        }
      }
    }

    final avg = completedShifts == 0
        ? Duration.zero
        : Duration(seconds: totalSeconds ~/ completedShifts);

    return AttendanceStats(
      daysRecorded: daysRecorded,
      completedShifts: completedShifts,
      averageShiftDuration: avg,
    );
  }
}
