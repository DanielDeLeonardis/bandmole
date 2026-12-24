import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/text_compatibility_scanner.dart';
import 'package:bandmole/src/features/data_transfer/domain/archive_path_validator.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/song_discovery/domain/chordpro_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

typedef DirectUrlFetcher = Future<({String text, Uint8List bytes})> Function(
  Uri uri,
);

/// Pure-Dart orchestrator for online ChordPro discovery:
/// - Queries pluggable [ChordProDiscoverySource] adapters with local filtering
/// - Downloads & scans candidates with [TextCompatibilityScanner]
/// - Validates destination subfolders/filenames via [ArchivePathValidator]
/// - Saves imported songs safely through [ChordProSongStore]
class DiscoveryService {
  const DiscoveryService({
    required this.sources,
    required this.songStore,
    required this.directUrlFetcher,
  });

  final List<ChordProDiscoverySource> sources;
  final ChordProSongStore songStore;
  final DirectUrlFetcher directUrlFetcher;

  static const Set<String> supportedInstruments = <String>{
    'any',
    'guitar',
    'ukulele',
    'baritone',
    'bass',
    'mandolin',
    'banjo',
  };

  /// Queries active sources (or a single filtered source) and filters
  /// candidates locally by keyword, artist, and instrument.
  Future<DiscoverySearchResult> search(
    DiscoverySearchQuery query, {
    bool forceRefresh = false,
  }) async {
    final activeSources = query.sourceFilter == null
        ? sources
        : sources
              .where((s) => s.sourceType == query.sourceFilter)
              .toList(growable: false);

    final allCandidates = <DiscoveryCandidate>[];
    final warnings = <String>[];
    var usedOfflineCache = false;
    var corsBlocked = false;
    final seenUrls = <String>{};

    final requestedInstrument =
        query.instrument.trim().isEmpty || query.instrument == 'any'
        ? null
        : query.instrument.trim().toLowerCase();
    final remoteKeyword = query.keyword.trim().isNotEmpty
        ? query.keyword.trim()
        : (query.artist.trim().isNotEmpty ? query.artist.trim() : null);

    for (final source in activeSources) {
      try {
        final result = await source.fetchCatalog(
          instrument: requestedInstrument,
          keyword: remoteKeyword,
          forceRefresh: forceRefresh,
        );
        if (result.usedOfflineCache) usedOfflineCache = true;
        if (result.corsBlocked) corsBlocked = true;
        if (result.warning != null && result.warning!.trim().isNotEmpty) {
          warnings.add('${source.displayName}: ${result.warning}');
        }
        for (final candidate in result.candidates) {
          final key = candidate.downloadUrl.toLowerCase();
          if (seenUrls.add(key)) {
            allCandidates.add(candidate);
          }
        }
      } on DiscoveryException catch (error) {
        if (error.code == DiscoveryErrorCode.corsBlocked) {
          corsBlocked = true;
        }
        warnings.add('${source.displayName}: ${error.detail ?? error.code.name}');
      } catch (error) {
        warnings.add('${source.displayName}: $error');
      }
    }

    final filtered = filterCandidates(allCandidates, query);
    return DiscoverySearchResult(
      candidates: filtered,
      warnings: List<String>.unmodifiable(warnings),
      usedOfflineCache: usedOfflineCache,
      corsBlocked: corsBlocked,
    );
  }

  /// Pure local filtering & relevance sorting so typing never spams servers.
  static List<DiscoveryCandidate> filterCandidates(
    List<DiscoveryCandidate> candidates,
    DiscoverySearchQuery query,
  ) {
    final kw = query.keyword.trim().toLowerCase();
    final artist = query.artist.trim().toLowerCase();
    final instrument = query.instrument.trim().toLowerCase();

    final matches = candidates.where((c) {
      if (query.sourceFilter != null && c.sourceType != query.sourceFilter) {
        return false;
      }
      if (instrument.isNotEmpty &&
          instrument != 'any' &&
          c.instrument != 'any' &&
          c.instrument != instrument) {
        return false;
      }
      if (artist.isNotEmpty && !c.artist.toLowerCase().contains(artist)) {
        return false;
      }
      if (kw.isNotEmpty) {
        final haystack =
            '${c.title} ${c.artist} ${c.instrument} ${c.sourceName}'
                .toLowerCase();
        final terms = kw.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
        for (final term in terms) {
          if (!haystack.contains(term)) return false;
        }
      }
      return true;
    }).toList();

    matches.sort((a, b) {
      if (kw.isNotEmpty) {
        final aStarts = a.title.toLowerCase().startsWith(kw);
        final bStarts = b.title.toLowerCase().startsWith(kw);
        if (aStarts != bStarts) return aStarts ? -1 : 1;
      }
      final titleCmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
      if (titleCmp != 0) return titleCmp;
      return a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
    });

    return List<DiscoveryCandidate>.unmodifiable(matches);
  }

  /// Downloads [candidate] content on demand and runs Phase 1 character
  /// hygiene analysis to prepare both raw and cleaned previews.
  Future<DiscoveryPreviewContent> loadPreview(
    DiscoveryCandidate candidate,
  ) async {
    final source = sources
        .where((s) => s.sourceType == candidate.sourceType)
        .firstOrNull;
    final fetched = source != null
        ? await source.fetchSongContent(candidate)
        : await directUrlFetcher(_parseHttpUri(candidate.downloadUrl));
    return _buildPreview(candidate, fetched.text, fetched.bytes);
  }

  /// Fetches any direct `http://` or `https://` ChordPro/text URL for preview
  /// and safe import.
  Future<DiscoveryPreviewContent> loadDirectUrlPreview(String rawUrl) async {
    final uri = _parseHttpUri(rawUrl);
    final fetched = await directUrlFetcher(uri);

    final lastSegment = uri.pathSegments.isNotEmpty
        ? Uri.decodeComponent(uri.pathSegments.last)
        : 'imported_song.chopro';
    final formatMatch = RegExp(
      r'\.(cho|pro|chopro|chordpro|crd|txt)$',
      caseSensitive: false,
    ).firstMatch(lastSegment);
    final format = formatMatch?.group(0)?.toLowerCase() ?? '.chopro';
    final urlTitle = lastSegment
        .replaceFirst(RegExp(r'\.[^.]+$'), '')
        .replaceAll('_', ' ')
        .trim();

    final extractedTitle = _extractChordProDirective(
      fetched.text,
      const <String>['title', 't'],
    );
    final extractedArtist = _extractChordProDirective(
      fetched.text,
      const <String>['artist'],
    );
    final title = (extractedTitle != null && extractedTitle.isNotEmpty)
        ? extractedTitle
        : (urlTitle.isEmpty ? uri.host : urlTitle);

    final candidate = DiscoveryCandidate(
      id: 'direct:${uri.toString()}',
      title: title,
      artist: extractedArtist ?? '',
      instrument: 'any',
      sourceType: DiscoverySourceType.custom,
      sourceName: uri.host,
      downloadUrl: uri.toString(),
      pageUrl: uri.toString(),
      format: format,
    );
    return _buildPreview(candidate, fetched.text, fetched.bytes);
  }

  static String? _extractChordProDirective(String text, List<String> names) {
    final joined = names.join('|');
    final match = RegExp(
      '^\\s*\\{(?:$joined)\\s*:\\s*([^}]+)\\}',
      caseSensitive: false,
      multiLine: true,
    ).firstMatch(text);
    return match?.group(1)?.trim();
  }

  static DiscoveryPreviewContent _buildPreview(
    DiscoveryCandidate candidate,
    String text,
    Uint8List bytes,
  ) {
    final report = TextCompatibilityScanner.scan(
      text: text,
      rawBytes: bytes,
      isChordPro: true,
    );
    final safeIssues = report.issues
        .where((i) => i.isSafeAutoFix)
        .toList(growable: false);
    final cleaned = safeIssues.isEmpty
        ? text
        : TextCompatibilityScanner.applyFixes(text, safeIssues);
    return DiscoveryPreviewContent(
      candidate: candidate,
      rawText: text,
      cleanedText: cleaned,
      compatibilityReport: report,
      rawBytes: bytes,
    );
  }

  /// Validates and normalizes an optional subfolder path within the song
  /// library root, throwing [ChordProSaveException] on path traversal or
  /// invalid segments.
  static String normalizeSubfolder(String rawSubfolder) {
    final trimmed = rawSubfolder.trim();
    if (trimmed.isEmpty) return '';
    final normalized = trimmed
        .replaceAll('\\', '/')
        .replaceAll(RegExp(r'/+'), '/')
        .replaceFirst(RegExp(r'^/'), '')
        .replaceFirst(RegExp(r'/$'), '');
    if (normalized.isEmpty) return '';
    if (trimmed.startsWith('/') ||
        trimmed.startsWith('\\') ||
        RegExp(r'^[A-Za-z]:').hasMatch(trimmed)) {
      throw const ChordProSaveException(
        ChordProSaveErrorCode.outsideLibrary,
        detail: 'Subfolder path must be relative to the song library.',
      );
    }
    final String probe;
    try {
      probe = ArchivePathValidator.validateSongRelativePath(
        '$normalized/probe.chopro',
      );
    } on ArchiveValidationException {
      throw const ChordProSaveException(
        ChordProSaveErrorCode.outsideLibrary,
        detail: 'Subfolder path contains invalid or traversal segments.',
      );
    }
    final slash = probe.lastIndexOf('/');
    return slash <= 0 ? '' : probe.substring(0, slash);
  }

  /// Produces a clean base filename (without extension) from a candidate's
  /// title and optional artist.
  static String suggestFileName(DiscoveryCandidate candidate) {
    final raw = candidate.artist.trim().isEmpty
        ? candidate.title.trim()
        : '${candidate.title.trim()} - ${candidate.artist.trim()}';
    final cleaned = raw
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'imported_song';
    return cleaned.length > 80 ? cleaned.substring(0, 80).trim() : cleaned;
  }

  /// Validates and saves [preview] into `[rootDirectory]/[subfolder]/[fileName].chopro`
  /// via [ChordProSongStore]. Never mutates existing files unless [overwrite]
  /// is explicitly `true`.
  Future<SongFile> importSong({
    required String rootDirectory,
    required String subfolder,
    required String fileName,
    required DiscoveryPreviewContent preview,
    bool applyPortabilityCleanup = true,
    bool overwrite = false,
  }) async {
    final normalizedFolder = normalizeSubfolder(subfolder);
    final strippedName = fileName
        .trim()
        .replaceFirst(
          RegExp(r'\.(cho|pro|chopro|chordpro|crd|txt)$', caseSensitive: false),
          '',
        )
        .trim();
    final testRelPath = normalizedFolder.isEmpty
        ? '$strippedName.chopro'
        : '$normalizedFolder/$strippedName.chopro';
    if (strippedName.isEmpty) {
      throw const ChordProSaveException(
        ChordProSaveErrorCode.invalidFilename,
        detail: 'Enter a valid song filename without path separators.',
      );
    }
    try {
      ArchivePathValidator.validateSongRelativePath(testRelPath);
    } on ArchiveValidationException {
      throw const ChordProSaveException(
        ChordProSaveErrorCode.invalidFilename,
        detail: 'Enter a valid song filename without path separators.',
      );
    }

    final text = preview.textForImport(applyCleanup: applyPortabilityCleanup);
    return songStore.save(
      rootDirectory: rootDirectory,
      fileName: strippedName,
      text: text,
      relativeDirectory: normalizedFolder.isEmpty ? null : normalizedFolder,
      createSubfolders: normalizedFolder.isNotEmpty,
      overwrite: overwrite,
    );
  }

  static Uri _parseHttpUri(String rawUrl) {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.trim().isEmpty) {
      throw const DiscoveryException(
        DiscoveryErrorCode.invalidUrl,
        'Enter a valid http:// or https:// URL.',
      );
    }
    return uri;
  }

  /// Decodes raw bytes safely as UTF-8 (allowing malformed bytes so
  /// [TextCompatibilityScanner] can detect Windows-1252 / UTF-16 issues).
  static String decodeResponseBytes(Uint8List bytes) {
    return utf8.decode(bytes, allowMalformed: true);
  }
}
