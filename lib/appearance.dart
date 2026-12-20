import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Appearance extends ChangeNotifier {
  static const _preferenceKey = 'appearance_theme_mode';

  final SharedPreferences _preferences;
  ThemeMode _themeMode;

  Appearance(SharedPreferences preferences)
    : _preferences = preferences,
      _themeMode = switch (preferences.getString(_preferenceKey)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  ThemeMode get themeMode => _themeMode;

  String get themeModeLabel => switch (_themeMode) {
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
    ThemeMode.system => 'System default',
  };

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;

    final previous = _themeMode;
    _themeMode = mode;
    notifyListeners();

    try {
      if (!await _preferences.setString(_preferenceKey, mode.name)) {
        throw StateError('Could not save the appearance setting.');
      }
    } catch (_) {
      _themeMode = previous;
      notifyListeners();
      rethrow;
    }
  }
}
