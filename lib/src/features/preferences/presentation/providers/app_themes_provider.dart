import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/features/preferences/data/preference_service.dart';
import 'package:bandmole/src/features/preferences/domain/app_themes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppThemeNotifier extends AsyncNotifier<ThemeData> {
  @override
  Future<ThemeData> build() async {
    final settings = ref.read(appSettingsRepositoryProvider);
    final appTheme = await getThemePreference(settingsRepository: settings);
    return appThemeData[appTheme]!;
  }

  Future<void> setAppTheme(AppTheme appTheme) async {
    state = AsyncValue.data(appThemeData[appTheme]!);
    final settings = ref.read(appSettingsRepositoryProvider);
    await setThemePreference(appTheme, settingsRepository: settings);
  }

  Future<void> toggleTheme() async {
    final currentBrightness = state.value?.brightness ?? Brightness.dark;
    final nextTheme = currentBrightness == Brightness.dark
        ? AppTheme.light
        : AppTheme.dark;
    await setAppTheme(nextTheme);
  }
}

final appThemeProvider = AsyncNotifierProvider<AppThemeNotifier, ThemeData>(
  AppThemeNotifier.new,
);
