import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/core_providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/date_time_formatter.dart';
import '../../feature/dashboard/presentation/providers/dashboard_providers.dart';

/// Reactive status banner displayed whenever the app is offline, has pending
/// outbox items, or has server-rejected events requiring attention.
class SyncStatusBar extends ConsumerWidget {
  /// Creates a [SyncStatusBar] driven by [state].
  const SyncStatusBar({super.key, required this.state});

  /// Current immutable dashboard state.
  final DashboardState state;

  Future<void> _onSyncNow(BuildContext context, WidgetRef ref) async {
    final summary =
        await ref.read(dashboardControllerProvider.notifier).syncNow();
    if (!context.mounted) return;
    final msg = summary.syncedCount > 0
        ? 'Synced ${summary.syncedCount} event(s).'
        : summary.rejectedCount > 0
            ? '${summary.rejectedCount} event(s) rejected by server.'
            : summary.lastError ?? 'Everything is up to date.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = state.snapshot;
    final showBanner =
        snap.isOffline || snap.pendingCount > 0 || snap.rejectedCount > 0;
    if (!showBanner) return const SizedBox.shrink();

    final c = context.colors;
    final clock = ref.watch(companyClockProvider);
    final updatedLabel =
        DateTimeFormatter.formatShortTime24(snap.lastUpdatedUtc, clock);

    final (fg, bg, icon) = snap.isOffline
        ? (c.warning, c.warningSurface, Icons.cloud_off_rounded)
        : snap.rejectedCount > 0
            ? (c.danger, c.dangerSurface, Icons.error_outline_rounded)
            : (c.accent, c.accent.withValues(alpha: 0.12), Icons.sync_rounded);

    final parts = <String>[
      if (snap.isOffline) 'Offline · updated $updatedLabel',
      if (snap.pendingCount > 0) '${snap.pendingCount} pending sync',
      if (snap.rejectedCount > 0) '${snap.rejectedCount} rejected',
    ];

    return Material(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: fg),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                parts.join(' • '),
                style: TextStyle(
                  color: fg,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: state.isSyncing ? null : () => _onSyncNow(context, ref),
              icon: state.isSyncing
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fg,
                      ),
                    )
                  : Icon(Icons.sync_rounded, size: 16, color: fg),
              label: const Text('Sync Now'),
              style: TextButton.styleFrom(
                foregroundColor: fg,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
