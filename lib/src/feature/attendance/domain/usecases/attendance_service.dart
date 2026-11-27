import 'package:uuid/uuid.dart';

import '../../../../core/clock/company_clock.dart';
import '../../../../core/location/geo.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/sync/sync_engine.dart';
import '../models/attendance.dart';
import '../repositories/attendance_repository.dart';
import '../rules/attendance_rules.dart';

/// Enumerated outcomes returned by [AttendanceService.performAction].
enum AttendanceActionOutcome {
  /// Event was persisted locally and synchronization was attempted.
  success,

  /// Rejected locally by [AttendanceRules.validateAction] or unique constraint.
  ruleRejected,

  /// User denied location permission.
  permissionDenied,

  /// User permanently denied location permission; OS app settings needed.
  permissionPermanentlyDenied,

  /// Device GPS / location service is disabled.
  locationServiceDisabled,

  /// Location fix could not be acquired.
  locationUnavailable,

  /// Current position lies outside the office geofence radius.
  outsideGeofence,

  /// Another attendance action is already executing.
  alreadyInFlight,
}

/// Structured result of an attendance check-in or check-out attempt.
class AttendanceActionResult {
  /// Creates an attendance action result.
  const AttendanceActionResult({
    required this.outcome,
    this.message,
    this.event,
    this.syncSummary,
  });

  /// Categorized outcome for UI feedback handling.
  final AttendanceActionOutcome outcome;

  /// Human-readable status or error message.
  final String? message;

  /// Persisted outbox event when [outcome] is [AttendanceActionOutcome.success].
  final AttendanceEvent? event;

  /// Summary of the best-effort sync pass triggered after enqueueing.
  final SyncSummary? syncSummary;

  /// Whether the attendance event was recorded successfully.
  bool get isSuccess => outcome == AttendanceActionOutcome.success;
}

/// Application use case coordinating attendance validation, geofence
/// verification, local outbox persistence, and best-effort synchronization.
///
/// Every valid action follows a single local-first write path: persist to the
/// SQLite outbox first with a client-generated UUID `eventId`, then trigger
/// [SyncEngine.syncPending].
class AttendanceService {
  /// Creates an [AttendanceService] with injected domain and core collaborators.
  AttendanceService({
    required this.clock,
    required this.locationService,
    required this.repository,
    required this.syncEngine,
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  /// Company-timezone clock.
  final CompanyClock clock;

  /// Platform GPS location service.
  final LocationService locationService;

  /// Attendance persistence contract.
  final AttendanceRepository repository;

  /// Ordered FIFO sync engine.
  final SyncEngine<AttendanceEvent> syncEngine;

  final Uuid _uuid;
  bool _inFlight = false;

  /// Validates and records a check-in or check-out [type].
  Future<AttendanceActionResult> performAction(AttendanceEventType type) async {
    if (_inFlight) {
      return const AttendanceActionResult(
        outcome: AttendanceActionOutcome.alreadyInFlight,
        message: 'An attendance action is already in progress.',
      );
    }

    _inFlight = true;
    try {
      final office = await repository.getOfficeConfig();
      final today = clock.todayWorkDate();
      final currentStatus = await repository.getTodayStatus(today);

      final ruleCheck = AttendanceRules.validateAction(
        type: type,
        currentStatus: currentStatus,
      );
      if (!ruleCheck.isValid) {
        return AttendanceActionResult(
          outcome: AttendanceActionOutcome.ruleRejected,
          message: ruleCheck.errorMessage,
        );
      }

      final locResult = await locationService.getCurrentLocation();

      switch (locResult) {
        case LocationPermissionDenied():
          return const AttendanceActionResult(
            outcome: AttendanceActionOutcome.permissionDenied,
            message:
                'Location permission is required to verify you are at the office.',
          );
        case LocationPermissionPermanentlyDenied():
          return const AttendanceActionResult(
            outcome: AttendanceActionOutcome.permissionPermanentlyDenied,
            message:
                'Location permission is permanently denied. Enable it in App Settings.',
          );
        case LocationServiceDisabled():
          return const AttendanceActionResult(
            outcome: AttendanceActionOutcome.locationServiceDisabled,
            message:
                'Location services are turned off. Enable GPS to continue.',
          );
        case LocationUnavailable(:final reason):
          return AttendanceActionResult(
            outcome: AttendanceActionOutcome.locationUnavailable,
            message: reason ?? 'Unable to determine your current GPS location.',
          );
        case LocationSuccess(:final point):
          final distance = Geo.distanceMeters(
            lat1: point.latitude,
            lng1: point.longitude,
            lat2: office.latitude,
            lng2: office.longitude,
          );
          final geofenceCheck = AttendanceRules.validateGeofence(
            distanceMeters: distance,
            radiusMeters: office.radiusMeters,
          );
          if (!geofenceCheck.isValid) {
            return AttendanceActionResult(
              outcome: AttendanceActionOutcome.outsideGeofence,
              message: geofenceCheck.errorMessage,
            );
          }

          final nowUtc = clock.nowUtc();
          final event = AttendanceEvent(
            eventId: _uuid.v4(),
            type: type,
            workDate: today,
            occurredAtUtc: nowUtc,
            latitude: point.latitude,
            longitude: point.longitude,
            accuracyMeters: point.accuracyMeters,
            syncStatus: SyncStatus.pending,
            createdAtUtc: nowUtc,
          );

          try {
            final saved = await repository.enqueueEvent(event);
            final summary = await syncEngine.syncPending();
            return AttendanceActionResult(
              outcome: AttendanceActionOutcome.success,
              event: saved,
              syncSummary: summary,
              message: summary.remainingPendingCount == 0
                  ? '${type.label} recorded and synced.'
                  : '${type.label} saved offline (Pending Sync).',
            );
          } on DuplicateLocalEventException catch (e) {
            return AttendanceActionResult(
              outcome: AttendanceActionOutcome.ruleRejected,
              message: e.message,
            );
          }
      }
    } finally {
      _inFlight = false;
    }
  }
}
