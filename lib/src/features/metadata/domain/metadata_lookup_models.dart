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
    this.releaseDate,
    this.country,
    this.status,
    this.primaryType,
    this.secondaryTypes = const <String>[],
    this.firstReleaseDate,
    this.artistCredit,
  });

  static final RegExp _fourDigitYear = RegExp(r'\b(\d{4})\b');
  static final RegExp _fullDatePattern = RegExp(
    r'^(\d{4})(?:-(\d{1,2})(?:-(\d{1,2}))?)?',
  );
  static final RegExp _nonOriginalTitlePattern = RegExp(
    r'\b(greatest hits|best of|very best|anthology|ultimate collection|'
    r'the collection|essential|complete recordings|singles collection|'
    r'live at|live in|live from|unplugged|in concert|soundtrack|karaoke|'
    r'tribute to|now that.?s what i call|hits of the)\b',
    caseSensitive: false,
  );

  final String id;
  final String title;
  final String? year;
  final String? releaseDate;
  final String? country;
  final String? status;
  final String? primaryType;
  final List<String> secondaryTypes;
  final String? firstReleaseDate;
  final String? artistCredit;

  bool get isOfficial => status?.trim().toLowerCase() == 'official';

  bool get isVariousArtists {
    final ac = artistCredit?.trim().toLowerCase() ?? '';
    return ac == 'various artists' ||
        ac == 'va' ||
        ac.contains('various artists');
  }

  bool get looksLikeNonOriginalAlbumTitle =>
      _nonOriginalTitlePattern.hasMatch(title);

  bool get isStudioAlbum =>
      primaryType?.trim().toLowerCase() == 'album' &&
      secondaryTypes.isEmpty &&
      !isVariousArtists &&
      !looksLikeNonOriginalAlbumTitle;

  bool get hasReleaseGroupInfo =>
      (primaryType != null && primaryType!.trim().isNotEmpty) ||
      secondaryTypes.isNotEmpty;

  int? get parsedYear {
    final direct = int.tryParse(year?.trim() ?? '');
    if (direct != null) return direct;
    for (final raw in <String?>[releaseDate, firstReleaseDate]) {
      final trimmed = raw?.trim();
      if (trimmed == null || trimmed.isEmpty) continue;
      final match = _fourDigitYear.firstMatch(trimmed);
      if (match != null) return int.tryParse(match.group(1)!);
    }
    return null;
  }

  /// Comparable `YYYY-MM-DD` string for chronological earliest-release sorting
  /// (missing month/day sort after exact dates within the same year).
  String? get sortableDate {
    for (final raw in <String?>[releaseDate, firstReleaseDate, year]) {
      final trimmed = raw?.trim();
      if (trimmed == null || trimmed.isEmpty) continue;
      final match = _fullDatePattern.firstMatch(trimmed);
      if (match != null) {
        final y = match.group(1)!;
        final m = (match.group(2) ?? '99').padLeft(2, '0');
        final d = (match.group(3) ?? '99').padLeft(2, '0');
        return '$y-$m-$d';
      }
      final fallbackYear = _fourDigitYear.firstMatch(trimmed)?.group(1);
      if (fallbackYear != null) return '$fallbackYear-99-99';
    }
    return null;
  }

  /// Concise release-type label when MusicBrainz `release-group` metadata is
  /// available (e.g. `Album`, `Compilation`, `Live`, `Single`, `EP`).
  String? get releaseTypeLabel {
    final normalizedSecondary = secondaryTypes
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    if (normalizedSecondary.isNotEmpty) {
      return normalizedSecondary.join(' / ');
    }
    final primary = primaryType?.trim();
    if (primary != null && primary.isNotEmpty) return primary;
    return null;
  }

  String get displayLabel {
    final typeLabel = releaseTypeLabel;
    final details = <String>[
      if (year != null && year!.isNotEmpty) year!,
      ?typeLabel,
      if (country != null && country!.isNotEmpty) country!,
      if (status != null && status!.isNotEmpty) status!,
    ];
    if (details.isEmpty) return title;
    return '$title (${details.join(' · ')})';
  }

  /// Ranks release options so official original studio albums by the artist
  /// appear first (earliest edition before later remasters/reissues), ahead of
  /// live albums, soundtracks, singles/EPs, compilations, Various Artists, and
  /// bootlegs.
  static int compareOriginalAlbumPreference(
    MetadataReleaseOption a,
    MetadataReleaseOption b,
  ) {
    final tierDiff = _originalAlbumTier(a).compareTo(_originalAlbumTier(b));
    if (tierDiff != 0) return tierDiff;

    final aDate = a.sortableDate;
    final bDate = b.sortableDate;
    if (aDate != null && bDate != null && aDate != bDate) {
      return aDate.compareTo(bDate);
    }
    if (aDate != null && bDate == null) return -1;
    if (aDate == null && bDate != null) return 1;

    if (a.isOfficial != b.isOfficial) {
      return a.isOfficial ? -1 : 1;
    }
    return 0;
  }

  static int _originalAlbumTier(MetadataReleaseOption release) {
    final statusLower = release.status?.trim().toLowerCase();
    final isBootleg =
        statusLower == 'bootleg' || statusLower == 'pseudo-release';
    final primaryLower = release.primaryType?.trim().toLowerCase();
    final isAlbum = primaryLower == 'album';
    final isSingleOrEp = primaryLower == 'single' || primaryLower == 'ep';
    final secondaryLower = release.secondaryTypes
        .map((t) => t.trim().toLowerCase())
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    final hasSecondary = secondaryLower.isNotEmpty;
    final isCompilationOrRemix =
        release.isVariousArtists ||
        secondaryLower.any(
          (t) =>
              t == 'compilation' ||
              t == 'remix' ||
              t == 'dj-mix' ||
              t == 'mixtape/street',
        );
    final looksNonOriginal = release.looksLikeNonOriginalAlbumTitle;

    if (isBootleg) return 7;
    if (release.isOfficial &&
        isAlbum &&
        !hasSecondary &&
        !isCompilationOrRemix &&
        !looksNonOriginal) {
      return 0;
    }
    if (isAlbum && !hasSecondary && !isCompilationOrRemix && !looksNonOriginal) {
      return 1;
    }
    if (release.isOfficial &&
        !release.hasReleaseGroupInfo &&
        !isCompilationOrRemix &&
        !looksNonOriginal) {
      return 2;
    }
    if (release.isOfficial &&
        isAlbum &&
        !isCompilationOrRemix &&
        (hasSecondary || looksNonOriginal)) {
      return 3;
    }
    if (release.isOfficial &&
        isSingleOrEp &&
        !hasSecondary &&
        !isCompilationOrRemix) {
      return 4;
    }
    if (isCompilationOrRemix || looksNonOriginal) return 5;
    if (!release.hasReleaseGroupInfo) return 6;
    return 6;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'year': year,
    if (releaseDate != null) 'releaseDate': releaseDate,
    'country': country,
    'status': status,
    if (primaryType != null) 'primaryType': primaryType,
    if (secondaryTypes.isNotEmpty) 'secondaryTypes': secondaryTypes,
    if (firstReleaseDate != null) 'firstReleaseDate': firstReleaseDate,
    if (artistCredit != null) 'artistCredit': artistCredit,
  };

  factory MetadataReleaseOption.fromJson(Map<String, Object?> json) {
    final rawSecondary =
        json['secondaryTypes'] as List<Object?>? ?? const <Object?>[];
    return MetadataReleaseOption(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      year: json['year'] as String?,
      releaseDate: json['releaseDate'] as String?,
      country: json['country'] as String?,
      status: json['status'] as String?,
      primaryType: json['primaryType'] as String?,
      secondaryTypes: rawSecondary
          .whereType<String>()
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList(growable: false),
      firstReleaseDate: json['firstReleaseDate'] as String?,
      artistCredit: json['artistCredit'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is MetadataReleaseOption &&
            id == other.id &&
            title == other.title &&
            year == other.year &&
            releaseDate == other.releaseDate &&
            country == other.country &&
            status == other.status &&
            primaryType == other.primaryType &&
            listEquals(secondaryTypes, other.secondaryTypes) &&
            firstReleaseDate == other.firstReleaseDate &&
            artistCredit == other.artistCredit;
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    year,
    releaseDate,
    country,
    status,
    primaryType,
    Object.hashAll(secondaryTypes),
    firstReleaseDate,
    artistCredit,
  );
}

@immutable
class MetadataCandidate {
  const MetadataCandidate({
    required this.recordingId,
    required this.score,
    required this.metadata,
    this.releases = const <MetadataReleaseOption>[],
    this.selectedReleaseId,
    this.disambiguation,
  });

  static const int confidentScoreThreshold = 60;
  static final RegExp _nonStudioDisambiguationPattern = RegExp(
    r'\b(live|karaoke|tribute|demo|remix|acoustic|instrumental|radio edit|'
    r'cover|alternate|rehearsal)\b',
    caseSensitive: false,
  );

  final String recordingId;
  final int score;
  final SongMetadata metadata;
  final List<MetadataReleaseOption> releases;
  final String? selectedReleaseId;
  final String? disambiguation;

  bool get isConfident => score >= confidentScoreThreshold;

  bool get looksLikeNonStudioRecording {
    final note = disambiguation?.trim() ?? '';
    return note.isNotEmpty && _nonStudioDisambiguationPattern.hasMatch(note);
  }

  /// Deterministic score band providing strict weak ordering across candidates
  /// (top exact matches 95–100 share band 0 so earliest original studio albums
  /// beat live/compilation recordings without creating intransitive cycles).
  int get _originalPreferenceScoreBand =>
      score >= 95 ? 0 : ((100 - score.clamp(0, 100)) ~/ 5) + 1;

  /// Ranks recording candidates using a total-order key: score band first
  /// (grouping 95–100 exact matches together), then studio vs non-studio
  /// recording, then best release by original-album preference, then raw score.
  static int compareOriginalPreference(
    MetadataCandidate a,
    MetadataCandidate b,
  ) {
    final bandDiff = a._originalPreferenceScoreBand.compareTo(
      b._originalPreferenceScoreBand,
    );
    if (bandDiff != 0) return bandDiff;

    if (a.looksLikeNonStudioRecording != b.looksLikeNonStudioRecording) {
      return a.looksLikeNonStudioRecording ? 1 : -1;
    }

    final aBest = a.releases.isNotEmpty ? a.releases.first : null;
    final bBest = b.releases.isNotEmpty ? b.releases.first : null;
    if (aBest != null && bBest != null) {
      final relDiff = MetadataReleaseOption.compareOriginalAlbumPreference(
        aBest,
        bBest,
      );
      if (relDiff != 0) return relDiff;
    } else if (aBest != null) {
      return -1;
    } else if (bBest != null) {
      return 1;
    }

    return b.score.compareTo(a.score);
  }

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
    String? disambiguation,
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
      disambiguation: disambiguation ?? this.disambiguation,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'recordingId': recordingId,
    'score': score,
    'metadata': metadata.toJson(),
    'releases': releases.map((release) => release.toJson()).toList(),
    'selectedReleaseId': selectedReleaseId,
    if (disambiguation != null) 'disambiguation': disambiguation,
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
      disambiguation: json['disambiguation'] as String?,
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
            selectedReleaseId == other.selectedReleaseId &&
            disambiguation == other.disambiguation;
  }

  @override
  int get hashCode => Object.hash(
    recordingId,
    score,
    metadata,
    Object.hashAll(releases),
    selectedReleaseId,
    disambiguation,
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
