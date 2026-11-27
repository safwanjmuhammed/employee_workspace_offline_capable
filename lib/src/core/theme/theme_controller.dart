import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Persistence contract for storing the user's preferred [ThemeMode].
abstract interface class ThemePreferenceStore {
  /// Reads the persisted [ThemeMode], or `null` if none has been saved yet.
  Future<ThemeMode?> readThemeMode();

  /// Persists [mode] locally so it survives application restarts.
  Future<void> saveThemeMode(ThemeMode mode);
}

/// Manages the application's active [ThemeMode] with optional persistence.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    _hydrate();
    return ThemeMode.light;
  }

  Future<void> _hydrate() async {
    final store = ref.read(themePreferenceStoreProvider);
    final saved = await store.readThemeMode();
    if (saved != null) {
      state = saved;
    }
  }

  /// Toggles between [ThemeMode.light] and [ThemeMode.dark] and persists the
  /// selection locally.
  Future<void> toggle() async {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    await ref.read(themePreferenceStoreProvider).saveThemeMode(next);
  }

  /// Explicitly sets [mode] and persists the selection locally.
  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await ref.read(themePreferenceStoreProvider).saveThemeMode(mode);
  }
}

/// Provides the [ThemePreferenceStore] implementation.
///
/// Overridden in `core_providers.dart` with the SQLite-backed store, and
/// easily overridden with an in-memory store in tests.
final themePreferenceStoreProvider = Provider<ThemePreferenceStore>((ref) {
  return _InMemoryThemePreferenceStore();
});

/// Reactive provider exposing the active [ThemeMode].
final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

class _InMemoryThemePreferenceStore implements ThemePreferenceStore {
  ThemeMode? _mode;

  @override
  Future<ThemeMode?> readThemeMode() async => _mode;

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    _mode = mode;
  }
}
