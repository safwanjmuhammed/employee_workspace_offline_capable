import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../common/atom/status_chip.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../attendance/presentation/screens/attendance_history_screen.dart';
import '../providers/dashboard_providers.dart';
import 'dashboard_screen.dart';

/// Top-level navigation shell hosting the Dashboard and Attendance screens,
/// live connectivity indicator, manual sync trigger, and light/dark theme
/// toggle.
class HomeShell extends ConsumerStatefulWidget {
  /// Creates the [HomeShell].
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tabIndex = 0;

  Future<void> _onSyncPressed() async {
    final summary =
        await ref.read(dashboardControllerProvider.notifier).syncNow();
    if (!mounted) return;
    final msg = summary.syncedCount > 0
        ? 'Synced ${summary.syncedCount} event(s).'
        : summary.rejectedCount > 0
            ? '${summary.rejectedCount} event(s) rejected.'
            : summary.lastError ?? 'Attendance data is up to date.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(dashboardControllerProvider).value;
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final pendingCount = dashboard?.snapshot.pendingCount ?? 0;
    final isOffline = dashboard?.snapshot.isOffline ?? false;
    final isSyncing = dashboard?.isSyncing ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('ShiftSync'),
        actions: [
          if (dashboard != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: StatusChip.connectivity(isOffline: isOffline),
            ),
          IconButton(
            tooltip: 'Sync now',
            onPressed: isSyncing ? null : _onSyncPressed,
            icon: isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
          ),
          IconButton(
            tooltip: isDark ? 'Switch to light theme' : 'Switch to dark theme',
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _tabIndex,
          children: [
            DashboardScreen(
              onOpenHistory: () => setState(() => _tabIndex = 1),
            ),
            const AttendanceHistoryScreen(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pendingCount > 0,
              label: Text('$pendingCount'),
              child: const Icon(Icons.history_rounded),
            ),
            label: 'Attendance',
          ),
        ],
      ),
    );
  }
}
