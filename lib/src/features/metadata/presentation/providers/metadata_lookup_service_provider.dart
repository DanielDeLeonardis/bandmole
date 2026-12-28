import 'package:bandmole/src/features/metadata/data/musicbrainz_client.dart';
import 'package:bandmole/src/features/metadata/data/rate_limiter.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_service.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_remote_source.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_cache_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shared MusicBrainz request rate limiter kept alive across preference reloads
/// unless the configured rate-limit interval itself changes.
final Provider<RequestRateLimiter> metadataRateLimiterProvider =
    Provider<RequestRateLimiter>((ref) {
      final interval = ref.watch(
        metadataPreferencesControllerProvider.select(
          (prefs) => prefs.rateLimitInterval,
        ),
      );
      return RequestRateLimiter(minInterval: interval);
    });

final Provider<MetadataRemoteSource> metadataRemoteSourceProvider =
    Provider<MetadataRemoteSource>((ref) {
      final baseUrl = ref.watch(
        metadataPreferencesControllerProvider.select((prefs) => prefs.baseUrl),
      );
      final rateLimiter = ref.watch(metadataRateLimiterProvider);
      final client = MusicBrainzClient(
        baseUrl: baseUrl,
        rateLimiter: rateLimiter,
      );
      ref.onDispose(client.close);
      return client;
    });

final Provider<MetadataLookupService> metadataLookupServiceProvider =
    Provider<MetadataLookupService>((ref) {
      final cacheTtl = ref.watch(
        metadataPreferencesControllerProvider.select((prefs) => prefs.cacheTtl),
      );
      return MetadataLookupService(
        remoteSource: ref.watch(metadataRemoteSourceProvider),
        cacheRepository: ref.watch(metadataCacheRepositoryProvider),
        cacheTtl: cacheTtl,
      );
    });
