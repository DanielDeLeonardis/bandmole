import 'package:bandmole/src/core/app_version.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:flutter/foundation.dart';

enum DataTransferCategory {
  gigs('gigs'),
  favorites('favorites'),
  customTunings('customTunings'),
  customLicks('customLicks'),
  customDirectives('customDirectives'),
  customDiscoverySources('customDiscoverySources'),
  settings('settings'),
  songs('songs');

  const DataTransferCategory(this.id);

  final String id;

  static DataTransferCategory? tryFromId(String id) {
    for (final category in values) {
      if (category.id == id) return category;
    }
    return null;
  }
}

enum ArchiveValidationErrorCode {
  corruptedZip,
  missingManifest,
  unsupportedSchemaVersion,
  invalidJsonSchema,
  unsafePath,
}

class ArchiveValidationException implements Exception {
  const ArchiveValidationException(this.code, this.message);

  final ArchiveValidationErrorCode code;
  final String message;

  @override
  String toString() => 'ArchiveValidationException(${code.name}): $message';
}

@immutable
class DataTransferManifest {
  static const String expectedFormat = 'bandmole-backup';
  static const int currentSchemaVersion = 5;

  const DataTransferManifest({
    this.format = expectedFormat,
    this.schemaVersion = currentSchemaVersion,
    required this.createdAt,
    this.appVersion = kBandMoleAppVersion,
    required this.entityTypes,
  });

  final String format;
  final int schemaVersion;
  final DateTime createdAt;
  final String appVersion;
  final List<DataTransferCategory> entityTypes;

  Map<String, Object?> toJson() => <String, Object?>{
    'format': format,
    'schemaVersion': schemaVersion,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'appVersion': appVersion,
    'entityTypes': entityTypes.map((e) => e.id).toList(growable: false),
  };

  factory DataTransferManifest.fromJson(Map<String, Object?> json) {
    final format = json['format'];
    if (format != expectedFormat) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'Archive manifest format is not a BandMole backup.',
      );
    }
    final rawVersion = json['schemaVersion'];
    if (rawVersion is! int) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.unsupportedSchemaVersion,
        'Archive manifest is missing a valid integer schemaVersion.',
      );
    }
    final rawCreatedAt = json['createdAt'];
    final createdAt = rawCreatedAt is String
        ? DateTime.tryParse(rawCreatedAt)
        : null;
    if (createdAt == null) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'Archive manifest has an invalid createdAt timestamp.',
      );
    }
    final rawEntities = json['entityTypes'];
    if (rawEntities is! List<Object?>) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'Archive manifest entityTypes must be a list.',
      );
    }
    final entities = <DataTransferCategory>[];
    for (final raw in rawEntities) {
      if (raw is! String) {
        throw const ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Archive manifest entityTypes entries must be strings.',
        );
      }
      final parsed = DataTransferCategory.tryFromId(raw);
      if (parsed == null) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Unknown archive entity type "$raw".',
        );
      }
      if (!entities.contains(parsed)) {
        entities.add(parsed);
      }
    }
    return DataTransferManifest(
      format: expectedFormat,
      schemaVersion: rawVersion,
      createdAt: createdAt.toUtc(),
      appVersion: (json['appVersion'] as String?) ?? kBandMoleAppVersion,
      entityTypes: List<DataTransferCategory>.unmodifiable(entities),
    );
  }
}

@immutable
class ExportableSongEntry {
  const ExportableSongEntry({required this.relativePath, required this.bytes});

  final String relativePath;
  final Uint8List bytes;

  String get displayName => relativePath.split('/').last;
}

@immutable
class DataTransferBundle {
  static const String customEditorChordsSettingKey =
      'chordpro_editor_chord_palette';

  const DataTransferBundle({
    required this.manifest,
    this.gigs = const <Gig>[],
    this.favorites = const <ChordChart>[],
    this.customTunings = const <InstrumentTuning>[],
    this.customLicks = const <GuitarLick>[],
    this.customDirectives = const <String>[],
    this.customDiscoverySources = const <CustomDiscoverySourceConfig>[],
    this.customEditorChords = const <String>[],
    this.settings = const <String, String>{},
    this.songs = const <ExportableSongEntry>[],
    this.warnings = const <String>[],
  });

  final DataTransferManifest manifest;
  final List<Gig> gigs;
  final List<ChordChart> favorites;
  final List<InstrumentTuning> customTunings;
  final List<GuitarLick> customLicks;
  final List<String> customDirectives;
  final List<CustomDiscoverySourceConfig> customDiscoverySources;
  final List<String> customEditorChords;
  final Map<String, String> settings;
  final List<ExportableSongEntry> songs;
  final List<String> warnings;

  static String favoriteKey(ChordChart chart) =>
      '${chart.instrument.id}::${chart.normalizedChordName}::${chart.id}';

  Set<String> get allSettingSelectionKeys => <String>{
    ...settings.keys,
    if (customEditorChords.isNotEmpty) customEditorChordsSettingKey,
  };

  DataTransferSelection selectAll() {
    return DataTransferSelection(
      gigIds: gigs.map((gig) => gig.id).toSet(),
      favoriteKeys: favorites.map(favoriteKey).toSet(),
      customTuningIds: customTunings.map((tuning) => tuning.id).toSet(),
      customLickIds: customLicks.map((lick) => lick.id).toSet(),
      customDirectives: customDirectives.toSet(),
      customDiscoverySourceIds: customDiscoverySources.map((s) => s.id).toSet(),
      settingKeys: allSettingSelectionKeys,
      songRelativePaths: songs.map((song) => song.relativePath).toSet(),
    );
  }

  int countForCategory(DataTransferCategory category) {
    switch (category) {
      case DataTransferCategory.gigs:
        return gigs.length;
      case DataTransferCategory.favorites:
        return favorites.length;
      case DataTransferCategory.customTunings:
        return customTunings.length;
      case DataTransferCategory.customLicks:
        return customLicks.length;
      case DataTransferCategory.customDirectives:
        return customDirectives.length;
      case DataTransferCategory.customDiscoverySources:
        return customDiscoverySources.length;
      case DataTransferCategory.settings:
        return allSettingSelectionKeys.length;
      case DataTransferCategory.songs:
        return songs.length;
    }
  }

  DataTransferBundle copyWith({List<String>? warnings}) {
    return DataTransferBundle(
      manifest: manifest,
      gigs: gigs,
      favorites: favorites,
      customTunings: customTunings,
      customLicks: customLicks,
      customDirectives: customDirectives,
      customDiscoverySources: customDiscoverySources,
      customEditorChords: customEditorChords,
      settings: settings,
      songs: songs,
      warnings: warnings ?? this.warnings,
    );
  }
}

@immutable
class DataTransferSelection {
  const DataTransferSelection({
    this.gigIds = const <String>{},
    this.favoriteKeys = const <String>{},
    this.customTuningIds = const <String>{},
    this.customLickIds = const <String>{},
    this.customDirectives = const <String>{},
    this.customDiscoverySourceIds = const <String>{},
    this.settingKeys = const <String>{},
    this.songRelativePaths = const <String>{},
  });

  final Set<String> gigIds;
  final Set<String> favoriteKeys;
  final Set<String> customTuningIds;
  final Set<String> customLickIds;
  final Set<String> customDirectives;
  final Set<String> customDiscoverySourceIds;
  final Set<String> settingKeys;
  final Set<String> songRelativePaths;

  bool get isEmpty => totalSelectedCount == 0;

  int get totalSelectedCount =>
      gigIds.length +
      favoriteKeys.length +
      customTuningIds.length +
      customLickIds.length +
      customDirectives.length +
      customDiscoverySourceIds.length +
      settingKeys.length +
      songRelativePaths.length;

  int selectedCountForCategory(DataTransferCategory category) {
    switch (category) {
      case DataTransferCategory.gigs:
        return gigIds.length;
      case DataTransferCategory.favorites:
        return favoriteKeys.length;
      case DataTransferCategory.customTunings:
        return customTuningIds.length;
      case DataTransferCategory.customLicks:
        return customLickIds.length;
      case DataTransferCategory.customDirectives:
        return customDirectives.length;
      case DataTransferCategory.customDiscoverySources:
        return customDiscoverySourceIds.length;
      case DataTransferCategory.settings:
        return settingKeys.length;
      case DataTransferCategory.songs:
        return songRelativePaths.length;
    }
  }

  /// Returns `true` if all items in [category] are selected, `false` if none,
  /// or `null` if partially selected (for tri-state checkboxes).
  bool? triStateForCategory(
    DataTransferCategory category,
    DataTransferBundle bundle,
  ) {
    final total = bundle.countForCategory(category);
    if (total == 0) return false;
    final selected = selectedCountForCategory(category);
    if (selected == 0) return false;
    if (selected >= total) return true;
    return null;
  }

  DataTransferSelection toggleCategory(
    DataTransferCategory category,
    DataTransferBundle bundle,
    bool selected,
  ) {
    switch (category) {
      case DataTransferCategory.gigs:
        return copyWith(
          gigIds: selected ? bundle.gigs.map((g) => g.id).toSet() : <String>{},
        );
      case DataTransferCategory.favorites:
        return copyWith(
          favoriteKeys: selected
              ? bundle.favorites.map(DataTransferBundle.favoriteKey).toSet()
              : <String>{},
        );
      case DataTransferCategory.customTunings:
        return copyWith(
          customTuningIds: selected
              ? bundle.customTunings.map((t) => t.id).toSet()
              : <String>{},
        );
      case DataTransferCategory.customLicks:
        return copyWith(
          customLickIds: selected
              ? bundle.customLicks.map((l) => l.id).toSet()
              : <String>{},
        );
      case DataTransferCategory.customDirectives:
        return copyWith(
          customDirectives: selected
              ? bundle.customDirectives.toSet()
              : <String>{},
        );
      case DataTransferCategory.customDiscoverySources:
        return copyWith(
          customDiscoverySourceIds: selected
              ? bundle.customDiscoverySources.map((s) => s.id).toSet()
              : <String>{},
        );
      case DataTransferCategory.settings:
        return copyWith(
          settingKeys: selected ? bundle.allSettingSelectionKeys : <String>{},
        );
      case DataTransferCategory.songs:
        return copyWith(
          songRelativePaths: selected
              ? bundle.songs.map((s) => s.relativePath).toSet()
              : <String>{},
        );
    }
  }

  DataTransferSelection toggleItem(
    DataTransferCategory category,
    String itemKey,
    bool selected,
  ) {
    Set<String> update(Set<String> current) {
      final next = Set<String>.from(current);
      if (selected) {
        next.add(itemKey);
      } else {
        next.remove(itemKey);
      }
      return Set<String>.unmodifiable(next);
    }

    switch (category) {
      case DataTransferCategory.gigs:
        return copyWith(gigIds: update(gigIds));
      case DataTransferCategory.favorites:
        return copyWith(favoriteKeys: update(favoriteKeys));
      case DataTransferCategory.customTunings:
        return copyWith(customTuningIds: update(customTuningIds));
      case DataTransferCategory.customLicks:
        return copyWith(customLickIds: update(customLickIds));
      case DataTransferCategory.customDirectives:
        return copyWith(customDirectives: update(customDirectives));
      case DataTransferCategory.customDiscoverySources:
        return copyWith(
          customDiscoverySourceIds: update(customDiscoverySourceIds),
        );
      case DataTransferCategory.settings:
        return copyWith(settingKeys: update(settingKeys));
      case DataTransferCategory.songs:
        return copyWith(songRelativePaths: update(songRelativePaths));
    }
  }

  DataTransferSelection copyWith({
    Set<String>? gigIds,
    Set<String>? favoriteKeys,
    Set<String>? customTuningIds,
    Set<String>? customLickIds,
    Set<String>? customDirectives,
    Set<String>? customDiscoverySourceIds,
    Set<String>? settingKeys,
    Set<String>? songRelativePaths,
  }) {
    return DataTransferSelection(
      gigIds: gigIds ?? this.gigIds,
      favoriteKeys: favoriteKeys ?? this.favoriteKeys,
      customTuningIds: customTuningIds ?? this.customTuningIds,
      customLickIds: customLickIds ?? this.customLickIds,
      customDirectives: customDirectives ?? this.customDirectives,
      customDiscoverySourceIds:
          customDiscoverySourceIds ?? this.customDiscoverySourceIds,
      settingKeys: settingKeys ?? this.settingKeys,
      songRelativePaths: songRelativePaths ?? this.songRelativePaths,
    );
  }
}

enum ConflictDecision { overwrite, skip, overwriteAll, skipAll, cancel }

@immutable
class ImportConflict {
  const ImportConflict({
    required this.category,
    required this.conflictKey,
    required this.displayLabel,
    required this.existingSummary,
    required this.incomingSummary,
    this.existingCount,
    this.incomingCount,
    this.existingBytes,
    this.incomingBytes,
  });

  final DataTransferCategory category;
  final String conflictKey;
  final String displayLabel;
  final String existingSummary;
  final String incomingSummary;
  final int? existingCount;
  final int? incomingCount;
  final int? existingBytes;
  final int? incomingBytes;
}

@immutable
class ImportSummary {
  const ImportSummary({
    this.importedCount = 0,
    this.overwrittenCount = 0,
    this.skippedCount = 0,
    this.identicalSongsSkipped = 0,
    this.warnings = const <String>[],
    this.cancelled = false,
  });

  final int importedCount;
  final int overwrittenCount;
  final int skippedCount;
  final int identicalSongsSkipped;
  final List<String> warnings;
  final bool cancelled;
}
