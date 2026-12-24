import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/src/features/song_discovery/data/discovery_http_client.dart';
import 'package:bandmole/src/features/song_discovery/domain/chordpro_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_service.dart';

/// User-extensible adapter supporting custom JSON catalog manifest URLs
/// (`{ "name": "...", "songs": [{ "title", "artist", "instrument", "url", "format" }] }`)
/// and direct `.pro`/`.cho`/`.chopro`/`.chordpro` URL fetches.
class CustomCatalogAndUrlSource implements ChordProDiscoverySource {
  CustomCatalogAndUrlSource({
    required this.httpClient,
    required this.cacheRepository,
    this.cacheTtl = const Duration(hours: 24),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final DiscoveryHttpClient httpClient;
  final DiscoveryCacheRepository cacheRepository;
  final Duration cacheTtl;
  final DateTime Function() _now;

  @override
  DiscoverySourceType get sourceType => DiscoverySourceType.custom;

  @override
  String get displayName => 'Custom Catalogs';

  @override
  Future<DiscoveryAdapterCatalogResult> fetchCatalog({
    String? instrument,
    String? keyword,
    bool forceRefresh = false,
  }) async {
    final customSources = await cacheRepository.loadCustomSources();
    final jsonSources = customSources
        .where((s) => s.enabled && s.kind == CustomSourceKind.jsonCatalog)
        .toList(growable: false);
    if (jsonSources.isEmpty) {
      return const DiscoveryAdapterCatalogResult(
        candidates: <DiscoveryCandidate>[],
      );
    }

    final allCandidates = <DiscoveryCandidate>[];
    var usedOfflineCache = false;
    var corsBlocked = false;
    final warnings = <String>[];

    for (final src in jsonSources) {
      final cacheKey = 'custom:${src.id}:${src.url}';
      final cached = await cacheRepository.getCatalog(cacheKey);
      if (!forceRefresh &&
          cached != null &&
          !cached.isExpired(now: _now(), ttl: cacheTtl)) {
        allCandidates.addAll(cached.candidates);
        continue;
      }

      final uri = Uri.tryParse(src.url.trim());
      if (uri == null ||
          (uri.scheme != 'http' && uri.scheme != 'https') ||
          uri.host.isEmpty) {
        warnings.add('${src.name}: Invalid catalog URL');
        continue;
      }

      try {
        final response = await httpClient.get(
          uri,
          ifNoneMatch: cached?.etag,
          accept: 'application/json',
        );
        if (response.notModified && cached != null) {
          await cacheRepository.putCatalog(
            cacheKey,
            cached.candidates,
            etag: response.etag ?? cached.etag,
          );
          allCandidates.addAll(cached.candidates);
          continue;
        }
        final parsed = parseCatalogJson(
          jsonText: DiscoveryService.decodeResponseBytes(response.bytes),
          catalogUri: uri,
          fallbackSourceName: src.name,
        );
        await cacheRepository.putCatalog(
          cacheKey,
          parsed,
          etag: response.etag,
        );
        allCandidates.addAll(parsed);
      } on DiscoveryException catch (error) {
        if (error.code == DiscoveryErrorCode.corsBlocked) {
          corsBlocked = true;
        }
        if (cached != null) {
          usedOfflineCache = true;
          allCandidates.addAll(cached.candidates);
        }
        warnings.add('${src.name}: ${error.detail ?? error.code.name}');
      }
    }

    return DiscoveryAdapterCatalogResult(
      candidates: List<DiscoveryCandidate>.unmodifiable(allCandidates),
      usedOfflineCache: usedOfflineCache,
      corsBlocked: corsBlocked,
      warning: warnings.isEmpty ? null : warnings.join('; '),
    );
  }

  @override
  Future<({String text, Uint8List bytes})> fetchSongContent(
    DiscoveryCandidate candidate,
  ) {
    return fetchDirectUrl(Uri.parse(candidate.downloadUrl));
  }

  Future<({String text, Uint8List bytes})> fetchDirectUrl(Uri uri) async {
    final response = await httpClient.get(
      uri,
      accept: 'text/plain,*/*;q=0.8',
      maxBytes: 1024 * 1024,
    );
    return (
      text: DiscoveryService.decodeResponseBytes(response.bytes),
      bytes: response.bytes,
    );
  }

  /// Parses a custom JSON catalog manifest (`{ "name", "songs": [...] }`).
  static List<DiscoveryCandidate> parseCatalogJson({
    required String jsonText,
    required Uri catalogUri,
    required String fallbackSourceName,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (error) {
      throw DiscoveryException(
        DiscoveryErrorCode.invalidPayload,
        'Malformed catalog JSON: $error',
      );
    }
    if (decoded is! Map<Object?, Object?> || decoded['songs'] is! List<Object?>) {
      throw const DiscoveryException(
        DiscoveryErrorCode.invalidPayload,
        'Catalog JSON must contain a "songs" array.',
      );
    }

    final catalogName =
        (decoded['name'] as String?)?.trim().isNotEmpty == true
        ? (decoded['name']! as String).trim()
        : fallbackSourceName;
    final defaultLicense = (decoded['license'] as String?)?.trim();
    final songs = decoded['songs']! as List<Object?>;
    final results = <DiscoveryCandidate>[];

    for (final raw in songs) {
      if (raw is! Map<Object?, Object?>) continue;
      final title = (raw['title'] as String?)?.trim() ?? '';
      final urlStr = (raw['url'] as String?)?.trim() ?? '';
      if (title.isEmpty || urlStr.isEmpty) continue;

      final Uri resolved;
      try {
        resolved = catalogUri.resolve(urlStr);
      } catch (_) {
        continue;
      }
      if (resolved.scheme != 'http' && resolved.scheme != 'https') continue;

      final artist = (raw['artist'] as String?)?.trim() ?? '';
      final instrument =
          ((raw['instrument'] as String?)?.trim().toLowerCase() ?? 'any');
      final rawFormat = (raw['format'] as String?)?.trim().toLowerCase();
      final format = rawFormat != null && rawFormat.isNotEmpty
          ? (rawFormat.startsWith('.') ? rawFormat : '.$rawFormat')
          : '.chopro';
      final pageUrl = (raw['pageUrl'] as String?)?.trim();
      final license = (raw['license'] as String?)?.trim() ?? defaultLicense;

      results.add(
        DiscoveryCandidate(
          id: 'custom:${resolved.toString().toLowerCase()}',
          title: title,
          artist: artist,
          instrument: instrument.isEmpty ? 'any' : instrument,
          sourceType: DiscoverySourceType.custom,
          sourceName: catalogName,
          downloadUrl: resolved.toString(),
          pageUrl: pageUrl?.isNotEmpty == true ? pageUrl : catalogUri.toString(),
          format: format,
          licenseNote: license,
        ),
      );
    }
    return List<DiscoveryCandidate>.unmodifiable(results);
  }
}
