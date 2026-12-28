import 'package:bandmole/src/features/metadata/domain/metadata_cache_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_remote_source.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';

class MetadataLookupService {
  MetadataLookupService({
    required MetadataRemoteSource remoteSource,
    required MetadataCacheRepository cacheRepository,
    DateTime Function()? now,
    Duration cacheTtl = CachedMetadataEntry.defaultTtl,
  }) : this._(remoteSource, cacheRepository, now ?? DateTime.now, cacheTtl);

  MetadataLookupService._(
    this._remoteSource,
    this._cacheRepository,
    this._now,
    this._cacheTtl,
  );

  final MetadataRemoteSource _remoteSource;
  final MetadataCacheRepository _cacheRepository;
  final DateTime Function() _now;
  final Duration _cacheTtl;

  Future<MetadataLookupResult> lookup(
    MetadataQuery query, {
    MetadataReleaseSelectionMode releaseSelectionMode =
        MetadataReleaseSelectionMode.ask,
    bool forceRefresh = false,
    Duration? cacheTtl,
    int limit = MetadataPreferences.defaultSearchResultLimit,
    int confidentScoreThreshold = MetadataCandidate.confidentScoreThreshold,
  }) async {
    if (query.isEmpty) {
      return MetadataLookupResult(
        query: query,
        status: MetadataLookupStatus.noMatch,
      );
    }

    final effectiveTtl = cacheTtl ?? _cacheTtl;
    final cacheKey = query.cacheKey;
    CachedMetadataEntry? cached;
    try {
      cached = await _cacheRepository.get(cacheKey);
    } catch (_) {
      cached = null;
    }

    if (!forceRefresh &&
        cached != null &&
        !cached.isExpired(_now(), ttl: effectiveTtl)) {
      final adjusted = _applyReleaseSelectionAll(
        cached.candidates,
        releaseSelectionMode,
      );
      return MetadataLookupResult(
        query: query,
        status: adjusted.isEmpty
            ? MetadataLookupStatus.noMatch
            : MetadataLookupStatus.matched,
        candidates: adjusted,
        fromCache: true,
      );
    }

    try {
      var candidates = await _remoteSource.searchRecordings(
        query,
        limit: limit,
      );
      if (candidates.isNotEmpty &&
          candidates.first.score >= confidentScoreThreshold &&
          candidates.first.metadata.composers.isEmpty &&
          candidates.first.metadata.lyricists.isEmpty) {
        final enrichedFirst = await enrichCandidateCredits(
          candidates.first,
          cacheTtl: effectiveTtl,
        );
        candidates = <MetadataCandidate>[
          enrichedFirst,
          ...candidates.skip(1),
        ];
      }

      try {
        await _cacheRepository.put(cacheKey, candidates, cachedAt: _now());
        await _cacheRepository.pruneExpired(ttl: effectiveTtl, now: _now());
      } catch (_) {
        // Cache persistence failure must never block lookup results.
      }

      final adjusted = _applyReleaseSelectionAll(
        candidates,
        releaseSelectionMode,
      );
      return MetadataLookupResult(
        query: query,
        status: adjusted.isEmpty
            ? MetadataLookupStatus.noMatch
            : MetadataLookupStatus.matched,
        candidates: adjusted,
      );
    } on MetadataOfflineException catch (error) {
      if (cached != null) {
        final adjusted = _applyReleaseSelectionAll(
          cached.candidates,
          releaseSelectionMode,
        );
        return MetadataLookupResult(
          query: query,
          status: adjusted.isEmpty
              ? MetadataLookupStatus.noMatch
              : MetadataLookupStatus.matched,
          candidates: adjusted,
          fromCache: true,
        );
      }
      return MetadataLookupResult(
        query: query,
        status: MetadataLookupStatus.offline,
        errorMessage: error.message,
      );
    } on MetadataRemoteException catch (error) {
      return MetadataLookupResult(
        query: query,
        status: MetadataLookupStatus.error,
        errorMessage: error.message,
      );
    } catch (error) {
      return MetadataLookupResult(
        query: query,
        status: MetadataLookupStatus.error,
        errorMessage: error.toString(),
      );
    }
  }

  Future<MetadataCandidate> enrichCandidateCredits(
    MetadataCandidate candidate, {
    Duration? cacheTtl,
  }) async {
    final recordingId = candidate.recordingId.trim();
    if (recordingId.isEmpty) return candidate;
    if (candidate.metadata.composers.isNotEmpty ||
        candidate.metadata.lyricists.isNotEmpty) {
      return candidate;
    }

    final effectiveTtl = cacheTtl ?? _cacheTtl;
    try {
      final cachedCredits = await _cacheRepository.getWorkCredits(recordingId);
      if (cachedCredits != null &&
          !cachedCredits.isExpired(_now(), ttl: effectiveTtl)) {
        if (cachedCredits.composers.isEmpty &&
            cachedCredits.lyricists.isEmpty) {
          return candidate;
        }
        return candidate.copyWith(
          metadata: candidate.metadata.copyWith(
            composers: SongMetadata.normalizeMultiValues(
              cachedCredits.composers,
            ),
            lyricists: SongMetadata.normalizeMultiValues(
              cachedCredits.lyricists,
            ),
          ),
        );
      }
    } catch (_) {
      // Ignore cache read error and proceed to remote lookup.
    }

    try {
      final credits = await _remoteSource.fetchWorkCredits(recordingId);
      final normalizedComposers = SongMetadata.normalizeMultiValues(
        credits.composers,
      );
      final normalizedLyricists = SongMetadata.normalizeMultiValues(
        credits.lyricists,
      );
      try {
        await _cacheRepository.putWorkCredits(
          recordingId,
          composers: normalizedComposers,
          lyricists: normalizedLyricists,
          cachedAt: _now(),
        );
      } catch (_) {
        // Cache write errors are non-fatal.
      }
      if (normalizedComposers.isEmpty && normalizedLyricists.isEmpty) {
        return candidate;
      }
      return candidate.copyWith(
        metadata: candidate.metadata.copyWith(
          composers: normalizedComposers,
          lyricists: normalizedLyricists,
        ),
      );
    } catch (_) {
      return candidate;
    }
  }

  static List<MetadataCandidate> _applyReleaseSelectionAll(
    List<MetadataCandidate> candidates,
    MetadataReleaseSelectionMode mode,
  ) {
    final normalized = candidates
        .map((candidate) => applyReleaseSelection(candidate, mode))
        .toList(growable: false);
    normalized.sort(MetadataCandidate.compareOriginalPreference);
    return List<MetadataCandidate>.unmodifiable(normalized);
  }

  static MetadataCandidate applyReleaseSelection(
    MetadataCandidate candidate,
    MetadataReleaseSelectionMode mode,
  ) {
    if (candidate.releases.isEmpty) return candidate;
    final rankedReleases = candidate.releases.toList(growable: false)
      ..sort(MetadataReleaseOption.compareOriginalAlbumPreference);
    MetadataReleaseOption chosen;
    switch (mode) {
      case MetadataReleaseSelectionMode.ask:
      case MetadataReleaseSelectionMode.autoBestMatch:
        chosen = rankedReleases.first;
      case MetadataReleaseSelectionMode.autoEarliest:
        chosen = _earliestRelease(rankedReleases);
    }
    return candidate.copyWith(
      releases: List<MetadataReleaseOption>.unmodifiable(rankedReleases),
      selectedReleaseId: chosen.id,
    );
  }

  static MetadataReleaseOption _earliestRelease(
    List<MetadataReleaseOption> releases,
  ) {
    final studioAlbums = releases
        .where((r) => r.isStudioAlbum && r.sortableDate != null)
        .toList(growable: false);
    if (studioAlbums.isNotEmpty) {
      studioAlbums.sort(MetadataReleaseOption.compareOriginalAlbumPreference);
      return studioAlbums.first;
    }

    final dated = releases
        .where((r) => r.sortableDate != null)
        .toList(growable: false);
    if (dated.isNotEmpty) {
      dated.sort((a, b) {
        final dateDiff = a.sortableDate!.compareTo(b.sortableDate!);
        if (dateDiff != 0) return dateDiff;
        return MetadataReleaseOption.compareOriginalAlbumPreference(a, b);
      });
      return dated.first;
    }
    return _bestRelease(releases);
  }

  static MetadataReleaseOption _bestRelease(
    List<MetadataReleaseOption> releases,
  ) {
    final ranked = releases.toList(growable: false)
      ..sort(MetadataReleaseOption.compareOriginalAlbumPreference);
    return ranked.first;
  }
}
