import 'package:flutter/material.dart';

import '../../core/clock/company_clock.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/date_time_formatter.dart';
import '../../feature/attendance/domain/models/attendance.dart';
import '../atom/app_card.dart';
import '../atom/status_chip.dart';

/// Shared list row rendering a single merged [AttendanceRecord] with formatted
/// check-in/check-out timestamps and sync badge.
class AttendanceRecordTile extends StatelessWidget {
  /// Creates an [AttendanceRecordTile].
  const AttendanceRecordTile({
    super.key,
    required this.record,
    required this.clock,
  });

  /// Daily attendance record to render.
  final AttendanceRecord record;

  /// Company-timezone clock used to format timestamps.
  final CompanyClock clock;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final syncStatus = record.checkOutSyncStatus ?? record.checkInSyncStatus;
    final checkIn = DateTimeFormatter.formatTime(record.checkInAtUtc, clock);
    final checkOut = DateTimeFormatter.formatTime(record.checkOutAtUtc, clock);

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.date,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'In $checkIn  ·  Out $checkOut',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: c.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          if (syncStatus != null) ...[
            const SizedBox(width: AppSpacing.sm),
            StatusChip.sync(syncStatus),
          ],
        ],
      ),
    );
  }
}
