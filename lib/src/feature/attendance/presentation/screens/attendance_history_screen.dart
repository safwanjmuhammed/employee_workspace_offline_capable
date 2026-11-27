import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../common/atom/app_card.dart';
import '../../../../common/atom/status_chip.dart';
import '../../../../common/molecule/sync_status_bar.dart';
import '../../../../common/organism/attendance_record_tile.dart';
import '../../../../core/clock/company_clock.dart';
import '../../../../core/di/core_providers.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/date_time_formatter.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../domain/models/attendance.dart';

/// Displays the full merged attendance log alongside the persistent local
/// synchronization queue (`Pending Sync`, `Synced`, and `Rejected` events).
class AttendanceHistoryScreen extends ConsumerWidget {
  /// Creates an [AttendanceHistoryScreen].
  const AttendanceHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(dashboardControllerProvider);
    final clock = ref.watch(companyClockProvider);

    return asyncState.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(err.toString(), textAlign: TextAlign.center),
        ),
      ),
      data: (dashboardState) {
        final snap = dashboardState.snapshot;
        return DefaultTabController(
          length: 2,
          child: Column(
            children: [
              SyncStatusBar(state: dashboardState),
              const TabBar(
                tabs: [
                  Tab(text: 'Attendance Log'),
                  Tab(text: 'Sync Queue'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _HistoryList(records: snap.mergedRecords, clock: clock),
                    _OutboxList(events: snap.outboxEvents, clock: clock),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.records, required this.clock});

  final List<AttendanceRecord> records;
  final CompanyClock clock;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (records.isEmpty) {
      return Center(
        child: Text(
          'No attendance records yet.',
          style: TextStyle(color: c.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: records.length,
      itemBuilder: (context, index) {
        return AttendanceRecordTile(record: records[index], clock: clock);
      },
    );
  }
}

class _OutboxList extends StatelessWidget {
  const _OutboxList({required this.events, required this.clock});

  final List<AttendanceEvent> events;
  final CompanyClock clock;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (events.isEmpty) {
      return Center(
        child: Text(
          'No local check-in or check-out events queued yet.',
          style: TextStyle(color: c.textSecondary),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: events.length,
      itemBuilder: (context, index) {
        final ev = events[index];
        final timeStr = DateTimeFormatter.formatDateTime(
          ev.occurredAtUtc,
          clock,
        );
        return AppCard(
          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${ev.type.label} · ${ev.workDate}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  StatusChip.sync(ev.syncStatus),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Captured $timeStr',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: c.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Key: ${ev.eventId}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: c.textSecondary,
                  fontFamily: 'monospace',
                  fontSize: 11,
                ),
              ),
              if (ev.rejectReason != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Rejected: ${ev.rejectReason}',
                  style: TextStyle(
                    color: c.danger,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ] else if (ev.lastError != null &&
                  ev.syncStatus == SyncStatus.pending) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Attempt ${ev.attempts}: ${ev.lastError}',
                  style: TextStyle(
                    color: c.warning,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
