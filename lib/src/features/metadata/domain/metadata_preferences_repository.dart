import 'package:bandmole/src/features/metadata/domain/metadata_preferences.dart';

abstract interface class MetadataPreferencesRepository {
  Future<MetadataPreferences> load();
  Future<void> save(MetadataPreferences preferences);
}
