import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:flutter/foundation.dart';

@immutable
class CachedMetadataEntry {
  const CachedMetadataEntry({
    required this.cacheKey,
    required this.candidates,
    required this.cachedAt,
  });

  static const Duration defaultTtl = Duration(days: 30);

  final String cacheKey;
  final List<MetadataCandidate> candidates;
  final DateTime cachedAt;

  bool isExpired(DateTime now, {Duration ttl = defaultTtl}) {
    return now.difference(cachedAt) > ttl;
  }
}

@immutable
class CachedWorkCreditsEntry {
  const CachedWorkCreditsEntry({
    required this.recordingId,
    required this.composers,
    required this.lyricists,
    required this.cachedAt,
  });

  final String recordingId;
  final List<String> composers;
  final List<String> lyricists;
  final DateTime cachedAt;

  bool isExpired(
    DateTime now, {
    Duration ttl = CachedMetadataEntry.defaultTtl,
  }) {
    return now.difference(cachedAt) > ttl;
  }
}

abstract interface class MetadataCacheRepository {
  Future<CachedMetadataEntry?> get(String cacheKey);

  Future<void> put(
    String cacheKey,
    List<MetadataCandidate> candidates, {
    DateTime? cachedAt,
  });

  Future<CachedWorkCreditsEntry?> getWorkCredits(String recordingId);

  Future<void> putWorkCredits(
    String recordingId, {
    required List<String> composers,
    required List<String> lyricists,
    DateTime? cachedAt,
  });

  Future<void> pruneExpired({
    Duration ttl = CachedMetadataEntry.defaultTtl,
    DateTime? now,
  });

  Future<void> clear();
}
