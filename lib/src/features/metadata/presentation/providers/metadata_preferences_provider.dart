import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/features/metadata/data/shared_preferences_metadata_preferences_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<MetadataPreferencesRepository>
metadataPreferencesRepositoryProvider = Provider<MetadataPreferencesRepository>(
  (ref) => SharedPreferencesMetadataPreferencesRepository(
    settingsRepository: ref.watch(appSettingsRepositoryProvider),
  ),
);

final NotifierProvider<MetadataPreferencesController, MetadataPreferences>
metadataPreferencesControllerProvider =
    NotifierProvider<MetadataPreferencesController, MetadataPreferences>(
      MetadataPreferencesController.new,
    );

class MetadataPreferencesController extends Notifier<MetadataPreferences> {
  Future<void>? _loadFuture;
  int _mutationVersion = 0;

  @override
  MetadataPreferences build() {
    _loadFuture = null;
    _mutationVersion = 0;
    Future<void>.microtask(load);
    return const MetadataPreferences();
  }

  Future<void> load() {
    return _loadFuture ??= _performLoad();
  }

  Future<void> _performLoad() async {
    final versionAtStart = _mutationVersion;
    try {
      final loaded = await ref
          .read(metadataPreferencesRepositoryProvider)
          .load();
      if (ref.mounted && _mutationVersion == versionAtStart) {
        state = loaded;
      }
    } catch (_) {
      // Keep default preferences on storage error.
    }
  }

  Future<void> update(MetadataPreferences preferences) async {
    _mutationVersion++;
    state = preferences;
    try {
      await ref.read(metadataPreferencesRepositoryProvider).save(preferences);
    } catch (_) {
      // Ignore persistence failures so UI remains responsive.
    }
  }

  Future<void> setEnableFilenameMatching(bool value) =>
      update(state.copyWith(enableFilenameMatching: value));

  Future<void> setEnableAutomaticLookup(bool value) =>
      update(state.copyWith(enableAutomaticLookup: value));

  Future<void> setReleaseSelectionMode(MetadataReleaseSelectionMode mode) =>
      update(state.copyWith(releaseSelectionMode: mode));

  Future<void> setNoMatchBehavior(MetadataNoMatchBehavior behavior) =>
      update(state.copyWith(noMatchBehavior: behavior));
}
