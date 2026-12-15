import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_cache_provider.dart';
import 'package:bandmole/src/features/song_groups/data/shared_preferences_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/data/sqlite_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final gigRepositoryProvider = Provider<GigRepository>((ref) {
  final database = ref.watch(bandMoleDatabaseProvider);
  if (database == null) {
    return SharedPreferencesGigRepository(
      ref.watch(appSettingsRepositoryProvider),
      onStorageQuotaExceeded: () =>
          ref.read(metadataCacheRepositoryProvider).clear(),
    );
  }
  return SqliteGigRepository.shared(openDatabase: () => database.database);
});
