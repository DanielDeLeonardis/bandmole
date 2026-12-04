import 'dart:convert';

import 'package:bandmole/src/core/domain/app_settings_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesMetadataPreferencesRepository
    implements MetadataPreferencesRepository {
  static const String storageKey = 'bandmole_metadata_preferences_v1';

  SharedPreferencesMetadataPreferencesRepository({
    SharedPreferences? preferences,
    AppSettingsRepository? settingsRepository,
  }) : this._(preferences, settingsRepository);

  SharedPreferencesMetadataPreferencesRepository._(
    this._preferences,
    this._settingsRepository,
  );

  final SharedPreferences? _preferences;
  final AppSettingsRepository? _settingsRepository;

  Future<SharedPreferences> get _asyncPreferences async =>
      _preferences ?? await SharedPreferences.getInstance();

  @override
  Future<MetadataPreferences> load() async {
    final settings = _settingsRepository;
    final raw = settings != null
        ? await settings.getString(storageKey)
        : (await _asyncPreferences).getString(storageKey);
    if (raw == null || raw.isEmpty) return const MetadataPreferences();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<Object?, Object?>) {
        return MetadataPreferences.fromJson(decoded.cast<String, Object?>());
      }
    } catch (_) {
      return const MetadataPreferences();
    }
    return const MetadataPreferences();
  }

  @override
  Future<void> save(MetadataPreferences preferences) async {
    final encoded = jsonEncode(preferences.toJson());
    final settings = _settingsRepository;
    if (settings != null) {
      await settings.setString(storageKey, encoded);
      return;
    }
    final prefs = await _asyncPreferences;
    await prefs.setString(storageKey, encoded);
  }
}
