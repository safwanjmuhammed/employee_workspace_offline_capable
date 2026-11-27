import 'package:flutter/material.dart';

import '../../core/clock/company_clock.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/date_time_formatter.dart';
import '../../feature/attendance/domain/models/attendance.dart';
import '../atom/app_card.dart';
import '../atom/elapsed_timer_text.dart';
import '../atom/status_chip.dart';
import '../molecule/metric_tile.dart';

/// Hero organism presenting today's shift status, check-in/check-out metrics,
/// live elapsed shift timer, geofence radius info, and primary action button.
class TodayAttendanceCard extends StatelessWidget {
  /// Creates a [TodayAttendanceCard].
  const TodayAttendanceCard({
    super.key,
    required this.todayStatus,
    required this.todayRecord,
    required this.officeName,
    required this.geofenceRadiusMeters,
    required this.clock,
    required this.isBusy,
    required this.onCheckIn,
    required this.onCheckOut,
  });

  /// Derived status for today's workday.
  final TodayAttendanceStatus todayStatus;

  /// Merged attendance record for today, or `null` if not yet checked in.
  final AttendanceRecord? todayRecord;

  /// Configured office name displayed under the header.
  final String officeName;

  /// Permitted geofence radius in metres.
  final double geofenceRadiusMeters;

  /// Company-timezone clock.
  final CompanyClock clock;

  /// Disables the primary action button while an attendance tap is in flight.
  final bool isBusy;

  /// Invoked when the user taps **Check In**.
  final VoidCallback onCheckIn;

  /// Invoked when the user taps **Check Out**.
  final VoidCallback onCheckOut;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canCheckIn = todayStatus == TodayAttendanceStatus.notCheckedIn;
    final canCheckOut = todayStatus == TodayAttendanceStatus.checkedIn;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Today's Shift",
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: c.textSecondary,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            '$officeName · ${geofenceRadiusMeters.round()} m radius',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: c.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusChip.today(todayStatus),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Divider(height: 1, color: c.border),
          const SizedBox(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: MetricTile(
                  label: 'Check-In',
                  value: DateTimeFormatter.formatTime(
                    todayRecord?.checkInAtUtc,
                    clock,
                  ),
                  syncStatus: todayRecord?.checkInSyncStatus,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: MetricTile(
                  label: 'Check-Out',
                  value: DateTimeFormatter.formatTime(
                    todayRecord?.checkOutAtUtc,
                    clock,
                  ),
                  syncStatus: todayRecord?.checkOutSyncStatus,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: MetricTile(
                  label: 'Elapsed',
                  valueWidget: ElapsedTimerText(
                    clock: clock,
                    checkInAtUtc: todayRecord?.checkInAtUtc,
                    checkOutAtUtc: todayRecord?.checkOutAtUtc,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isBusy
                  ? null
                  : canCheckIn
                      ? onCheckIn
                      : canCheckOut
                          ? onCheckOut
                          : null,
              icon: isBusy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      canCheckIn
                          ? Icons.login_rounded
                          : canCheckOut
                              ? Icons.logout_rounded
                              : Icons.check_circle_rounded,
                    ),
              label: Text(
                canCheckIn
                    ? 'Check In'
                    : canCheckOut
                        ? 'Check Out'
                        : 'Shift Completed',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
