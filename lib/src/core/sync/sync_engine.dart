import '../dio_api_service/api_exception.dart';
import '../network/connectivity_service.dart';

/// Contract for any locally queued event eligible for ordered synchronization.
abstract interface class SyncableEvent {
  /// Client-generated UUID used as the idempotency key across retries.
  String get eventId;
}

/// Persistent FIFO queue abstraction consumed by [SyncEngine].
abstract interface class SyncOutbox<T extends SyncableEvent> {
  /// Returns all pending events ordered strictly from oldest to newest.
  Future<List<T>> getPendingInOrder();

  /// Returns the count of events still awaiting synchronization.
  Future<int> pendingCount();

  /// Marks the event identified by [eventId] as synchronized.
  Future<void> markSynced(String eventId);

  /// Permanently marks the event identified by [eventId] as rejected with
  /// [reason] (e.g. HTTP 409 conflict or HTTP 422 validation failure).
  Future<void> markRejected(String eventId, String reason);

  /// Increments retry attempts and stores the latest transient [error].
  Future<void> recordAttemptFailure(String eventId, String error);
}

/// Remote transport abstraction invoked by [SyncEngine] for each queued event.
abstract interface class SyncTransport<T extends SyncableEvent> {
  /// Delivers [event] to the remote API with its idempotency identifier.
  Future<void> submit(T event);
}

/// Result summary emitted after a [SyncEngine.syncPending] execution.
class SyncSummary {
  /// Creates a synchronization outcome summary.
  const SyncSummary({
    required this.syncedCount,
    required this.rejectedCount,
    required this.remainingPendingCount,
    required this.stoppedOnTransientError,
    this.lastError,
  });

  /// Number of events confirmed by the server in this pass.
  final int syncedCount;

  /// Number of events permanently rejected by the server (`409`/`422`).
  final int rejectedCount;

  /// Number of events still pending after this pass.
  final int remainingPendingCount;

  /// `true` if draining halted early due to a transient failure (offline,
  /// timeout, or 5xx) to preserve strict event ordering.
  final bool stoppedOnTransientError;

  /// Most recent error message encountered during this pass, if any.
  final String? lastError;
}

/// Single-flight FIFO synchronization engine that drains [outbox] through
/// [transport] strictly in sequence order.
///
/// Concurrent calls to [syncPending] coalesce onto the active run to prevent
/// duplicate in-flight submissions.
class SyncEngine<T extends SyncableEvent> {
  /// Creates a [SyncEngine] wired to abstract [outbox], [transport], and
  /// [connectivity] collaborators.
  SyncEngine({
    required this.outbox,
    required this.transport,
    required this.connectivity,
  });

  /// Local persistent outbox store.
  final SyncOutbox<T> outbox;

  /// Remote submission transport.
  final SyncTransport<T> transport;

  /// Network availability monitor.
  final ConnectivityService connectivity;

  Future<SyncSummary>? _inFlight;

  /// Whether a synchronization pass is currently executing.
  bool get isSyncing => _inFlight != null;

  /// Drains pending events in strict FIFO order.
  ///
  /// If a sync pass is already running, returns the active [Future] instead of
  /// launching a concurrent pass.
  Future<SyncSummary> syncPending() {
    return _inFlight ??= _run().whenComplete(() {
      _inFlight = null;
    });
  }

  Future<SyncSummary> _run() async {
    final pending = await outbox.getPendingInOrder();
    if (pending.isEmpty) {
      return const SyncSummary(
        syncedCount: 0,
        rejectedCount: 0,
        remainingPendingCount: 0,
        stoppedOnTransientError: false,
      );
    }

    if (!await connectivity.isOnline()) {
      return SyncSummary(
        syncedCount: 0,
        rejectedCount: 0,
        remainingPendingCount: pending.length,
        stoppedOnTransientError: true,
        lastError: 'Device is offline.',
      );
    }

    var synced = 0;
    var rejected = 0;
    var stoppedTransient = false;
    String? lastError;

    for (final event in pending) {
      try {
        await transport.submit(event);
        await outbox.markSynced(event.eventId);
        synced++;
      } on ApiException catch (e) {
        if (e.kind == ApiErrorKind.conflict ||
            e.kind == ApiErrorKind.validation) {
          await outbox.markRejected(event.eventId, e.message);
          rejected++;
          lastError = e.message;
        } else {
          // Transient error (offline, timeout, 5xx, network): stop immediately
          // so a subsequent event (e.g. check_out) never overtakes an earlier
          // event (e.g. check_in).
          await outbox.recordAttemptFailure(event.eventId, e.message);
          stoppedTransient = true;
          lastError = e.message;
          break;
        }
      } catch (e) {
        await outbox.recordAttemptFailure(event.eventId, e.toString());
        stoppedTransient = true;
        lastError = e.toString();
        break;
      }
    }

    final remaining = await outbox.pendingCount();
    return SyncSummary(
      syncedCount: synced,
      rejectedCount: rejected,
      remainingPendingCount: remaining,
      stoppedOnTransientError: stoppedTransient,
      lastError: lastError,
    );
  }
}
