import 'dart:io';

import 'package:employee_workspace_offline_capable/src/core/db/app_database.dart';
import 'package:employee_workspace_offline_capable/src/core/theme/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('ThemeModeController toggles and persists theme mode in SQLite',
      () async {
    final tempDir =
        await Directory.systemTemp.createTemp('shiftsync_theme_test_');
    final dbPath = p.join(tempDir.path, 'theme.db');

    final db1 = await AppDatabase.open(
      customPath: dbPath,
      factory: databaseFactoryFfi,
    );
    final container1 = ProviderContainer(
      overrides: [
        themePreferenceStoreProvider.overrideWithValue(
          SqliteThemePreferenceStore(db1),
        ),
      ],
    );

    expect(container1.read(themeModeProvider), ThemeMode.light);
    await container1.read(themeModeProvider.notifier).toggle();
    expect(container1.read(themeModeProvider), ThemeMode.dark);

    container1.dispose();
    await db1.close();

    // Reopen database and verify dark mode hydrates across restart.
    final db2 = await AppDatabase.open(
      customPath: dbPath,
      factory: databaseFactoryFfi,
    );
    final container2 = ProviderContainer(
      overrides: [
        themePreferenceStoreProvider.overrideWithValue(
          SqliteThemePreferenceStore(db2),
        ),
      ],
    );

    container2.read(themeModeProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(container2.read(themeModeProvider), ThemeMode.dark);

    container2.dispose();
    await db2.close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });
}
