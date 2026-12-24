import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/src/features/song_discovery/data/discovery_http_client.dart';
import 'package:bandmole/src/features/song_discovery/domain/chordpro_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_service.dart';

/// Descriptor for an open GitHub ChordPro repository.
class GitHubRepoSpec {
  const GitHubRepoSpec({
    required this.owner,
    required this.repo,
    this.branch = 'main',
    this.displayName,
    this.licenseNote = 'Public GitHub ChordPro repository',
  });

  final String owner;
  final String repo;
  final String branch;
  final String? displayName;
  final String licenseNote;

  String get fullName => '$owner/$repo';

  /// Parses `owner/repo`, `owner/repo@branch`, or `https://github.com/owner/repo`.
  static GitHubRepoSpec? tryParse(String raw, {String? displayName}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final urlMatch = RegExp(
      r'^https?://github\.com/([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+?)(?:\.git)?(?:/tree/([^/\s]+))?/?$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (urlMatch != null) {
      return GitHubRepoSpec(
        owner: urlMatch.group(1)!,
        repo: urlMatch.group(2)!,
        branch: urlMatch.group(3) ?? 'main',
        displayName: displayName,
      );
    }

    final shortMatch = RegExp(
      r'^([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)(?:@([^\s]+))?$',
    ).firstMatch(trimmed);
    if (shortMatch != null) {
      return GitHubRepoSpec(
        owner: shortMatch.group(1)!,
        repo: shortMatch.group(2)!,
        branch: shortMatch.group(3) ?? 'main',
        displayName: displayName,
      );
    }
    return null;
  }
}

/// Open public-domain / community GitHub repository adapter using GitHub's
/// public Trees API (`If-None-Match` ETag + 24-hour cache) and raw file URLs.
class GitHubChordProDiscoverySource implements ChordProDiscoverySource {
  GitHubChordProDiscoverySource({
    required this.httpClient,
    required this.cacheRepository,
    this.builtInRepos = defaultPublicRepos,
    this.apiBaseUrl = 'https://api.github.com',
    this.rawBaseUrl = 'https://raw.githubusercontent.com',
    this.cacheTtl = const Duration(hours: 24),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const List<GitHubRepoSpec> defaultPublicRepos = <GitHubRepoSpec>[
    GitHubRepoSpec(
      owner: 'ChordPro',
      repo: 'chordpro',
      branch: 'master',
      displayName: 'ChordPro Examples (GitHub)',
      licenseNote: 'Open-source ChordPro repository examples',
    ),
  ];

  final DiscoveryHttpClient httpClient;
  final DiscoveryCacheRepository cacheRepository;
  final List<GitHubRepoSpec> builtInRepos;
  final String apiBaseUrl;
  final String rawBaseUrl;
  final Duration cacheTtl;
  final DateTime Function() _now;

  @override
  DiscoverySourceType get sourceType => DiscoverySourceType.github;

  @override
  String get displayName => 'Public Domain / GitHub';

  @override
  Future<DiscoveryAdapterCatalogResult> fetchCatalog({
    String? instrument,
    String? keyword,
    bool forceRefresh = false,
  }) async {
    final customSources = await cacheRepository.loadCustomSources();
    final repos = <GitHubRepoSpec>[...builtInRepos];
    for (final src in customSources) {
      if (!src.enabled || src.kind != CustomSourceKind.githubRepo) continue;
      final parsed = GitHubRepoSpec.tryParse(src.url, displayName: src.name);
      if (parsed != null) repos.add(parsed);
    }

    final allCandidates = <DiscoveryCandidate>[];
    var usedOfflineCache = false;
    var corsBlocked = false;
    final warnings = <String>[];

    for (final repo in repos) {
      final cacheKey = 'github:${repo.owner}/${repo.repo}@${repo.branch}';
      final cached = await cacheRepository.getCatalog(cacheKey);
      if (!forceRefresh &&
          cached != null &&
          !cached.isExpired(now: _now(), ttl: cacheTtl)) {
        allCandidates.addAll(cached.candidates);
        continue;
      }

      final uri = Uri.parse(
        '$apiBaseUrl/repos/${repo.owner}/${repo.repo}/git/trees/${repo.branch}?recursive=1',
      );
      try {
        final response = await httpClient.get(
          uri,
          ifNoneMatch: cached?.etag,
          accept: 'application/vnd.github+json',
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
        final parsed = parseTreeJson(
          jsonText: DiscoveryService.decodeResponseBytes(response.bytes),
          repo: repo,
          rawBaseUrl: rawBaseUrl,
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
        warnings.add('${repo.fullName}: ${error.detail ?? error.code.name}');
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

  /// Parses a GitHub Git Trees JSON response into ChordPro candidates.
  static List<DiscoveryCandidate> parseTreeJson({
    required String jsonText,
    required GitHubRepoSpec repo,
    String rawBaseUrl = 'https://raw.githubusercontent.com',
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (error) {
      throw DiscoveryException(
        DiscoveryErrorCode.invalidPayload,
        'Malformed GitHub tree JSON: $error',
      );
    }
    if (decoded is! Map<Object?, Object?> || decoded['tree'] is! List<Object?>) {
      throw const DiscoveryException(
        DiscoveryErrorCode.invalidPayload,
        'GitHub tree payload is missing a tree list.',
      );
    }

    final tree = decoded['tree']! as List<Object?>;
    final candidates = <DiscoveryCandidate>[];
    final extRegex = RegExp(
      r'\.(cho|pro|chopro|chordpro|crd)$',
      caseSensitive: false,
    );

    for (final item in tree) {
      if (item is! Map<Object?, Object?>) continue;
      if (item['type'] != 'blob') continue;
      final path = item['path'];
      if (path is! String || !extRegex.hasMatch(path)) continue;

      final encodedPath = path
          .split('/')
          .map(Uri.encodeComponent)
          .join('/');
      final downloadUrl =
          '$rawBaseUrl/${repo.owner}/${repo.repo}/${repo.branch}/$encodedPath';
      final pageUrl =
          'https://github.com/${repo.owner}/${repo.repo}/blob/${repo.branch}/$encodedPath';
      final fileName = path.split('/').last;
      final format = extRegex.firstMatch(fileName)!.group(0)!.toLowerCase();
      final baseName = fileName
          .replaceFirst(extRegex, '')
          .replaceAll('_', ' ')
          .trim();

      String title = baseName;
      String artist = '';
      final split = RegExp(r'^(.+?)\s+[-–—]\s+(.+)$').firstMatch(baseName);
      if (split != null) {
        artist = split.group(1)!.trim();
        title = split.group(2)!.trim();
      }

      candidates.add(
        DiscoveryCandidate(
          id: 'github:${repo.fullName}:$path',
          title: title.isEmpty ? fileName : title,
          artist: artist,
          instrument: _inferInstrumentFromPath(path),
          sourceType: DiscoverySourceType.github,
          sourceName: repo.displayName ?? repo.fullName,
          downloadUrl: downloadUrl,
          pageUrl: pageUrl,
          format: format,
          licenseNote: repo.licenseNote,
        ),
      );
    }
    return List<DiscoveryCandidate>.unmodifiable(candidates);
  }

  static String _inferInstrumentFromPath(String path) {
    final lower = path.toLowerCase();
    if (lower.contains('baritone')) return 'baritone';
    if (lower.contains('ukulele') || lower.contains('/uke/')) return 'ukulele';
    if (lower.contains('mandolin')) return 'mandolin';
    if (lower.contains('banjo')) return 'banjo';
    if (lower.contains('bass')) return 'bass';
    if (lower.contains('guitar')) return 'guitar';
    return 'any';
  }
}
