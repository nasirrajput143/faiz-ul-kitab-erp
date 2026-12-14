import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';

/// Phase 7E: persisted UI preferences (language + theme) in
/// shared_preferences. Loaded in main() before runApp so the first frame
/// already has the right language/theme (no flash of the wrong one).
class AppPreferences {
  AppPreferences._();

  static const String languageKey = 'app_language';
  static const String themeModeKey = 'app_theme_mode';

  /// First-run defaults: English (no surprise for existing users) and
  /// the system theme, matching the app's previous behaviour.
  static const AppLanguage defaultLanguage = AppLanguage.en;
  static const ThemeMode defaultThemeMode = ThemeMode.system;

  static Future<({AppLanguage language, ThemeMode themeMode})> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (
        language: AppLanguage.fromCode(prefs.getString(languageKey)),
        themeMode: themeModeFromName(prefs.getString(themeModeKey)),
      );
    } catch (_) {
      // Prefs unavailable (should not happen on Android): fall back to
      // defaults rather than blocking startup.
      return (language: defaultLanguage, themeMode: defaultThemeMode);
    }
  }

  static Future<void> saveLanguage(AppLanguage language) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(languageKey, language.code);
  }

  static Future<void> saveThemeMode(ThemeMode themeMode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(themeModeKey, themeMode.name);
  }

  static ThemeMode themeModeFromName(String? name) => switch (name) {
        'dark' => ThemeMode.dark,
        'light' => ThemeMode.light,
        _ => ThemeMode.system,
      };
}
