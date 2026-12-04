import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';
import 'package:flutter/foundation.dart';

@immutable
class MetadataQuery {
  const MetadataQuery({this.title = '', this.artist = '', this.release = ''});

  final String title;
  final String artist;
  final String release;

  bool get isEmpty =>
      title.trim().isEmpty && artist.trim().isEmpty && release.trim().isEmpty;

  String get cacheKey {
    String norm(String value) =>
        value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    return 't=${norm(title)}|a=${norm(artist)}|r=${norm(release)}';
  }

  MetadataQuery copyWith({String? title, String? artist, String? release}) {
    return MetadataQuery(
      title: title ?? this.title,
      artist: artist ?? this.artist,
      release: release ?? this.release,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'title': title,
    'artist': artist,
    'release': release,
  };

  factory MetadataQuery.fromJson(Map<String, Object?> json) {
    return MetadataQuery(
      title: json['title'] as String? ?? '',
      artist: json['artist'] as String? ?? '',
      release: json['release'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is MetadataQuery &&
            title == other.title &&
            artist == other.artist &&
            release == other.release;
  }

  @override
  int get hashCode => Object.hash(title, artist, release);
}

@immutable
class MetadataReleaseOption {
  const MetadataReleaseOption({
    required this.id,
    required this.title,
    this.year,
    this.country,
    this.status,
  });

  final String id;
  final String title;
  final String? year;
  final String? country;
  final String? status;

  String get displayLabel {
    final details = <String>[
      if (year != null && year!.isNotEmpty) year!,
      if (country != null && country!.isNotEmpty) country!,
      if (status != null && status!.isNotEmpty) status!,
    ];
    if (details.isEmpty) return title;
    return '$title (${details.join(' · ')})';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'year': year,
    'country': country,
    'status': status,
  };

  factory MetadataReleaseOption.fromJson(Map<String, Object?> json) {
    return MetadataReleaseOption(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      year: json['year'] as String?,
      country: json['country'] as String?,
      status: json['status'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is MetadataReleaseOption &&
            id == other.id &&
            title == other.title &&
            year == other.year &&
            country == other.country &&
            status == other.status;
  }

  @override
  int get hashCode => Object.hash(id, title, year, country, status);
}

@immutable
class MetadataCandidate {
  const MetadataCandidate({
    required this.recordingId,
    required this.score,
    required this.metadata,
    this.releases = const <MetadataReleaseOption>[],
    this.selectedReleaseId,
  });

  static const int confidentScoreThreshold = 60;

  final String recordingId;
  final int score;
  final SongMetadata metadata;
  final List<MetadataReleaseOption> releases;
  final String? selectedReleaseId;

  bool get isConfident => score >= confidentScoreThreshold;

  MetadataReleaseOption? get selectedRelease {
    if (releases.isEmpty) return null;
    if (selectedReleaseId != null) {
      for (final release in releases) {
        if (release.id == selectedReleaseId) return release;
      }
    }
    return releases.first;
  }

  SongMetadata resolvedMetadata({String? releaseId}) {
    final targetId = releaseId ?? selectedReleaseId;
    MetadataReleaseOption? chosen;
    if (targetId != null) {
      for (final release in releases) {
        if (release.id == targetId) {
          chosen = release;
          break;
        }
      }
    }
    chosen ??= releases.isNotEmpty ? releases.first : null;
    if (chosen == null) return metadata;
    return metadata.copyWith(
      album: chosen.title.isNotEmpty ? chosen.title : metadata.album,
      year: chosen.year ?? metadata.year,
    );
  }

  MetadataCandidate copyWith({
    String? recordingId,
    int? score,
    SongMetadata? metadata,
    List<MetadataReleaseOption>? releases,
    String? selectedReleaseId,
    bool clearSelectedRelease = false,
  }) {
    return MetadataCandidate(
      recordingId: recordingId ?? this.recordingId,
      score: score ?? this.score,
      metadata: metadata ?? this.metadata,
      releases: releases ?? this.releases,
      selectedReleaseId: clearSelectedRelease
          ? null
          : (selectedReleaseId ?? this.selectedReleaseId),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'recordingId': recordingId,
    'score': score,
    'metadata': metadata.toJson(),
    'releases': releases.map((release) => release.toJson()).toList(),
    'selectedReleaseId': selectedReleaseId,
  };

  factory MetadataCandidate.fromJson(Map<String, Object?> json) {
    final rawReleases = json['releases'] as List<Object?>? ?? const <Object?>[];
    return MetadataCandidate(
      recordingId: json['recordingId'] as String? ?? '',
      score: (json['score'] as num?)?.toInt() ?? 0,
      metadata: SongMetadata.fromJson(
        (json['metadata'] as Map<Object?, Object?>? ?? const <Object?, Object?>{})
            .cast<String, Object?>(),
      ),
      releases: rawReleases
          .whereType<Map<Object?, Object?>>()
          .map(
            (entry) => MetadataReleaseOption.fromJson(
              entry.cast<String, Object?>(),
            ),
          )
          .toList(growable: false),
      selectedReleaseId: json['selectedReleaseId'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is MetadataCandidate &&
            recordingId == other.recordingId &&
            score == other.score &&
            metadata == other.metadata &&
            listEquals(releases, other.releases) &&
            selectedReleaseId == other.selectedReleaseId;
  }

  @override
  int get hashCode => Object.hash(
    recordingId,
    score,
    metadata,
    Object.hashAll(releases),
    selectedReleaseId,
  );
}

enum MetadataLookupStatus { matched, noMatch, offline, error }

@immutable
class MetadataLookupResult {
  const MetadataLookupResult({
    required this.query,
    required this.status,
    this.candidates = const <MetadataCandidate>[],
    this.fromCache = false,
    this.errorMessage,
  });

  final MetadataQuery query;
  final MetadataLookupStatus status;
  final List<MetadataCandidate> candidates;
  final bool fromCache;
  final String? errorMessage;

  bool get hasMatches => candidates.isNotEmpty;
  bool get hasConfidentMatch => candidates.any((candidate) => candidate.isConfident);
}
