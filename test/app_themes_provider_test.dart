import 'package:bandmole/src/features/preferences/domain/app_themes.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/app_themes_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('appThemeProvider loads default dark theme initially', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final themeData = await container.read(appThemeProvider.future);
    expect(themeData, equals(appThemeData[AppTheme.dark]));
    expect(themeData.brightness, Brightness.dark);
  });

  test('setAppTheme and toggleTheme update state and persist light/dark setting', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(appThemeProvider.future);
    await container.read(appThemeProvider.notifier).setAppTheme(AppTheme.light);

    expect(
      container.read(appThemeProvider).value,
      equals(appThemeData[AppTheme.light]),
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('themeData'), equals(AppTheme.light.name));

    await container.read(appThemeProvider.notifier).toggleTheme();
    expect(
      container.read(appThemeProvider).value,
      equals(appThemeData[AppTheme.dark]),
    );
    expect(prefs.getString('themeData'), equals(AppTheme.dark.name));

    await container.read(appThemeProvider.notifier).toggleTheme();
    expect(
      container.read(appThemeProvider).value,
      equals(appThemeData[AppTheme.light]),
    );
  });

  test('legacy 4-theme storage values migrate cleanly to light and dark', () async {
    expect(AppTheme.fromStorageValue('greenLight'), AppTheme.light);
    expect(AppTheme.fromStorageValue('blueLight'), AppTheme.light);
    expect(AppTheme.fromStorageValue('light'), AppTheme.light);
    expect(AppTheme.fromStorageValue('greenDark'), AppTheme.dark);
    expect(AppTheme.fromStorageValue('blueDark'), AppTheme.dark);
    expect(AppTheme.fromStorageValue('dark'), AppTheme.dark);
    expect(AppTheme.fromStorageValue(null), AppTheme.dark);

    SharedPreferences.setMockInitialValues({'themeData': 'greenLight'});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final loaded = await container.read(appThemeProvider.future);
    expect(loaded.brightness, Brightness.light);
  });
}
