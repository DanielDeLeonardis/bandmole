import 'dart:async';
import 'dart:convert';

import 'package:bandmole/src/core/app_version.dart';
import 'package:bandmole/src/features/metadata/data/rate_limiter.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_remote_source.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

class MusicBrainzClient implements MetadataRemoteSource {
  static const String appVersion = kBandMoleAppVersion;
  static const String defaultUserAgent =
      'BandMole/$appVersion (https://github.com/bandmole/bandmole)';

  MusicBrainzClient({
    http.Client? httpClient,
    RequestRateLimiter? rateLimiter,
    this.userAgent = defaultUserAgent,
    this.omitUserAgentHeader = kIsWeb,
    this.requestTimeout = const Duration(seconds: 10),
    this.baseUrl = 'https://musicbrainz.org/ws/2',
    this.maxRateLimitRetries = 3,
    this.defaultRetryDelay = const Duration(milliseconds: 1500),
    Future<void> Function(Duration duration)? retrySleep,
  }) : _httpClient = httpClient ?? http.Client(),
       _ownsClient = httpClient == null,
       _rateLimiter = rateLimiter ?? RequestRateLimiter(),
       _retrySleep = retrySleep ?? Future<void>.delayed;

  final http.Client _httpClient;
  final bool _ownsClient;
  final RequestRateLimiter _rateLimiter;
  final String userAgent;
  final bool omitUserAgentHeader;
  final Duration requestTimeout;
  final String baseUrl;
  final int maxRateLimitRetries;
  final Duration defaultRetryDelay;
  final Future<void> Function(Duration duration) _retrySleep;

  static final RegExp _yearPattern = RegExp(r'\b(\d{4})\b');

  Map<String, String> get _headers => <String, String>{
    if (!omitUserAgentHeader) 'User-Agent': userAgent,
    'Accept': 'application/json',
  };

  @override
  Future<List<MetadataCandidate>> searchRecordings(
    MetadataQuery query, {
    int limit = 8,
  }) async {
    final lucene = buildLuceneQuery(query);
    if (lucene.isEmpty) return const <MetadataCandidate>[];

    final uri = Uri.parse('$baseUrl/recording').replace(
      queryParameters: <String, String>{
        'query': lucene,
        'fmt': 'json',
        'limit': '$limit',
      },
    );

    final payload = await _getJson(uri);
    return parseRecordingSearchResponse(payload);
  }

  @override
  Future<({List<String> composers, List<String> lyricists})> fetchWorkCredits(
    String recordingId,
  ) async {
    final trimmedId = recordingId.trim();
    if (trimmedId.isEmpty) {
      return (composers: const <String>[], lyricists: const <String>[]);
    }

    final recordingUri = Uri.parse('$baseUrl/recording/$trimmedId').replace(
      queryParameters: const <String, String>{
        'inc': 'work-rels+artist-rels',
        'fmt': 'json',
      },
    );
    final recordingPayload = await _getJson(recordingUri);
    final composers = <String>[];
    final lyricists = <String>[];
    final workIds = <String>{};

    _extractRelations(
      recordingPayload['relations'] as List<Object?>? ?? const <Object?>[],
      composers: composers,
      lyricists: lyricists,
      workIds: workIds,
    );

    for (final workId in workIds.take(2)) {
      try {
        final workUri = Uri.parse('$baseUrl/work/$workId').replace(
          queryParameters: const <String, String>{
            'inc': 'artist-rels',
            'fmt': 'json',
          },
        );
        final workPayload = await _getJson(workUri);
        _extractRelations(
          workPayload['relations'] as List<Object?>? ?? const <Object?>[],
          composers: composers,
          lyricists: lyricists,
        );
      } catch (_) {
        // Preserve any credits already extracted from the recording or earlier works.
      }
    }

    return (
      composers: SongMetadata.normalizeMultiValues(composers),
      lyricists: SongMetadata.normalizeMultiValues(lyricists),
    );
  }

  Future<Map<String, Object?>> _getJson(Uri uri) async {
    var attempt = 0;
    while (true) {
      try {
        final response = await _rateLimiter.schedule(
          () => _httpClient.get(uri, headers: _headers).timeout(requestTimeout),
        );
        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<Object?, Object?>) {
            return decoded.cast<String, Object?>();
          }
          throw const MetadataRemoteException(
            'Unexpected MusicBrainz JSON format',
          );
        }
        if (response.statusCode == 503 || response.statusCode == 429) {
          if (attempt < maxRateLimitRetries) {
            attempt++;
            await _retrySleep(
              _retryDelayForAttempt(response.headers['retry-after'], attempt),
            );
            continue;
          }
          throw MetadataRemoteException(
            _busyOrRateLimitMessage(response),
            statusCode: response.statusCode,
          );
        }
        throw MetadataRemoteException(
          'MusicBrainz request failed (${response.statusCode}).',
          statusCode: response.statusCode,
        );
      } on MetadataOfflineException {
        rethrow;
      } on MetadataRemoteException {
        rethrow;
      } on TimeoutException {
        throw const MetadataOfflineException('MusicBrainz request timed out.');
      } on http.ClientException catch (error) {
        throw MetadataOfflineException(error.message);
      } catch (error) {
        if (_looksOfflineError(error)) {
          throw MetadataOfflineException(error.toString());
        }
        throw MetadataRemoteException(error.toString());
      }
    }
  }

  Duration _retryDelayForAttempt(String? header, int attempt) {
    final base = _parseRetryAfter(header);
    if (attempt <= 1) return base;
    final backoffMs = base.inMilliseconds + (attempt - 1) * 1000;
    return Duration(milliseconds: backoffMs.clamp(1000, 6000));
  }

  static String _busyOrRateLimitMessage(http.Response response) {
    final zone = response.headers['x-ratelimit-zone']?.trim().toLowerCase();
    final bodyLower = response.body.toLowerCase();
    if (zone == 'global' || bodyLower.contains('currently busy')) {
      return 'MusicBrainz servers are currently busy. Please retry shortly.';
    }
    return 'MusicBrainz rate limit reached. Please retry shortly.';
  }

  Duration _parseRetryAfter(String? header) {
    if (header == null || header.trim().isEmpty) return defaultRetryDelay;
    final seconds = int.tryParse(header.trim());
    if (seconds == null || seconds <= 0) return defaultRetryDelay;
    return Duration(seconds: seconds.clamp(1, 5));
  }

  static bool _looksOfflineError(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('socketexception') ||
        text.contains('failed host lookup') ||
        text.contains('network is unreachable') ||
        text.contains('connection refused') ||
        text.contains('connection reset') ||
        text.contains('handshakeexception');
  }

  static String buildLuceneQuery(MetadataQuery query) {
    final clauses = <String>[];
    final title = _escapeLucene(query.title);
    final artist = _escapeLucene(query.artist);
    final release = _escapeLucene(query.release);
    if (title.isNotEmpty) clauses.add('recording:"$title"');
    if (artist.isNotEmpty) clauses.add('artist:"$artist"');
    if (release.isNotEmpty) clauses.add('release:"$release"');
    return clauses.join(' AND ');
  }

  static String _escapeLucene(String value) {
    return value
        .trim()
        .replaceAll(r'\', r'\\')
        .replaceAll('"', r'\"')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static List<MetadataCandidate> parseRecordingSearchResponse(
    Map<String, Object?> payload,
  ) {
    final rawRecordings =
        payload['recordings'] as List<Object?>? ?? const <Object?>[];
    final candidates = <MetadataCandidate>[];

    for (final raw in rawRecordings) {
      if (raw is! Map<Object?, Object?>) continue;
      final map = raw.cast<String, Object?>();
      final id = (map['id'] as String? ?? '').trim();
      final title = (map['title'] as String? ?? '').trim();
      if (id.isEmpty || title.isEmpty) continue;

      final score = (map['score'] as num?)?.toInt() ?? 0;
      final lengthMs = (map['length'] as num?)?.toInt();
      final disambiguation = (map['disambiguation'] as String?)?.trim();
      final artist = _parseArtistCredit(map['artist-credit'] as List<Object?>?);
      final releases = _parseReleases(map['releases'] as List<Object?>?);
      final firstReleaseDate = _extractYear(
        map['first-release-date'] as String?,
      );
      final primaryRelease = releases.isNotEmpty ? releases.first : null;

      final metadata = SongMetadata(
        title: title,
        artist: artist,
        album: primaryRelease?.title,
        year: primaryRelease?.year ?? firstReleaseDate,
        duration: SongMetadata.formatDurationMs(lengthMs),
      );

      candidates.add(
        MetadataCandidate(
          recordingId: id,
          score: score,
          metadata: metadata,
          releases: releases,
          selectedReleaseId: primaryRelease?.id,
          disambiguation: disambiguation?.isEmpty == true
              ? null
              : disambiguation,
        ),
      );
    }

    candidates.sort(MetadataCandidate.compareOriginalPreference);
    return List<MetadataCandidate>.unmodifiable(candidates);
  }

  static String? _parseArtistCredit(List<Object?>? credits) {
    if (credits == null || credits.isEmpty) return null;
    final buffer = StringBuffer();
    for (final entry in credits) {
      if (entry is! Map<Object?, Object?>) continue;
      final map = entry.cast<String, Object?>();
      final artistMap = map['artist'] as Map<Object?, Object?>?;
      final name =
          (map['name'] as String?) ?? (artistMap?['name'] as String?) ?? '';
      final joinPhrase = map['joinphrase'] as String? ?? '';
      buffer
        ..write(name)
        ..write(joinPhrase);
    }
    final result = buffer.toString().trim();
    return result.isEmpty ? null : result;
  }

  static List<MetadataReleaseOption> _parseReleases(List<Object?>? rawReleases) {
    if (rawReleases == null || rawReleases.isEmpty) {
      return const <MetadataReleaseOption>[];
    }
    final seenKeys = <String>{};
    final options = <MetadataReleaseOption>[];

    for (final entry in rawReleases) {
      if (entry is! Map<Object?, Object?>) continue;
      final map = entry.cast<String, Object?>();
      final id = (map['id'] as String? ?? '').trim();
      final title = (map['title'] as String? ?? '').trim();
      if (id.isEmpty || title.isEmpty) continue;
      final rawDate = (map['date'] as String?)?.trim();
      final year = _extractYear(rawDate);
      final country = (map['country'] as String?)?.trim();
      final status = (map['status'] as String?)?.trim();
      final releaseArtist = _parseArtistCredit(
        map['artist-credit'] as List<Object?>?,
      );
      final releaseGroup = map['release-group'] as Map<Object?, Object?>?;
      final primaryType = (releaseGroup?['primary-type'] as String?)?.trim();
      final rawSecondary =
          releaseGroup?['secondary-types'] as List<Object?>? ??
          const <Object?>[];
      final secondaryTypes = rawSecondary
          .whereType<String>()
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList(growable: false);
      final rawFirstReleaseDate =
          (releaseGroup?['first-release-date'] as String?)?.trim();
      final firstReleaseDate = _extractYear(rawFirstReleaseDate);

      final dedupeKey =
          '${title.toLowerCase()}|${rawDate ?? ''}|${country ?? ''}|${status ?? ''}|'
          '${primaryType?.toLowerCase() ?? ''}|'
          '${secondaryTypes.map((t) => t.toLowerCase()).join(',')}|'
          '${releaseArtist?.toLowerCase() ?? ''}';
      if (!seenKeys.add(dedupeKey)) continue;

      options.add(
        MetadataReleaseOption(
          id: id,
          title: title,
          year: year ?? firstReleaseDate,
          releaseDate: rawDate?.isEmpty == true ? null : rawDate,
          country: country?.isEmpty == true ? null : country,
          status: status?.isEmpty == true ? null : status,
          primaryType: primaryType?.isEmpty == true ? null : primaryType,
          secondaryTypes: secondaryTypes,
          firstReleaseDate: rawFirstReleaseDate?.isEmpty == true
              ? null
              : rawFirstReleaseDate,
          artistCredit: releaseArtist,
        ),
      );
    }

    options.sort(MetadataReleaseOption.compareOriginalAlbumPreference);
    return List<MetadataReleaseOption>.unmodifiable(options);
  }

  static void _extractRelations(
    List<Object?> relations, {
    required List<String> composers,
    required List<String> lyricists,
    Set<String>? workIds,
  }) {
    final writers = <String>[];
    for (final raw in relations) {
      if (raw is! Map<Object?, Object?>) continue;
      final map = raw.cast<String, Object?>();
      final type = (map['type'] as String? ?? '').trim().toLowerCase();

      final work = map['work'] as Map<Object?, Object?>?;
      if (work != null && workIds != null) {
        final workId = (work['id'] as String? ?? '').trim();
        if (workId.isNotEmpty) workIds.add(workId);
      }

      final artist = map['artist'] as Map<Object?, Object?>?;
      final artistName = (artist?['name'] as String? ?? '').trim();
      if (artistName.isEmpty) continue;

      if (type == 'composer') {
        composers.add(artistName);
      } else if (type == 'lyricist') {
        lyricists.add(artistName);
      } else if (type == 'writer') {
        writers.add(artistName);
      }
    }
    if (composers.isEmpty) composers.addAll(writers);
    if (lyricists.isEmpty) lyricists.addAll(writers);
  }

  static String? _extractYear(String? rawDate) {
    if (rawDate == null || rawDate.trim().isEmpty) return null;
    return _yearPattern.firstMatch(rawDate)?.group(1);
  }

  void close() {
    if (_ownsClient) {
      _httpClient.close();
    }
  }
}
