import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../common/atom/app_card.dart';
import '../../../../common/molecule/stat_card.dart';
import '../../../../common/molecule/sync_status_bar.dart';
import '../../../../common/organism/attendance_record_tile.dart';
import '../../../../common/organism/today_attendance_card.dart';
import '../../../../core/clock/company_clock.dart';
import '../../../../core/di/core_providers.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/date_time_formatter.dart';
import '../../../attendance/domain/models/attendance.dart';
import '../../../attendance/domain/rules/attendance_rules.dart';
import '../../../attendance/domain/usecases/attendance_service.dart';
import '../../domain/models/employee.dart';
import '../providers/dashboard_providers.dart';

/// Primary dashboard displaying employee identity, today's shift controls,
/// offline attendance metrics, and the latest five attendance records.
class DashboardScreen extends ConsumerWidget {
  /// Creates a [DashboardScreen].
  const DashboardScreen({super.key, required this.onOpenHistory});

  /// Navigates to the full attendance history and sync queue tab.
  final VoidCallback onOpenHistory;

  Future<void> _handleAttendance(
    BuildContext context,
    WidgetRef ref,
    AttendanceEventType type,
  ) async {
    final result = await ref
        .read(dashboardControllerProvider.notifier)
        .performAttendanceAction(type);
    if (!context.mounted) return;
    _showActionFeedback(context, ref, result);
  }

  void _showActionFeedback(
    BuildContext context,
    WidgetRef ref,
    AttendanceActionResult result,
  ) {
    final message = result.message ?? 'Done';
    if (result.outcome == AttendanceActionOutcome.permissionPermanentlyDenied) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(
            label: 'Settings',
            onPressed: () => ref.read(locationServiceProvider).openAppSettings(),
          ),
        ),
      );
      return;
    }

    if (result.outcome == AttendanceActionOutcome.locationServiceDisabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(
            label: 'Enable GPS',
            onPressed: () =>
                ref.read(locationServiceProvider).openLocationSettings(),
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(dashboardControllerProvider);
    final clock = ref.watch(companyClockProvider);

    return asyncState.when(
      loading: () => _LoadingView(colors: context.colors),
      error: (err, _) => _ErrorView(
        message: err.toString(),
        onRetry: () => ref.read(dashboardControllerProvider.notifier).refresh(),
      ),
      data: (dashboardState) => _DashboardContent(
        state: dashboardState,
        clock: clock,
        onRefresh: () =>
            ref.read(dashboardControllerProvider.notifier).refresh(),
        onOpenHistory: onOpenHistory,
        onCheckIn: () =>
            _handleAttendance(context, ref, AttendanceEventType.checkIn),
        onCheckOut: () =>
            _handleAttendance(context, ref, AttendanceEventType.checkOut),
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.state,
    required this.clock,
    required this.onRefresh,
    required this.onOpenHistory,
    required this.onCheckIn,
    required this.onCheckOut,
  });

  final DashboardState state;
  final CompanyClock clock;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenHistory;
  final VoidCallback onCheckIn;
  final VoidCallback onCheckOut;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final snap = state.snapshot;
    final todayDate = clock.todayWorkDate();
    final todayRecord = snap.todayRecord(todayDate);
    final todayStatus =
        todayRecord?.todayStatus ?? TodayAttendanceStatus.notCheckedIn;
    final stats = AttendanceRules.computeStats(snap.mergedRecords);

    return Column(
      children: [
        SyncStatusBar(state: state),
        Expanded(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                _EmployeeHeaderCard(employee: snap.employee),
                const SizedBox(height: AppSpacing.md),
                TodayAttendanceCard(
                  todayStatus: todayStatus,
                  todayRecord: todayRecord,
                  officeName: snap.employee.office.name,
                  geofenceRadiusMeters: snap.employee.office.radiusMeters,
                  clock: clock,
                  isBusy: state.isRecordingAttendance,
                  onCheckIn: onCheckIn,
                  onCheckOut: onCheckOut,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                        icon: Icons.calendar_today_outlined,
                        label: 'Days Logged',
                        value: '${stats.daysRecorded}',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: StatCard(
                        icon: Icons.timelapse_rounded,
                        label: 'Avg Shift',
                        value: DateTimeFormatter.formatHoursMinutes(
                          stats.averageShiftDuration,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: StatCard(
                        icon: snap.pendingCount > 0
                            ? Icons.sync_problem_rounded
                            : Icons.cloud_done_outlined,
                        label: 'Sync Queue',
                        value: '${snap.pendingCount}',
                        accentColor:
                            snap.pendingCount > 0 ? c.warning : c.success,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent Activity',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextButton(
                      onPressed: onOpenHistory,
                      child: const Text('View All'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                if (snap.latestFiveRecords.isEmpty)
                  AppCard(
                    child: Center(
                      child: Text(
                        'No attendance records yet.',
                        style: TextStyle(color: c.textSecondary),
                      ),
                    ),
                  )
                else
                  ...snap.latestFiveRecords.map(
                    (rec) => AttendanceRecordTile(record: rec, clock: clock),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _EmployeeHeaderCard extends StatelessWidget {
  const _EmployeeHeaderCard({required this.employee});

  final Employee employee;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initials = employee.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();

    return AppCard(
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: c.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            alignment: Alignment.center,
            child: Text(
              initials.isEmpty ? 'E' : initials,
              style: TextStyle(
                color: c.accent,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  employee.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${employee.id} · ${employee.department}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: c.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${employee.companyName} · ${employee.companyTimezone}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView({required this.colors});

  final AppColorTokens colors;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Loading dashboard...',
              style: TextStyle(color: colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: c.danger),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Unable to load dashboard',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: c.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: c.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: 160,
              child: FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
