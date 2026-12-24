import 'package:bandmole/src/features/song_discovery/data/sqlite_discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_cache_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

DiscoveryCacheRepository createDiscoveryCacheRepository(Ref ref) {
  return SharedPreferencesDiscoveryCacheRepository();
}
