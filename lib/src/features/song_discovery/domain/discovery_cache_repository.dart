import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';

/// Platform-neutral cache & custom-source persistence contract for online
/// ChordPro discovery.
abstract interface class DiscoveryCacheRepository {
  Future<DiscoveryCachedCatalog?> getCatalog(String cacheKey);

  Future<void> putCatalog(
    String cacheKey,
    List<DiscoveryCandidate> candidates, {
    String? etag,
  });

  Future<void> clearCache();

  Future<List<CustomDiscoverySourceConfig>> loadCustomSources();

  Future<void> saveCustomSource(CustomDiscoverySourceConfig source);

  Future<void> deleteCustomSource(String id);
}
