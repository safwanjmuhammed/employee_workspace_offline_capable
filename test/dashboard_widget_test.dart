import 'dart:async';

import 'package:employee_workspace_offline_capable/src/app.dart';
import 'package:employee_workspace_offline_capable/src/core/clock/company_clock.dart';
import 'package:employee_workspace_offline_capable/src/core/di/core_providers.dart';
import 'package:employee_workspace_offline_capable/src/core/theme/theme_controller.dart';
import 'package:employee_workspace_offline_capable/src/feature/attendance/domain/models/attendance.dart';
import 'package:employee_workspace_offline_capable/src/feature/dashboard/domain/models/dashboard_snapshot.dart';
import 'package:employee_workspace_offline_capable/src/feature/dashboard/domain/models/employee.dart';
import 'package:employee_workspace_offline_capable/src/feature/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _LoadingController extends DashboardController {
  @override
  Future<DashboardState> build() => Completer<DashboardState>().future;
}

class _PendingSyncController extends DashboardController {
  @override
  Future<DashboardState> build() async {
    return DashboardState(
      snapshot: DashboardSnapshot(
        employee: const Employee(
          id: 'EMP-1024',
          name: 'Jacob Mathew',
          department: 'Engineering',
          designation: 'Software Engineer',
          companyName: 'ShiftSync Labs',
          companyTimezone: 'Asia/Kolkata',
          office: OfficeConfig(
            name: 'ShiftSync HQ',
            latitude: 10.0101,
            longitude: 76.3637,
            radiusMeters: 200,
          ),
        ),
        mergedRecords: [
          AttendanceRecord(
            date: '2026-11-27',
            checkInAtUtc: DateTime.utc(2026, 11, 27, 4, 0),
            checkInSyncStatus: SyncStatus.pending,
          ),
        ],
        outboxEvents: [
          AttendanceEvent(
            seq: 1,
            eventId: 'ev-1',
            type: AttendanceEventType.checkIn,
            workDate: '2026-11-27',
            occurredAtUtc: DateTime.utc(2026, 11, 27, 4, 0),
            latitude: 10.0101,
            longitude: 76.3637,
            accuracyMeters: 10,
            syncStatus: SyncStatus.pending,
            createdAtUtc: DateTime.utc(2026, 11, 27, 4, 0),
          ),
        ],
        lastUpdatedUtc: DateTime.utc(2026, 11, 27, 4, 0),
        isOffline: true,
      ),
    );
  }
}

void main() {
  testWidgets('Dashboard renders loading state cleanly', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          companyClockProvider.overrideWithValue(
            SystemCompanyClock(
              timezoneName: 'Asia/Kolkata',
              nowProvider: () => DateTime.utc(2026, 11, 27, 5, 0),
            ),
          ),
          dashboardControllerProvider.overrideWith(_LoadingController.new),
        ],
        child: const ShiftSyncApp(),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Loading dashboard...'), findsOneWidget);
  });

  testWidgets('Dashboard renders offline, Pending Sync UI, and toggles theme',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          companyClockProvider.overrideWithValue(
            SystemCompanyClock(
              timezoneName: 'Asia/Kolkata',
              nowProvider: () => DateTime.utc(2026, 11, 27, 5, 0),
            ),
          ),
          dashboardControllerProvider.overrideWith(_PendingSyncController.new),
        ],
        child: const ShiftSyncApp(),
      ),
    );

    await tester.pump();
    await tester.pump();

    expect(find.text('ShiftSync'), findsOneWidget);
    expect(find.text('Jacob Mathew'), findsOneWidget);
    expect(find.textContaining('1 pending sync'), findsOneWidget);
    expect(find.text('Pending Sync'), findsWidgets);
    expect(find.text('Sync Now'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Toggle theme from light to dark via the AppBar button.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ShiftSyncApp)),
    );
    expect(container.read(themeModeProvider), ThemeMode.light);

    await tester.tap(find.byTooltip('Switch to dark theme'));
    await tester.pumpAndSettle();

    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(tester.takeException(), isNull);
  });
}
