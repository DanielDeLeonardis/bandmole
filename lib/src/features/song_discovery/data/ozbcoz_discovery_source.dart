import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/src/features/song_discovery/data/discovery_http_client.dart';
import 'package:bandmole/src/features/song_discovery/domain/chordpro_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_service.dart';

/// Built-in community archive adapter for OzBCoz free ChordPro songbooks
/// (`https://ozbcoz.com/Songs/cp/index.php?instr=...`).
///
/// Queries OzBCoz's public JSON song catalog (`songs_ajax.php?cat=99&type=99&max=99`)
/// once per 24 hours, caches it locally in [DiscoveryCacheRepository] so user
/// searches and instrument switches run instantaneously offline/locally, and
/// downloads individual ChordPro files on demand via
/// `https://ozbcoz.com/Songs/cp/get_pro.php?ID=<id>&instr=<legacyInstr>`.
///
/// Also supports HTML index pages (including direct `.pro` or `get_pro.php`
/// anchors) as a fallback when a non-JSON HTML payload is returned.
class OzBCozDiscoverySource implements ChordProDiscoverySource {
  OzBCozDiscoverySource({
    required this.httpClient,
    required this.cacheRepository,
    this.catalogUrl =
        'https://ozbcoz.com/Songs/songs_ajax.php?cat=99&type=99&max=99',
    this.downloadBaseUrl = 'https://ozbcoz.com/Songs/cp/get_pro.php',
    this.baseUrl = 'https://ozbcoz.com/Songs/cp/index.php',
    this.cacheTtl = const Duration(hours: 24),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final DiscoveryHttpClient httpClient;
  final DiscoveryCacheRepository cacheRepository;
  final String catalogUrl;
  final String downloadBaseUrl;
  final String baseUrl;
  final Duration cacheTtl;
  final DateTime Function() _now;

  static const String catalogCacheKey = 'ozbcoz:ajax:catalog';

  /// Maps BandMole discovery instrument IDs to OzBCoz `get_pro.php?instr=...`
  /// legacy instrument identifiers (`INSTR_TO_LEGACY` on ozbcoz.com).
  static const Map<String, String> instrumentQueryMap = <String, String>{
    'guitar': 'guitar',
    'ukulele': 'soprano',
    'baritone': 'baritone',
    'banjo': 'banjo',
    'mandolin': 'mandolin',
  };

  @override
  DiscoverySourceType get sourceType => DiscoverySourceType.ozbcoz;

  @override
  String get displayName => 'OzBCoz';

  @override
  Future<DiscoveryAdapterCatalogResult> fetchCatalog({
    String? instrument,
    String? keyword,
    bool forceRefresh = false,
  }) async {
    final normalizedInstr = instrument?.trim().toLowerCase();
    // If the user explicitly asked for an instrument OzBCoz does not publish
    // (e.g. bass), return an empty result cleanly without wasting network calls.
    if (normalizedInstr != null &&
        normalizedInstr.isNotEmpty &&
        normalizedInstr != 'any' &&
        !instrumentQueryMap.containsKey(normalizedInstr)) {
      return const DiscoveryAdapterCatalogResult(
        candidates: <DiscoveryCandidate>[],
      );
    }
    final targetInstrument =
        normalizedInstr != null &&
            instrumentQueryMap.containsKey(normalizedInstr)
        ? normalizedInstr
        : 'guitar';

    final cached = await cacheRepository.getCatalog(catalogCacheKey);
    List<DiscoveryCandidate> catalogCandidates;
    var usedOfflineCache = false;
    var corsBlocked = false;
    String? warning;

    if (!forceRefresh &&
        cached != null &&
        cached.candidates.isNotEmpty &&
        !cached.isExpired(now: _now(), ttl: cacheTtl)) {
      catalogCandidates = _adaptCandidatesForInstrument(
        cached.candidates,
        targetInstrument,
      );
    } else {
      final uri = Uri.parse(catalogUrl);
      try {
        final response = await httpClient.get(
          uri,
          ifNoneMatch: cached?.etag,
          accept: 'application/json,text/html;q=0.8,*/*;q=0.5',
        );
        if (response.notModified && cached != null) {
          if (cached.candidates.isNotEmpty) {
            await cacheRepository.putCatalog(
              catalogCacheKey,
              cached.candidates,
              etag: response.etag ?? cached.etag,
            );
          }
          catalogCandidates = _adaptCandidatesForInstrument(
            cached.candidates,
            targetInstrument,
          );
        } else {
          final payload = DiscoveryService.decodeResponseBytes(response.bytes);
          final parsed = _parseCatalogPayload(
            payload: payload,
            requestUri: uri,
            instrument: targetInstrument,
          );
          if (parsed.isNotEmpty) {
            await cacheRepository.putCatalog(
              catalogCacheKey,
              parsed,
              etag: response.etag,
            );
          }
          catalogCandidates = parsed;
        }
      } on DiscoveryException catch (error) {
        corsBlocked = error.code == DiscoveryErrorCode.corsBlocked;
        warning = error.detail ?? error.code.name;
        if (cached != null && cached.candidates.isNotEmpty) {
          usedOfflineCache = true;
          catalogCandidates = _adaptCandidatesForInstrument(
            cached.candidates,
            targetInstrument,
          );
        } else {
          catalogCandidates = const <DiscoveryCandidate>[];
        }
      }
    }

    // Supplement with OzBCoz's server-side `songs_ajax.php?search=<term>` when
    // the user searched a keyword that has zero local hits in `cat=99` (covering
    // Christmas, Songs-new, Halloween, Formby, Medley, Spoof & writer matches).
    final trimmedKeyword = keyword?.trim() ?? '';
    if (trimmedKeyword.length >= 2 && !usedOfflineCache && !corsBlocked) {
      final hasLocalHit = _hasKeywordHit(catalogCandidates, trimmedKeyword);
      if (!hasLocalHit) {
        final extra = await _fetchKeywordSupplement(
          keyword: trimmedKeyword,
          instrument: targetInstrument,
          forceRefresh: forceRefresh,
        );
        if (extra.isNotEmpty) {
          final merged = <DiscoveryCandidate>[...catalogCandidates];
          final seen = merged.map((c) => c.downloadUrl.toLowerCase()).toSet();
          for (final item in extra) {
            if (seen.add(item.downloadUrl.toLowerCase())) {
              merged.add(item);
            }
          }
          catalogCandidates = List<DiscoveryCandidate>.unmodifiable(merged);
        }
      }
    }

    return DiscoveryAdapterCatalogResult(
      candidates: catalogCandidates,
      usedOfflineCache: usedOfflineCache,
      corsBlocked: corsBlocked,
      warning: warning,
    );
  }

  static bool _hasKeywordHit(
    List<DiscoveryCandidate> candidates,
    String keyword,
  ) {
    final terms = keyword
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    if (terms.isEmpty) return true;
    for (final c in candidates) {
      final hay = '${c.title} ${c.artist}'.toLowerCase();
      if (terms.every(hay.contains)) return true;
    }
    return false;
  }

  Future<List<DiscoveryCandidate>> _fetchKeywordSupplement({
    required String keyword,
    required String instrument,
    required bool forceRefresh,
  }) async {
    final normalizedKey = keyword.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final cacheKey = 'ozbcoz:search:$normalizedKey';
    final cached = await cacheRepository.getCatalog(cacheKey);
    if (!forceRefresh &&
        cached != null &&
        !cached.isExpired(now: _now(), ttl: cacheTtl)) {
      return _adaptCandidatesForInstrument(cached.candidates, instrument);
    }

    final searchUri = Uri.parse(catalogUrl).replace(
      queryParameters: <String, String>{'search': keyword},
    );
    try {
      final response = await httpClient.get(
        searchUri,
        accept: 'application/json',
      );
      final payload = DiscoveryService.decodeResponseBytes(response.bytes);
      final parsed = _parseCatalogPayload(
        payload: payload,
        requestUri: searchUri,
        instrument: instrument,
      );
      if (parsed.isNotEmpty) {
        await cacheRepository.putCatalog(
          cacheKey,
          parsed,
          etag: response.etag,
        );
      }
      return parsed;
    } on DiscoveryException {
      return cached == null
          ? const <DiscoveryCandidate>[]
          : _adaptCandidatesForInstrument(cached.candidates, instrument);
    }
  }

  List<DiscoveryCandidate> _parseCatalogPayload({
    required String payload,
    required Uri requestUri,
    required String instrument,
  }) {
    final trimmed = payload.trimLeft();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      return parseAjaxCatalogJson(
        jsonText: payload,
        instrument: instrument,
        downloadBaseUrl: downloadBaseUrl,
        pageBaseUrl: baseUrl,
      );
    }
    return parseIndexHtml(
      html: payload,
      pageUri: requestUri,
      instrument: instrument,
    );
  }

  /// Rewrites cached OzBCoz candidates for [targetInstrument] locally so
  /// switching between Guitar, Ukulele, Baritone, Mandolin, and Banjo requires
  /// zero extra network requests.
  List<DiscoveryCandidate> _adaptCandidatesForInstrument(
    List<DiscoveryCandidate> cachedCandidates,
    String targetInstrument,
  ) {
    final legacyInstr = instrumentQueryMap[targetInstrument] ?? 'guitar';
    final pageUri = Uri.parse(baseUrl).replace(
      queryParameters: <String, String>{'instr': targetInstrument},
    );
    final downloadUriBase = Uri.parse(downloadBaseUrl);

    return List<DiscoveryCandidate>.unmodifiable(
      cachedCandidates.map((c) {
        if (c.instrument == targetInstrument) return c;
        final uri = Uri.tryParse(c.downloadUrl);
        final songId = uri?.queryParameters['ID'] ?? uri?.queryParameters['id'];
        if (songId == null || songId.isEmpty) {
          return DiscoveryCandidate(
            id: 'ozbcoz:$targetInstrument:${c.downloadUrl.toLowerCase()}',
            title: c.title,
            artist: c.artist,
            instrument: targetInstrument,
            sourceType: c.sourceType,
            sourceName: c.sourceName,
            downloadUrl: c.downloadUrl,
            pageUrl: pageUri.toString(),
            format: c.format,
            licenseNote: c.licenseNote,
          );
        }
        final updatedDownload = downloadUriBase
            .replace(
              queryParameters: <String, String>{
                'ID': songId,
                'instr': legacyInstr,
              },
            )
            .toString();
        return DiscoveryCandidate(
          id: 'ozbcoz:$targetInstrument:$songId',
          title: c.title,
          artist: c.artist,
          instrument: targetInstrument,
          sourceType: DiscoverySourceType.ozbcoz,
          sourceName: 'OzBCoz',
          downloadUrl: updatedDownload,
          pageUrl: pageUri.toString(),
          format: '.pro',
          licenseNote: c.licenseNote,
        );
      }),
    );
  }

  @override
  Future<({String text, Uint8List bytes})> fetchSongContent(
    DiscoveryCandidate candidate,
  ) async {
    final uri = Uri.parse(candidate.downloadUrl);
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

  /// Parses OzBCoz's `songs_ajax.php` JSON payload into normalized
  /// [DiscoveryCandidate]s pointing to `get_pro.php?ID=<id>&instr=<legacyInstr>`.
  static List<DiscoveryCandidate> parseAjaxCatalogJson({
    required String jsonText,
    required String instrument,
    String downloadBaseUrl = 'https://ozbcoz.com/Songs/cp/get_pro.php',
    String pageBaseUrl = 'https://ozbcoz.com/Songs/cp/index.php',
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (error) {
      throw DiscoveryException(
        DiscoveryErrorCode.invalidPayload,
        'Malformed OzBCoz catalog JSON: $error',
      );
    }

    final List<Object?> rawSongs;
    if (decoded is Map<Object?, Object?> && decoded['songs'] is List<Object?>) {
      rawSongs = decoded['songs']! as List<Object?>;
    } else if (decoded is List<Object?>) {
      rawSongs = decoded;
    } else {
      throw const DiscoveryException(
        DiscoveryErrorCode.invalidPayload,
        'OzBCoz catalog JSON is missing a songs list.',
      );
    }

    final legacyInstr = instrumentQueryMap[instrument] ?? 'guitar';
    final downloadBase = Uri.parse(downloadBaseUrl);
    final pageUrl = Uri.parse(pageBaseUrl)
        .replace(queryParameters: <String, String>{'instr': instrument})
        .toString();

    final results = <DiscoveryCandidate>[];
    final seenIds = <String>{};

    for (final entry in rawSongs) {
      if (entry is! Map<Object?, Object?>) continue;
      final rawId = entry['id'];
      final songId = rawId?.toString().trim() ?? '';
      if (songId.isEmpty || !seenIds.add(songId)) continue;

      final chordproFlag = entry['chordpro'];
      if (chordproFlag != null &&
          chordproFlag != 1 &&
          chordproFlag != true &&
          chordproFlag != '1') {
        continue;
      }

      final title = _decodeEntities((entry['title'] as String?) ?? '').trim();
      if (title.isEmpty) continue;
      final artist = _decodeEntities((entry['artist'] as String?) ?? '').trim();

      final downloadUrl = downloadBase
          .replace(
            queryParameters: <String, String>{
              'ID': songId,
              'instr': legacyInstr,
            },
          )
          .toString();

      results.add(
        DiscoveryCandidate(
          id: 'ozbcoz:$instrument:$songId',
          title: title,
          artist: artist,
          instrument: instrument,
          sourceType: DiscoverySourceType.ozbcoz,
          sourceName: 'OzBCoz',
          downloadUrl: downloadUrl,
          pageUrl: pageUrl,
          format: '.pro',
          licenseNote: 'Free public OzBCoz community ChordPro archive',
        ),
      );
    }

    return List<DiscoveryCandidate>.unmodifiable(results);
  }

  /// Parses an OzBCoz HTML index page into normalized [DiscoveryCandidate]s.
  ///
  /// Handles both table rows (`<tr><td><a href="...">Title</a></td><td>Artist</td></tr>`)
  /// and direct anchor lists (`<a href="...pro">Title - Artist</a>` or
  /// `<a href="get_pro.php?ID=...">Title</a>`), resolving relative links
  /// cleanly against [pageUri].
  static List<DiscoveryCandidate> parseIndexHtml({
    required String html,
    required Uri pageUri,
    required String instrument,
  }) {
    final results = <DiscoveryCandidate>[];
    final seenUrls = <String>{};

    final rowPattern = RegExp(
      r'<tr\b[^>]*>(.*?)</tr>',
      caseSensitive: false,
      dotAll: true,
    );
    final cellPattern = RegExp(
      r'<td\b[^>]*>(.*?)</td>',
      caseSensitive: false,
      dotAll: true,
    );
    final anchorPattern = RegExp(
      r'''<a\b[^>]*href\s*=\s*(?:"([^"]+)"|'([^']+)'|([^\s>]+))[^>]*>(.*?)</a>''',
      caseSensitive: false,
      dotAll: true,
    );

    void addCandidate(String rawHref, String rawTitle, String rawArtist) {
      final href = _decodeEntities(rawHref).trim();
      if (!_isChordProHref(href)) return;
      final resolved = _resolveSafeHttpUri(pageUri, href);
      if (resolved == null) return;
      final urlKey = resolved.toString().toLowerCase();
      if (!seenUrls.add(urlKey)) return;

      final cleanTitleCell = _stripTags(rawTitle);
      final cleanArtistCell = _stripTags(rawArtist);
      String title = cleanTitleCell;
      String artist = cleanArtistCell;

      if (artist.isEmpty) {
        final split = _splitTitleArtist(cleanTitleCell);
        title = split.title;
        artist = split.artist;
      }
      if (title.isEmpty) {
        title = _titleFromUri(resolved);
      }

      results.add(
        DiscoveryCandidate(
          id: 'ozbcoz:$instrument:$urlKey',
          title: title,
          artist: artist,
          instrument: instrument,
          sourceType: DiscoverySourceType.ozbcoz,
          sourceName: 'OzBCoz',
          downloadUrl: resolved.toString(),
          pageUrl: pageUri.toString(),
          format: _extensionFromUri(resolved),
          licenseNote: 'Free public OzBCoz community ChordPro archive',
        ),
      );
    }

    for (final rowMatch in rowPattern.allMatches(html)) {
      final rowHtml = rowMatch.group(1) ?? '';
      final cells = cellPattern
          .allMatches(rowHtml)
          .map((m) => m.group(1) ?? '')
          .toList(growable: false);
      if (cells.isEmpty) continue;
      for (var i = 0; i < cells.length; i++) {
        for (final a in anchorPattern.allMatches(cells[i])) {
          final href = a.group(1) ?? a.group(2) ?? a.group(3) ?? '';
          final text = a.group(4) ?? '';
          final nextCell = i + 1 < cells.length ? cells[i + 1] : '';
          final artistCell = _containsChordProAnchor(nextCell, anchorPattern)
              ? ''
              : nextCell;
          addCandidate(href, text, artistCell);
        }
      }
    }

    for (final a in anchorPattern.allMatches(html)) {
      final href = a.group(1) ?? a.group(2) ?? a.group(3) ?? '';
      final text = a.group(4) ?? '';
      addCandidate(href, text, '');
    }

    return List<DiscoveryCandidate>.unmodifiable(results);
  }

  static bool _containsChordProAnchor(String html, RegExp anchorPattern) {
    for (final m in anchorPattern.allMatches(html)) {
      final href = m.group(1) ?? m.group(2) ?? m.group(3) ?? '';
      if (_isChordProHref(href)) return true;
    }
    return false;
  }

  static bool _isChordProHref(String href) {
    final lower = href.toLowerCase();
    final pathOnly = lower.split('?').first.split('#').first;
    if (pathOnly.endsWith('.pro') ||
        pathOnly.endsWith('.cho') ||
        pathOnly.endsWith('.chopro') ||
        pathOnly.endsWith('.chordpro') ||
        pathOnly.endsWith('.crd')) {
      return true;
    }
    return pathOnly.endsWith('get_pro.php') && lower.contains('id=');
  }

  static Uri? _resolveSafeHttpUri(Uri base, String href) {
    try {
      final resolved = base.resolve(href);
      if (resolved.scheme != 'http' && resolved.scheme != 'https') {
        return null;
      }
      return resolved;
    } catch (_) {
      return null;
    }
  }

  static String _extensionFromUri(Uri uri) {
    final seg = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
    final match = RegExp(
      r'\.(pro|cho|chopro|chordpro|crd)$',
      caseSensitive: false,
    ).firstMatch(seg);
    return match?.group(0)?.toLowerCase() ?? '.pro';
  }

  static String _titleFromUri(Uri uri) {
    final seg = uri.pathSegments.isNotEmpty
        ? Uri.decodeComponent(uri.pathSegments.last)
        : 'Song';
    return seg
        .replaceFirst(RegExp(r'\.[^.]+$'), '')
        .replaceAll('_', ' ')
        .trim();
  }

  static ({String title, String artist}) _splitTitleArtist(String text) {
    final match = RegExp(r'^(.+?)\s+[-–—]\s+(.+)$').firstMatch(text);
    if (match != null) {
      return (title: match.group(1)!.trim(), artist: match.group(2)!.trim());
    }
    return (title: text.trim(), artist: '');
  }

  static String _stripTags(String html) {
    final noTags = html.replaceAll(RegExp(r'<[^>]*>'), ' ');
    return _decodeEntities(noTags).replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _decodeEntities(String input) {
    final named = input
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&rsquo;', '\u2019')
        .replaceAll('&lsquo;', '\u2018')
        .replaceAll('&rdquo;', '\u201D')
        .replaceAll('&ldquo;', '\u201C')
        .replaceAll('&ndash;', '\u2013')
        .replaceAll('&mdash;', '\u2014')
        .replaceAll('&hellip;', '\u2026')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ');
    return named.replaceAllMapped(
      RegExp(r'&#(?:x([0-9a-fA-F]+)|(\d+));'),
      (match) {
        final hex = match.group(1);
        final dec = match.group(2);
        final codePoint = hex != null
            ? int.tryParse(hex, radix: 16)
            : int.tryParse(dec ?? '');
        if (codePoint == null || codePoint <= 0 || codePoint > 0x10FFFF) {
          return match.group(0)!;
        }
        return String.fromCharCode(codePoint);
      },
    );
  }
}
