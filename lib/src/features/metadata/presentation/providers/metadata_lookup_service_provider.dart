import 'package:bandmole/src/features/metadata/data/musicbrainz_client.dart';
import 'package:bandmole/src/features/metadata/data/rate_limiter.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_service.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_remote_source.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_cache_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<MetadataRemoteSource> metadataRemoteSourceProvider =
    Provider<MetadataRemoteSource>((ref) {
      final prefs = ref.watch(metadataPreferencesControllerProvider);
      final client = MusicBrainzClient(
        baseUrl: prefs.baseUrl,
        rateLimiter: RequestRateLimiter(minInterval: prefs.rateLimitInterval),
      );
      ref.onDispose(client.close);
      return client;
    });

final Provider<MetadataLookupService> metadataLookupServiceProvider =
    Provider<MetadataLookupService>((ref) {
      final prefs = ref.watch(metadataPreferencesControllerProvider);
      return MetadataLookupService(
        remoteSource: ref.watch(metadataRemoteSourceProvider),
        cacheRepository: ref.watch(metadataCacheRepositoryProvider),
        cacheTtl: prefs.cacheTtl,
      );
    });
