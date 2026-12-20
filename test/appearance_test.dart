import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:refillrun_mobile/appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('defaults to system and persists the selected appearance', () async {
    final preferences = await SharedPreferences.getInstance();
    final appearance = Appearance(preferences);

    expect(appearance.themeMode, ThemeMode.system);

    await appearance.setThemeMode(ThemeMode.dark);

    expect(appearance.themeMode, ThemeMode.dark);
    expect(preferences.getString('appearance_theme_mode'), 'dark');
    expect(Appearance(preferences).themeMode, ThemeMode.dark);

    appearance.dispose();
  });

  test('restores a saved light appearance', () async {
    SharedPreferences.setMockInitialValues({'appearance_theme_mode': 'light'});
    final preferences = await SharedPreferences.getInstance();
    final appearance = Appearance(preferences);

    expect(appearance.themeMode, ThemeMode.light);
    appearance.dispose();
  });
}
