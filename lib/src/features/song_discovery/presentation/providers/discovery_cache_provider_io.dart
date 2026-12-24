import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/song_discovery/data/sqlite_discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_cache_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

DiscoveryCacheRepository createDiscoveryCacheRepository(Ref ref) {
  final db = ref.watch(bandMoleDatabaseProvider);
  if (db == null) {
    return SharedPreferencesDiscoveryCacheRepository();
  }
  return SqliteDiscoveryCacheRepository.shared(
    openDatabase: () => db.database,
  );
}
