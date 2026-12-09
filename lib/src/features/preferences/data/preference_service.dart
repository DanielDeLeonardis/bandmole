import 'package:bandmole/src/core/domain/app_settings_repository.dart';
import 'package:bandmole/src/features/preferences/domain/app_themes.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String themePreferenceKey = 'themeData';

Future<AppTheme> getThemePreference({
  AppSettingsRepository? settingsRepository,
}) async {
  final raw = settingsRepository != null
      ? await settingsRepository.getString(themePreferenceKey)
      : (await SharedPreferences.getInstance()).getString(themePreferenceKey);
  return AppTheme.fromStorageValue(raw);
}

Future<void> setThemePreference(
  AppTheme appTheme, {
  AppSettingsRepository? settingsRepository,
}) async {
  if (settingsRepository != null) {
    await settingsRepository.setString(themePreferenceKey, appTheme.name);
    return;
  }
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(themePreferenceKey, appTheme.name);
}
