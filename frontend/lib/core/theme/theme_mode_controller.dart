import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `shared_preferences` key holding `system | light | dark` (also read by the web pre-paint script in
/// `web/index.html` under the `flutter.` prefix).
const String themeModePrefKey = 'spenticals.themeMode';

/// Parses a stored value; anything unknown (null, garbage) falls back to following the device.
ThemeMode parseThemeMode(String? value) => switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

String themeModeToString(ThemeMode mode) => switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };

/// Reads the saved mode. Never throws: any failure means "System default".
Future<ThemeMode> loadSavedThemeMode() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return parseThemeMode(prefs.getString(themeModePrefKey));
  } catch (e) {
    debugPrint('Reading the saved theme mode failed: $e');
    return ThemeMode.system;
  }
}

/// The mode read BEFORE the first frame (see `bootstrap()`), so the first frame already has the right theme.
final Provider<ThemeMode> initialThemeModeProvider =
    Provider<ThemeMode>((ref) => ThemeMode.system);

/// Where the mode is saved. Replaceable in tests (for example to simulate a failing disk).
abstract class ThemeModeStore {
  /// Returns true when the value was saved.
  Future<bool> save(ThemeMode mode);
}

class SharedPreferencesThemeModeStore implements ThemeModeStore {
  const SharedPreferencesThemeModeStore();

  @override
  Future<bool> save(ThemeMode mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(themeModePrefKey, themeModeToString(mode));
    } catch (e) {
      debugPrint('Saving the theme mode failed: $e');
      return false;
    }
  }
}

final Provider<ThemeModeStore> themeModeStoreProvider =
    Provider<ThemeModeStore>((ref) => const SharedPreferencesThemeModeStore());

final NotifierProvider<ThemeModeController, ThemeMode> themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

/// The user's appearance choice (default: follow the device). It is a device preference: sign-out does not reset it.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(initialThemeModeProvider);

  /// Applies [mode] immediately and tries to persist it. Returns false when saving failed (the mode still applies
  /// for this session; the UI tells the user it may reset).
  Future<bool> set(ThemeMode mode) async {
    state = mode;
    try {
      return await ref.read(themeModeStoreProvider).save(mode);
    } catch (_) {
      return false;
    }
  }
}
