import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_song_store_provider.dart';
import 'package:bandmole/src/features/song_discovery/data/custom_catalog_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/data/discovery_http_client.dart';
import 'package:bandmole/src/features/song_discovery/data/github_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/data/ozbcoz_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/domain/chordpro_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_service.dart';
import 'package:bandmole/src/features/song_discovery/presentation/providers/discovery_cache_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final discoveryHttpClientProvider = Provider<DiscoveryHttpClient>((ref) {
  final client = DiscoveryHttpClient();
  ref.onDispose(client.close);
  return client;
});

final discoveryServiceProvider = Provider<DiscoveryService>((ref) {
  final httpClient = ref.watch(discoveryHttpClientProvider);
  final cacheRepo = ref.watch(discoveryCacheRepositoryProvider);
  final songStore = ref.watch(chordProSongStoreProvider);

  final customSource = CustomCatalogAndUrlSource(
    httpClient: httpClient,
    cacheRepository: cacheRepo,
  );
  final sources = <ChordProDiscoverySource>[
    OzBCozDiscoverySource(
      httpClient: httpClient,
      cacheRepository: cacheRepo,
    ),
    GitHubChordProDiscoverySource(
      httpClient: httpClient,
      cacheRepository: cacheRepo,
    ),
    customSource,
  ];

  return DiscoveryService(
    sources: sources,
    songStore: songStore,
    directUrlFetcher: customSource.fetchDirectUrl,
  );
});
