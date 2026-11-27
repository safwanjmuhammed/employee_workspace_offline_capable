import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../feature/attendance/domain/models/attendance.dart';

/// Semantic tone used by [StatusChip] to resolve light/dark theme colors from
/// [AppColorTokens].
enum StatusTone {
  /// Positive / synchronized / active state.
  success,

  /// Attention / pending-sync / offline state.
  warning,

  /// Failure / rejected state.
  danger,

  /// Accent / completed state.
  accent,

  /// Inactive / neutral state.
  neutral,
}

/// Compact pill badge rendering a semantic [label], optional [icon], and
/// theme-aware [tone] colors.
class StatusChip extends StatelessWidget {
  /// Creates a [StatusChip] with explicit [label], [tone], and optional [icon].
  const StatusChip({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  /// Creates a badge representing an outbox [SyncStatus].
  factory StatusChip.sync(SyncStatus status) {
    return switch (status) {
      SyncStatus.pending => const StatusChip(
        label: 'Pending Sync',
        tone: StatusTone.warning,
        icon: Icons.schedule_rounded,
      ),
      SyncStatus.synced => const StatusChip(
        label: 'Synced',
        tone: StatusTone.success,
        icon: Icons.cloud_done_outlined,
      ),
      SyncStatus.rejected => const StatusChip(
        label: 'Rejected',
        tone: StatusTone.danger,
        icon: Icons.error_outline_rounded,
      ),
    };
  }

  /// Creates a badge representing today's [TodayAttendanceStatus].
  factory StatusChip.today(TodayAttendanceStatus status) {
    return switch (status) {
      TodayAttendanceStatus.notCheckedIn => const StatusChip(
        label: 'Not Checked In',
        tone: StatusTone.neutral,
        icon: Icons.radio_button_unchecked_rounded,
      ),
      TodayAttendanceStatus.checkedIn => const StatusChip(
        label: 'Checked In',
        tone: StatusTone.success,
        icon: Icons.login_rounded,
      ),
      TodayAttendanceStatus.checkedOut => const StatusChip(
        label: 'Checked Out',
        tone: StatusTone.accent,
        icon: Icons.check_circle_outline_rounded,
      ),
    };
  }

  /// Creates a compact Online / Offline connectivity indicator.
  factory StatusChip.connectivity({required bool isOffline}) {
    return isOffline
        ? const StatusChip(
            label: 'Offline',
            tone: StatusTone.warning,
            icon: Icons.cloud_off_rounded,
          )
        : const StatusChip(
            label: 'Online',
            tone: StatusTone.success,
            icon: Icons.wifi_rounded,
          );
  }

  /// Short human-readable badge text.
  final String label;

  /// Semantic visual tone resolved through [AppColorTokens].
  final StatusTone tone;

  /// Optional leading icon.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (fg, bg) = switch (tone) {
      StatusTone.success => (c.success, c.successSurface),
      StatusTone.warning => (c.warning, c.warningSurface),
      StatusTone.danger => (c.danger, c.dangerSurface),
      StatusTone.accent => (c.accent, c.accent.withValues(alpha: 0.12)),
      StatusTone.neutral => (c.neutral, c.neutralSurface),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
