import 'package:bandmole/src/features/chordpro_editor/domain/text_compatibility_scanner.dart';
import 'package:flutter/foundation.dart';

/// Supported online ChordPro discovery adapter types.
enum DiscoverySourceType {
  ozbcoz('ozbcoz'),
  github('github'),
  custom('custom');

  const DiscoverySourceType(this.id);
  final String id;

  static DiscoverySourceType fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    return DiscoverySourceType.custom;
  }
}

/// Kind of user-configured custom discovery source.
enum CustomSourceKind {
  jsonCatalog('json_catalog'),
  githubRepo('github_repo');

  const CustomSourceKind(this.id);
  final String id;

  static CustomSourceKind fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    return CustomSourceKind.jsonCatalog;
  }
}

/// Categorized discovery error codes for localized UI handling.
enum DiscoveryErrorCode {
  networkError,
  rateLimited,
  notFound,
  corsBlocked,
  invalidPayload,
  invalidUrl,
  fileTooLarge,
}

class DiscoveryException implements Exception {
  const DiscoveryException(this.code, [this.detail]);

  final DiscoveryErrorCode code;
  final String? detail;

  @override
  String toString() =>
      detail == null ? 'DiscoveryException(${code.name})' : '${code.name}: $detail';
}

/// User-configured custom catalog URL or GitHub `owner/repo` source.
@immutable
class CustomDiscoverySourceConfig {
  const CustomDiscoverySourceConfig({
    required this.id,
    required this.name,
    required this.url,
    required this.kind,
    this.enabled = true,
  });

  final String id;
  final String name;
  final String url;
  final CustomSourceKind kind;
  final bool enabled;

  CustomDiscoverySourceConfig copyWith({
    String? id,
    String? name,
    String? url,
    CustomSourceKind? kind,
    bool? enabled,
  }) {
    return CustomDiscoverySourceConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      url: url ?? this.url,
      kind: kind ?? this.kind,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'name': name,
    'url': url,
    'kind': kind.id,
    'enabled': enabled,
  };

  factory CustomDiscoverySourceConfig.fromJson(Map<String, Object?> json) {
    return CustomDiscoverySourceConfig(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      url: (json['url'] as String?) ?? '',
      kind: CustomSourceKind.fromId(json['kind'] as String?),
      enabled: (json['enabled'] as bool?) ?? true,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CustomDiscoverySourceConfig &&
          other.id == id &&
          other.name == name &&
          other.url == url &&
          other.kind == kind &&
          other.enabled == enabled;

  @override
  int get hashCode => Object.hash(id, name, url, kind, enabled);
}

/// A single candidate ChordPro file discovered from an online source.
@immutable
class DiscoveryCandidate {
  const DiscoveryCandidate({
    required this.id,
    required this.title,
    required this.artist,
    required this.instrument,
    required this.sourceType,
    required this.sourceName,
    required this.downloadUrl,
    this.pageUrl,
    this.format = '.pro',
    this.licenseNote,
  });

  final String id;
  final String title;
  final String artist;

  /// Normalized instrument tag (`guitar`, `ukulele`, `baritone`, `bass`,
  /// `mandolin`, `banjo`, or `any`).
  final String instrument;

  final DiscoverySourceType sourceType;
  final String sourceName;
  final String downloadUrl;
  final String? pageUrl;
  final String format;
  final String? licenseNote;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'artist': artist,
    'instrument': instrument,
    'sourceType': sourceType.id,
    'sourceName': sourceName,
    'downloadUrl': downloadUrl,
    if (pageUrl != null) 'pageUrl': pageUrl,
    'format': format,
    if (licenseNote != null) 'licenseNote': licenseNote,
  };

  factory DiscoveryCandidate.fromJson(Map<String, Object?> json) {
    return DiscoveryCandidate(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      artist: (json['artist'] as String?) ?? '',
      instrument: ((json['instrument'] as String?) ?? 'any').toLowerCase(),
      sourceType: DiscoverySourceType.fromId(json['sourceType'] as String?),
      sourceName: (json['sourceName'] as String?) ?? '',
      downloadUrl: (json['downloadUrl'] as String?) ?? '',
      pageUrl: json['pageUrl'] as String?,
      format: (json['format'] as String?) ?? '.pro',
      licenseNote: json['licenseNote'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DiscoveryCandidate &&
          other.id == id &&
          other.title == title &&
          other.artist == artist &&
          other.instrument == instrument &&
          other.sourceType == sourceType &&
          other.sourceName == sourceName &&
          other.downloadUrl == downloadUrl &&
          other.pageUrl == pageUrl &&
          other.format == format &&
          other.licenseNote == licenseNote;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    artist,
    instrument,
    sourceType,
    sourceName,
    downloadUrl,
    pageUrl,
    format,
    licenseNote,
  );
}

/// Search parameters entered by the user on `/discover`.
@immutable
class DiscoverySearchQuery {
  const DiscoverySearchQuery({
    this.keyword = '',
    this.artist = '',
    this.instrument = 'any',
    this.sourceFilter,
  });

  final String keyword;
  final String artist;
  final String instrument;
  final DiscoverySourceType? sourceFilter;
}

/// Cached catalog record stored in SQLite or SharedPreferences.
@immutable
class DiscoveryCachedCatalog {
  const DiscoveryCachedCatalog({
    required this.cacheKey,
    required this.candidates,
    required this.cachedAt,
    this.etag,
  });

  final String cacheKey;
  final List<DiscoveryCandidate> candidates;
  final DateTime cachedAt;
  final String? etag;

  bool isExpired({
    required DateTime now,
    Duration ttl = const Duration(hours: 24),
  }) => now.difference(cachedAt) > ttl;
}

/// Aggregated catalog search result returned by [DiscoveryService.search].
@immutable
class DiscoverySearchResult {
  const DiscoverySearchResult({
    required this.candidates,
    this.warnings = const <String>[],
    this.usedOfflineCache = false,
    this.corsBlocked = false,
  });

  final List<DiscoveryCandidate> candidates;
  final List<String> warnings;
  final bool usedOfflineCache;
  final bool corsBlocked;
}

/// Downloaded candidate ready for live ChordPro preview, character hygiene
/// review, and folder-targeted import.
@immutable
class DiscoveryPreviewContent {
  const DiscoveryPreviewContent({
    required this.candidate,
    required this.rawText,
    required this.cleanedText,
    required this.compatibilityReport,
    this.rawBytes,
  });

  final DiscoveryCandidate candidate;
  final String rawText;
  final String cleanedText;
  final TextCompatibilityReport compatibilityReport;
  final Uint8List? rawBytes;

  bool get hasPortabilityIssues =>
      compatibilityReport.issues.isNotEmpty && cleanedText != rawText;

  String textForImport({required bool applyCleanup}) =>
      applyCleanup && hasPortabilityIssues ? cleanedText : rawText;
}
