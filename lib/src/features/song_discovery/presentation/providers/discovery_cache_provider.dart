import 'package:bandmole/src/features/song_discovery/domain/discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/presentation/providers/discovery_cache_provider_stub.dart'
    if (dart.library.io) 'package:bandmole/src/features/song_discovery/presentation/providers/discovery_cache_provider_io.dart'
    as impl;
import 'package:flutter_riverpod/flutter_riverpod.dart';

final discoveryCacheRepositoryProvider = Provider<DiscoveryCacheRepository>(
  impl.createDiscoveryCacheRepository,
);
