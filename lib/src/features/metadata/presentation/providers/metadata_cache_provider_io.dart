import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/metadata/data/sqlite_metadata_cache_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_cache_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<MetadataCacheRepository> metadataCacheRepositoryProvider =
    Provider<MetadataCacheRepository>((ref) {
      final db = ref.watch(bandMoleDatabaseProvider);
      if (db == null) {
        return SharedPreferencesMetadataCacheRepository();
      }
      return SqliteMetadataCacheRepository.shared(
        openDatabase: () => db.database,
      );
    });
