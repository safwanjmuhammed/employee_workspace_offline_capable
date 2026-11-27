import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/app.dart';
import 'src/core/clock/company_clock.dart';
import 'src/core/db/app_database.dart';
import 'src/core/di/core_providers.dart';
import 'src/core/theme/theme_controller.dart';

/// Bootstraps timezone data and local SQLite persistence before launching
/// [ShiftSyncApp].
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemCompanyClock.ensureTimezoneInitialized();

  final database = await AppDatabase.open();

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        themePreferenceStoreProvider.overrideWithValue(
          SqliteThemePreferenceStore(database),
        ),
      ],
      child: const ShiftSyncApp(),
    ),
  );
}
