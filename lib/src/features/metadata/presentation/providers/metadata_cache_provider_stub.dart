import 'package:bandmole/src/features/metadata/data/sqlite_metadata_cache_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_cache_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<MetadataCacheRepository> metadataCacheRepositoryProvider =
    Provider<MetadataCacheRepository>(
      (ref) => SharedPreferencesMetadataCacheRepository(),
    );
