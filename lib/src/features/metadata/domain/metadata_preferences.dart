import 'package:flutter/foundation.dart';

enum MetadataReleaseSelectionMode {
  ask('ask'),
  autoEarliest('auto_earliest'),
  autoBestMatch('auto_best_match');

  const MetadataReleaseSelectionMode(this.id);

  final String id;

  static MetadataReleaseSelectionMode fromId(String? id) {
    for (final mode in values) {
      if (mode.id == id) return mode;
    }
    return MetadataReleaseSelectionMode.ask;
  }
}

enum MetadataNoMatchBehavior {
  allowManualEdit('allow_manual_edit'),
  showMessageOnly('show_message_only');

  const MetadataNoMatchBehavior(this.id);

  final String id;

  static MetadataNoMatchBehavior fromId(String? id) {
    for (final behavior in values) {
      if (behavior.id == id) return behavior;
    }
    return MetadataNoMatchBehavior.allowManualEdit;
  }
}

@immutable
class MetadataPreferences {
  static const int defaultCacheTtlDays = 30;
  static const int defaultConfidentScoreThreshold = 60;
  static const int defaultSearchResultLimit = 20;
  static const int defaultRateLimitMs = 1100;
  static const int minRateLimitMs = 1000;
  static const String defaultBaseUrl = 'https://musicbrainz.org/ws/2';

  const MetadataPreferences({
    this.enableFilenameMatching = true,
    this.enableAutomaticLookup = false,
    this.releaseSelectionMode = MetadataReleaseSelectionMode.ask,
    this.noMatchBehavior = MetadataNoMatchBehavior.allowManualEdit,
    this.cacheTtlDays = defaultCacheTtlDays,
    this.confidentScoreThreshold = defaultConfidentScoreThreshold,
    this.searchResultLimit = defaultSearchResultLimit,
    this.rateLimitMs = defaultRateLimitMs,
    this.baseUrl = defaultBaseUrl,
  });

  final bool enableFilenameMatching;
  final bool enableAutomaticLookup;
  final MetadataReleaseSelectionMode releaseSelectionMode;
  final MetadataNoMatchBehavior noMatchBehavior;
  final int cacheTtlDays;
  final int confidentScoreThreshold;
  final int searchResultLimit;
  final int rateLimitMs;
  final String baseUrl;

  Duration get cacheTtl => Duration(days: cacheTtlDays.clamp(1, 365));
  Duration get rateLimitInterval =>
      Duration(milliseconds: rateLimitMs < minRateLimitMs ? minRateLimitMs : rateLimitMs);

  MetadataPreferences copyWith({
    bool? enableFilenameMatching,
    bool? enableAutomaticLookup,
    MetadataReleaseSelectionMode? releaseSelectionMode,
    MetadataNoMatchBehavior? noMatchBehavior,
    int? cacheTtlDays,
    int? confidentScoreThreshold,
    int? searchResultLimit,
    int? rateLimitMs,
    String? baseUrl,
  }) {
    return MetadataPreferences(
      enableFilenameMatching:
          enableFilenameMatching ?? this.enableFilenameMatching,
      enableAutomaticLookup:
          enableAutomaticLookup ?? this.enableAutomaticLookup,
      releaseSelectionMode: releaseSelectionMode ?? this.releaseSelectionMode,
      noMatchBehavior: noMatchBehavior ?? this.noMatchBehavior,
      cacheTtlDays: (cacheTtlDays ?? this.cacheTtlDays).clamp(1, 365),
      confidentScoreThreshold:
          (confidentScoreThreshold ?? this.confidentScoreThreshold).clamp(
            0,
            100,
          ),
      searchResultLimit: (searchResultLimit ?? this.searchResultLimit).clamp(
        1,
        25,
      ),
      rateLimitMs: (rateLimitMs ?? this.rateLimitMs) < minRateLimitMs
          ? minRateLimitMs
          : (rateLimitMs ?? this.rateLimitMs),
      baseUrl: (baseUrl ?? this.baseUrl).trim().isEmpty
          ? defaultBaseUrl
          : (baseUrl ?? this.baseUrl).trim(),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'enableFilenameMatching': enableFilenameMatching,
    'enableAutomaticLookup': enableAutomaticLookup,
    'releaseSelectionMode': releaseSelectionMode.id,
    'noMatchBehavior': noMatchBehavior.id,
    'cacheTtlDays': cacheTtlDays,
    'confidentScoreThreshold': confidentScoreThreshold,
    'searchResultLimit': searchResultLimit,
    'rateLimitMs': rateLimitMs,
    'baseUrl': baseUrl,
  };

  factory MetadataPreferences.fromJson(Map<String, Object?> json) {
    final rawRateLimit =
        (json['rateLimitMs'] as num?)?.toInt() ?? defaultRateLimitMs;
    final rawBaseUrl = (json['baseUrl'] as String?)?.trim();
    return MetadataPreferences(
      enableFilenameMatching: json['enableFilenameMatching'] as bool? ?? true,
      enableAutomaticLookup: json['enableAutomaticLookup'] as bool? ?? false,
      releaseSelectionMode: MetadataReleaseSelectionMode.fromId(
        json['releaseSelectionMode'] as String?,
      ),
      noMatchBehavior: MetadataNoMatchBehavior.fromId(
        json['noMatchBehavior'] as String?,
      ),
      cacheTtlDays:
          ((json['cacheTtlDays'] as num?)?.toInt() ?? defaultCacheTtlDays)
              .clamp(1, 365),
      confidentScoreThreshold:
          ((json['confidentScoreThreshold'] as num?)?.toInt() ??
                  defaultConfidentScoreThreshold)
              .clamp(0, 100),
      searchResultLimit:
          ((json['searchResultLimit'] as num?)?.toInt() ??
                  defaultSearchResultLimit)
              .clamp(1, 25),
      rateLimitMs: rawRateLimit < minRateLimitMs
          ? minRateLimitMs
          : rawRateLimit,
      baseUrl: (rawBaseUrl == null || rawBaseUrl.isEmpty)
          ? defaultBaseUrl
          : rawBaseUrl,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is MetadataPreferences &&
            enableFilenameMatching == other.enableFilenameMatching &&
            enableAutomaticLookup == other.enableAutomaticLookup &&
            releaseSelectionMode == other.releaseSelectionMode &&
            noMatchBehavior == other.noMatchBehavior &&
            cacheTtlDays == other.cacheTtlDays &&
            confidentScoreThreshold == other.confidentScoreThreshold &&
            searchResultLimit == other.searchResultLimit &&
            rateLimitMs == other.rateLimitMs &&
            baseUrl == other.baseUrl;
  }

  @override
  int get hashCode => Object.hash(
    enableFilenameMatching,
    enableAutomaticLookup,
    releaseSelectionMode,
    noMatchBehavior,
    cacheTtlDays,
    confidentScoreThreshold,
    searchResultLimit,
    rateLimitMs,
    baseUrl,
  );
}
