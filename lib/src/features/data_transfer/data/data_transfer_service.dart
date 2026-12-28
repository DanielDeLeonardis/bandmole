import 'dart:convert';

import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/domain/app_settings_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/data_transfer/domain/archive_path_validator.dart';
import 'package:bandmole/src/features/data_transfer/domain/bandmole_archive_codec.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/metadata/data/shared_preferences_metadata_preferences_repository.dart';
import 'package:bandmole/src/features/preferences/data/preference_service.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/pedal_bindings_provider.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_guitar_lick_repository.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_instrument_tuning_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning_repository.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_discovery/data/sqlite_discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_group_utils.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqlite_api.dart';

typedef ConflictResolver = Future<ConflictDecision> Function(
  ImportConflict conflict,
);

class DataTransferService {
  /// Portable settings keys safe to transfer across devices (excludes local
  /// filesystem paths such as `song_root_directory` and `selected_song_path`).
  static const List<String> portableSettingKeys = <String>[
    themePreferenceKey,
    SongChartsController.instrumentPrefKey,
    SongChartsController.selectedTuningsPrefKey,
    SongChartsController.leftHandedPrefKey,
    AutoScrollableTextNotifier.defaultFontSizeSettingKey,
    SqliteChordProPreferencesRepository.hintDismissedKey,
    SqliteChordProPreferencesRepository.recentDirectivesPrefsKey,
    SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey,
    SharedPreferencesMetadataPreferencesRepository.storageKey,
    PedalBindingsController.storageKey,
  ];

  DataTransferService({
    required GigRepository gigRepository,
    required ChordChartFavoritesRepository favoritesRepository,
    InstrumentTuningRepository? tuningRepository,
    GuitarLickRepository? lickRepository,
    DiscoveryCacheRepository? discoveryCacheRepository,
    required ChordProPreferencesRepository chordProPreferencesRepository,
    required AppSettingsRepository appSettingsRepository,
    required DataTransferFileGateway fileGateway,
    BandMoleArchiveCodec? codec,
    BandMoleDatabase? unifiedDatabase,
    DateTime Function()? now,
  }) : this._(
         gigRepository,
         favoritesRepository,
         tuningRepository ??
             (unifiedDatabase != null
                 ? SqliteInstrumentTuningRepository.shared(
                     openDatabase: () => unifiedDatabase.database,
                   )
                 : SharedPreferencesInstrumentTuningRepository()),
         lickRepository ??
             (unifiedDatabase != null
                 ? SqliteGuitarLickRepository.shared(
                     openDatabase: () => unifiedDatabase.database,
                   )
                 : SharedPreferencesGuitarLickRepository()),
         discoveryCacheRepository ??
             (unifiedDatabase != null
                 ? SqliteDiscoveryCacheRepository.shared(
                     openDatabase: () => unifiedDatabase.database,
                   )
                 : SharedPreferencesDiscoveryCacheRepository()),
         chordProPreferencesRepository,
         appSettingsRepository,
         fileGateway,
         codec ?? BandMoleArchiveCodec(),
         unifiedDatabase,
         now ?? DateTime.now,
       );

  DataTransferService._(
    this._gigRepository,
    this._favoritesRepository,
    this._tuningRepository,
    this._lickRepository,
    this._discoveryCacheRepository,
    this._chordProPreferencesRepository,
    this._appSettingsRepository,
    this._fileGateway,
    this._codec,
    this._unifiedDatabase,
    this._now,
  );

  final GigRepository _gigRepository;
  final ChordChartFavoritesRepository _favoritesRepository;
  final InstrumentTuningRepository _tuningRepository;
  final GuitarLickRepository _lickRepository;
  final DiscoveryCacheRepository _discoveryCacheRepository;
  final ChordProPreferencesRepository _chordProPreferencesRepository;
  final AppSettingsRepository _appSettingsRepository;
  final DataTransferFileGateway _fileGateway;
  final BandMoleArchiveCodec _codec;
  final BandMoleDatabase? _unifiedDatabase;
  final DateTime Function() _now;

  Future<DataTransferBundle> loadExportSnapshot({
    String? rootDirectory,
  }) async {
    final gigs = await _gigRepository.loadGigs();
    final favorites = await _favoritesRepository.loadFavorites();
    final customTunings = await _tuningRepository.loadCustomTunings();
    final customLicks = await _lickRepository.loadLicks(customOnly: true);
    final customDirectives =
        await _chordProPreferencesRepository.loadGlobalCustomDirectives();
    final customDiscoverySources =
        await _discoveryCacheRepository.loadCustomSources();
    final customEditorChords = await _loadCustomEditorChords();
    final settings = await _loadPortableSettings();
    final songs = rootDirectory != null && rootDirectory.trim().isNotEmpty
        ? await _fileGateway.readLibrarySongs(rootDirectory)
        : const <ExportableSongEntry>[];

    final entityTypes = <DataTransferCategory>[
      if (gigs.isNotEmpty) DataTransferCategory.gigs,
      if (favorites.isNotEmpty) DataTransferCategory.favorites,
      if (customTunings.isNotEmpty) DataTransferCategory.customTunings,
      if (customLicks.isNotEmpty) DataTransferCategory.customLicks,
      if (customDirectives.isNotEmpty) DataTransferCategory.customDirectives,
      if (customDiscoverySources.isNotEmpty)
        DataTransferCategory.customDiscoverySources,
      if (settings.isNotEmpty || customEditorChords.isNotEmpty)
        DataTransferCategory.settings,
      if (songs.isNotEmpty) DataTransferCategory.songs,
    ];

    return DataTransferBundle(
      manifest: DataTransferManifest(
        createdAt: _now().toUtc(),
        entityTypes: entityTypes,
      ),
      gigs: List<Gig>.unmodifiable(gigs),
      favorites: List<ChordChart>.unmodifiable(favorites),
      customTunings: List<InstrumentTuning>.unmodifiable(customTunings),
      customLicks: List<GuitarLick>.unmodifiable(customLicks),
      customDirectives: List<String>.unmodifiable(customDirectives),
      customDiscoverySources: List<CustomDiscoverySourceConfig>.unmodifiable(
        customDiscoverySources,
      ),
      customEditorChords: List<String>.unmodifiable(customEditorChords),
      settings: Map<String, String>.unmodifiable(settings),
      songs: List<ExportableSongEntry>.unmodifiable(songs),
    );
  }

  String defaultBackupFileName() {
    final utc = _now().toUtc();
    final year = utc.year.toString().padLeft(4, '0');
    final month = utc.month.toString().padLeft(2, '0');
    final day = utc.day.toString().padLeft(2, '0');
    return 'bandmole_backup_$year-$month-$day.zip';
  }

  Uint8List encodeSelectedBundle(
    DataTransferBundle snapshot,
    DataTransferSelection selection,
  ) {
    final filteredGigs = snapshot.gigs
        .where((gig) => selection.gigIds.contains(gig.id))
        .toList(growable: false);
    final filteredFavorites = snapshot.favorites
        .where(
          (chart) => selection.favoriteKeys.contains(
            DataTransferBundle.favoriteKey(chart),
          ),
        )
        .toList(growable: false);
    final filteredTunings = snapshot.customTunings
        .where((tuning) => selection.customTuningIds.contains(tuning.id))
        .toList(growable: false);
    final filteredLicks = snapshot.customLicks
        .where((lick) => selection.customLickIds.contains(lick.id))
        .toList(growable: false);
    final filteredDirectives = snapshot.customDirectives
        .where((name) => selection.customDirectives.contains(name))
        .toList(growable: false);
    final filteredDiscoverySources = snapshot.customDiscoverySources
        .where((src) => selection.customDiscoverySourceIds.contains(src.id))
        .toList(growable: false);
    final filteredEditorChords =
        selection.settingKeys.contains(
          DataTransferBundle.customEditorChordsSettingKey,
        )
        ? snapshot.customEditorChords
        : const <String>[];
    final filteredSettings = <String, String>{
      for (final entry in snapshot.settings.entries)
        if (selection.settingKeys.contains(entry.key)) entry.key: entry.value,
    };
    final filteredSongs = snapshot.songs
        .where((song) => selection.songRelativePaths.contains(song.relativePath))
        .toList(growable: false);

    final entityTypes = <DataTransferCategory>[
      if (filteredGigs.isNotEmpty) DataTransferCategory.gigs,
      if (filteredFavorites.isNotEmpty) DataTransferCategory.favorites,
      if (filteredTunings.isNotEmpty) DataTransferCategory.customTunings,
      if (filteredLicks.isNotEmpty) DataTransferCategory.customLicks,
      if (filteredDirectives.isNotEmpty) DataTransferCategory.customDirectives,
      if (filteredDiscoverySources.isNotEmpty)
        DataTransferCategory.customDiscoverySources,
      if (filteredSettings.isNotEmpty || filteredEditorChords.isNotEmpty)
        DataTransferCategory.settings,
      if (filteredSongs.isNotEmpty) DataTransferCategory.songs,
    ];

    final bundle = DataTransferBundle(
      manifest: DataTransferManifest(
        createdAt: _now().toUtc(),
        entityTypes: entityTypes,
      ),
      gigs: filteredGigs,
      favorites: filteredFavorites,
      customTunings: filteredTunings,
      customLicks: filteredLicks,
      customDirectives: filteredDirectives,
      customDiscoverySources: filteredDiscoverySources,
      customEditorChords: filteredEditorChords,
      settings: filteredSettings,
      songs: filteredSongs,
    );
    return _codec.encode(bundle);
  }

  Future<String?> exportSelectionToFile({
    required DataTransferBundle snapshot,
    required DataTransferSelection selection,
    String? suggestedFileName,
    String? dialogTitle,
  }) async {
    final bytes = encodeSelectedBundle(snapshot, selection);
    return _fileGateway.saveArchiveBytes(
      suggestedFileName: suggestedFileName ?? defaultBackupFileName(),
      bytes: bytes,
      dialogTitle: dialogTitle,
    );
  }

  Future<({String fileName, DataTransferBundle bundle})?>
  pickAndInspectArchive({String? rootDirectory}) async {
    final picked = await _fileGateway.pickArchiveBytes();
    if (picked == null) return null;
    var bundle = _codec.decode(picked.bytes);
    if (bundle.gigs.isNotEmpty &&
        bundle.songs.isEmpty &&
        rootDirectory != null &&
        rootDirectory.trim().isNotEmpty) {
      bundle = await _appendMissingLocalSongWarnings(bundle, rootDirectory);
    }
    return (fileName: picked.fileName, bundle: bundle);
  }

  Future<DataTransferBundle> _appendMissingLocalSongWarnings(
    DataTransferBundle bundle,
    String rootDirectory,
  ) async {
    final localSongs = await _fileGateway.readLibrarySongs(rootDirectory);
    final localPaths = localSongs
        .map((song) => song.relativePath.toLowerCase())
        .toSet();
    final warnings = List<String>.from(bundle.warnings);
    for (final gig in bundle.gigs) {
      for (final songSet in gig.sets) {
        for (final gigSong in songSet.songs) {
          final raw = gigSong.relativePath.trim();
          if (raw.isEmpty || gigSong.isBroken) continue;
          try {
            final safe = ArchivePathValidator.validateSongRelativePath(raw);
            if (!localPaths.contains(safe.toLowerCase())) {
              warnings.add(
                'Gig "${gig.title}" references "$safe", which is not found in the local song library.',
              );
            }
          } on ArchiveValidationException {
            // Invalid-path warning already recorded by BandMoleArchiveCodec.
          }
        }
      }
    }
    return bundle.copyWith(warnings: List<String>.unmodifiable(warnings));
  }

  DataTransferBundle inspectArchiveBytes(Uint8List bytes) {
    return _codec.decode(bytes);
  }

  Future<ImportSummary> executeImport({
    required DataTransferBundle bundle,
    required DataTransferSelection selection,
    required ConflictResolver resolveConflict,
    String? rootDirectory,
    Future<void> Function()? onBeforeCommit,
  }) async {
    if (selection.isEmpty) {
      return ImportSummary(warnings: bundle.warnings);
    }

    final existingGigs = await _gigRepository.loadGigs();
    final existingGigsByNormalizedTitle = <String, Gig>{
      for (final gig in existingGigs) SongGroupUtils.canonicalKey(gig.title): gig,
    };

    final existingFavorites = await _favoritesRepository.loadFavorites();
    final existingFavoritesByKey = <String, ChordChart>{
      for (final chart in existingFavorites)
        DataTransferBundle.favoriteKey(chart): chart,
    };

    final existingTunings = await _tuningRepository.loadCustomTunings();
    final existingTuningsById = <String, InstrumentTuning>{
      for (final tuning in existingTunings) tuning.id: tuning,
    };

    final existingLicks = await _lickRepository.loadLicks(customOnly: true);
    final existingLicksById = <String, GuitarLick>{
      for (final lick in existingLicks) lick.id: lick,
    };

    final existingDirectives =
        await _chordProPreferencesRepository.loadGlobalCustomDirectives();
    final existingDirectiveSet = existingDirectives
        .map(ChordProDocument.normalizeDirectiveName)
        .toSet();

    final existingDiscoverySources =
        await _discoveryCacheRepository.loadCustomSources();
    final existingDiscoverySourcesById = <String, CustomDiscoverySourceConfig>{
      for (final source in existingDiscoverySources) source.id: source,
    };

    final existingEditorPalette =
        await _chordProPreferencesRepository.loadChordPalette();
    final existingEditorPaletteSet = existingEditorPalette.toSet();

    final existingSettings = await _loadPortableSettings();

    ConflictDecision? bulkDecision;

    Future<ConflictDecision> askConflict(ImportConflict conflict) async {
      if (bulkDecision == ConflictDecision.overwriteAll) {
        return ConflictDecision.overwrite;
      }
      if (bulkDecision == ConflictDecision.skipAll) {
        return ConflictDecision.skip;
      }
      final decision = await resolveConflict(conflict);
      if (decision == ConflictDecision.overwriteAll) {
        bulkDecision = ConflictDecision.overwriteAll;
        return ConflictDecision.overwrite;
      }
      if (decision == ConflictDecision.skipAll) {
        bulkDecision = ConflictDecision.skipAll;
        return ConflictDecision.skip;
      }
      return decision;
    }

    final gigsToWrite = <({Gig gig, String? replaceGigId})>[];
    final favoritesToWrite = <ChordChart>[];
    final tuningsToWrite = <InstrumentTuning>[];
    final licksToWrite = <GuitarLick>[];
    final directivesToWrite = <String>[];
    final discoverySourcesToWrite = <CustomDiscoverySourceConfig>[];
    final editorChordsToWrite = <String>[];
    final settingsToWrite = <String, String>{};
    final songsToWrite = <ExportableSongEntry>[];
    final warnings = List<String>.from(bundle.warnings);

    var importedCount = 0;
    var overwrittenCount = 0;
    var skippedCount = 0;
    var identicalSongsSkipped = 0;

    // 1. Resolve gig conflicts (key: normalized gig title).
    for (final gig in bundle.gigs) {
      if (!selection.gigIds.contains(gig.id)) continue;
      final normalizedTitle = SongGroupUtils.canonicalKey(gig.title);
      final existing = existingGigsByNormalizedTitle[normalizedTitle];
      if (existing != null) {
        final decision = await askConflict(
          ImportConflict(
            category: DataTransferCategory.gigs,
            conflictKey: normalizedTitle,
            displayLabel: gig.title,
            existingSummary: '${existing.sets.length} set(s)',
            incomingSummary: '${gig.sets.length} set(s)',
            existingCount: existing.sets.length,
            incomingCount: gig.sets.length,
          ),
        );
        if (decision == ConflictDecision.cancel) {
          return ImportSummary(cancelled: true, warnings: warnings);
        }
        if (decision == ConflictDecision.skip) {
          skippedCount++;
          continue;
        }
        gigsToWrite.add((gig: gig, replaceGigId: existing.id));
        overwrittenCount++;
      } else {
        gigsToWrite.add((gig: gig, replaceGigId: null));
        importedCount++;
      }
    }

    // 2. Resolve favorite chord chart conflicts (identical charts skipped silently).
    for (final chart in bundle.favorites) {
      final key = DataTransferBundle.favoriteKey(chart);
      if (!selection.favoriteKeys.contains(key)) continue;
      final existing = existingFavoritesByKey[key];
      if (existing != null) {
        if (jsonEncode(existing.toJson()) == jsonEncode(chart.toJson())) {
          skippedCount++;
          continue;
        }
        final decision = await askConflict(
          ImportConflict(
            category: DataTransferCategory.favorites,
            conflictKey: key,
            displayLabel: '${chart.chordName} (${chart.instrument.id})',
            existingSummary: existing.voicingName,
            incomingSummary: chart.voicingName,
          ),
        );
        if (decision == ConflictDecision.cancel) {
          return ImportSummary(cancelled: true, warnings: warnings);
        }
        if (decision == ConflictDecision.skip) {
          skippedCount++;
          continue;
        }
        favoritesToWrite.add(chart);
        overwrittenCount++;
      } else {
        favoritesToWrite.add(chart);
        importedCount++;
      }
    }

    // 2b. Resolve custom tuning conflicts (identical tunings skipped silently).
    for (final tuning in bundle.customTunings) {
      if (!selection.customTuningIds.contains(tuning.id)) continue;
      final existing = existingTuningsById[tuning.id];
      if (existing != null) {
        if (existing == tuning) {
          skippedCount++;
          continue;
        }
        final decision = await askConflict(
          ImportConflict(
            category: DataTransferCategory.customTunings,
            conflictKey: tuning.id,
            displayLabel: '${tuning.name} (${tuning.instrumentId})',
            existingSummary: existing.displayNotesWithOctaves,
            incomingSummary: tuning.displayNotesWithOctaves,
          ),
        );
        if (decision == ConflictDecision.cancel) {
          return ImportSummary(cancelled: true, warnings: warnings);
        }
        if (decision == ConflictDecision.skip) {
          skippedCount++;
          continue;
        }
        tuningsToWrite.add(tuning);
        overwrittenCount++;
      } else {
        tuningsToWrite.add(tuning);
        importedCount++;
      }
    }

    // 2c. Resolve custom lick conflicts (identical licks skipped silently).
    for (final lick in bundle.customLicks) {
      if (!selection.customLickIds.contains(lick.id)) continue;
      final existing = existingLicksById[lick.id];
      if (existing != null) {
        if (existing == lick) {
          skippedCount++;
          continue;
        }
        final decision = await askConflict(
          ImportConflict(
            category: DataTransferCategory.customLicks,
            conflictKey: lick.id,
            displayLabel: lick.title,
            existingSummary: '${existing.defaultKey} • ${existing.tempoBpm} BPM',
            incomingSummary: '${lick.defaultKey} • ${lick.tempoBpm} BPM',
          ),
        );
        if (decision == ConflictDecision.cancel) {
          return ImportSummary(cancelled: true, warnings: warnings);
        }
        if (decision == ConflictDecision.skip) {
          skippedCount++;
          continue;
        }
        licksToWrite.add(lick);
        overwrittenCount++;
      } else {
        licksToWrite.add(lick);
        importedCount++;
      }
    }

    // 3. Resolve custom directives (identical normalized directive names skipped silently).
    for (final directive in bundle.customDirectives) {
      if (!selection.customDirectives.contains(directive)) continue;
      final normalized = ChordProDocument.normalizeDirectiveName(directive);
      if (existingDirectiveSet.contains(normalized)) {
        skippedCount++;
        continue;
      }
      directivesToWrite.add(normalized);
      importedCount++;
    }

    // 3b. Resolve custom online discovery sources (identical configs skipped silently).
    for (final source in bundle.customDiscoverySources) {
      if (!selection.customDiscoverySourceIds.contains(source.id)) continue;
      final existing = existingDiscoverySourcesById[source.id];
      if (existing != null) {
        if (existing == source) {
          skippedCount++;
          continue;
        }
        final decision = await askConflict(
          ImportConflict(
            category: DataTransferCategory.customDiscoverySources,
            conflictKey: source.id,
            displayLabel: source.name,
            existingSummary: existing.url,
            incomingSummary: source.url,
          ),
        );
        if (decision == ConflictDecision.cancel) {
          return ImportSummary(cancelled: true, warnings: warnings);
        }
        if (decision == ConflictDecision.skip) {
          skippedCount++;
          continue;
        }
        discoverySourcesToWrite.add(source);
        overwrittenCount++;
      } else {
        discoverySourcesToWrite.add(source);
        importedCount++;
      }
    }

    // 4. Resolve settings conflicts (strictly allowlisted to portable keys) & custom editor chords.
    for (final entry in bundle.settings.entries) {
      if (!selection.settingKeys.contains(entry.key)) continue;
      if (!portableSettingKeys.contains(entry.key)) {
        warnings.add(
          'Skipped non-portable setting "${entry.key}" during import.',
        );
        skippedCount++;
        continue;
      }
      final existingValue = existingSettings[entry.key];
      if (existingValue != null) {
        if (existingValue == entry.value) {
          skippedCount++;
          continue;
        }
        final decision = await askConflict(
          ImportConflict(
            category: DataTransferCategory.settings,
            conflictKey: entry.key,
            displayLabel: entry.key,
            existingSummary: existingValue,
            incomingSummary: entry.value,
          ),
        );
        if (decision == ConflictDecision.cancel) {
          return ImportSummary(cancelled: true, warnings: warnings);
        }
        if (decision == ConflictDecision.skip) {
          skippedCount++;
          continue;
        }
        settingsToWrite[entry.key] = entry.value;
        overwrittenCount++;
      } else {
        settingsToWrite[entry.key] = entry.value;
        importedCount++;
      }
    }

    if (bundle.customEditorChords.isNotEmpty &&
        selection.settingKeys.contains(
          DataTransferBundle.customEditorChordsSettingKey,
        )) {
      final newChords = bundle.customEditorChords
          .where((chord) => !existingEditorPaletteSet.contains(chord))
          .toList(growable: false);
      if (newChords.isEmpty) {
        skippedCount++;
      } else {
        editorChordsToWrite.addAll(newChords);
        importedCount++;
      }
    }

    // 5. Resolve song file conflicts (key: relative path; identical content skipped).
    final selectedSongs = bundle.songs
        .where((song) => selection.songRelativePaths.contains(song.relativePath))
        .toList(growable: false);
    if (selectedSongs.isNotEmpty) {
      if (rootDirectory == null || rootDirectory.trim().isEmpty) {
        throw const ArchiveValidationException(
          ArchiveValidationErrorCode.unsafePath,
          'Select a song library folder before importing song files.',
        );
      }
      for (final song in selectedSongs) {
        final safePath = ArchivePathValidator.validateSongRelativePath(
          song.relativePath,
        );
        final localBytes = await _fileGateway.readLocalSongBytes(
          rootDirectory: rootDirectory,
          relativePath: safePath,
        );
        if (localBytes != null) {
          if (listEquals(localBytes, song.bytes)) {
            identicalSongsSkipped++;
            continue;
          }
          final decision = await askConflict(
            ImportConflict(
              category: DataTransferCategory.songs,
              conflictKey: safePath.toLowerCase(),
              displayLabel: safePath,
              existingSummary: '${localBytes.length} bytes',
              incomingSummary: '${song.bytes.length} bytes',
              existingBytes: localBytes.length,
              incomingBytes: song.bytes.length,
            ),
          );
          if (decision == ConflictDecision.cancel) {
            return ImportSummary(cancelled: true, warnings: warnings);
          }
          if (decision == ConflictDecision.skip) {
            skippedCount++;
            continue;
          }
          songsToWrite.add(song);
          overwrittenCount++;
        } else {
          songsToWrite.add(song);
          importedCount++;
        }
      }
    }

    // 5b. Deduplicate gig/set/song primary keys against non-replaced local gigs
    //     and re-validate gig song broken links against destination library + imports.
    final preparedGigsToWrite = await _prepareGigsForImport(
      existingGigs: existingGigs,
      gigsToWrite: gigsToWrite,
      rootDirectory: rootDirectory,
      songsBeingImported: songsToWrite,
    );

    // 6. Stage song writes and commit database + files atomically with full rollback.
    final staged = await _fileGateway.stageSongWrites(
      rootDirectory: rootDirectory ?? '',
      songsToWrite: songsToWrite,
    );

    final unifiedDb = _unifiedDatabase;
    if (unifiedDb != null) {
      final db = await unifiedDb.database;
      try {
        await db.transaction((txn) async {
          await _applyToSqliteTransaction(
            txn: txn,
            gigsToWrite: preparedGigsToWrite,
            favoritesToWrite: favoritesToWrite,
            tuningsToWrite: tuningsToWrite,
            licksToWrite: licksToWrite,
            directivesToWrite: directivesToWrite,
            discoverySourcesToWrite: discoverySourcesToWrite,
            editorChordsToWrite: editorChordsToWrite,
            settingsToWrite: settingsToWrite,
          );
          if (onBeforeCommit != null) {
            await onBeforeCommit();
          }
          await staged.commit();
        });
      } catch (_) {
        await staged.rollback();
        rethrow;
      }
    } else {
      await _applyToFallbackRepositoriesWithRollback(
        existingGigs: existingGigs,
        existingFavorites: existingFavorites,
        existingTunings: existingTunings,
        existingLicks: existingLicks,
        existingDirectives: existingDirectives,
        existingDiscoverySources: existingDiscoverySources,
        existingSettings: existingSettings,
        gigsToWrite: preparedGigsToWrite,
        favoritesToWrite: favoritesToWrite,
        tuningsToWrite: tuningsToWrite,
        licksToWrite: licksToWrite,
        directivesToWrite: directivesToWrite,
        discoverySourcesToWrite: discoverySourcesToWrite,
        editorChordsToWrite: editorChordsToWrite,
        settingsToWrite: settingsToWrite,
        staged: staged,
        onBeforeCommit: onBeforeCommit,
      );
    }

    return ImportSummary(
      importedCount: importedCount,
      overwrittenCount: overwrittenCount,
      skippedCount: skippedCount,
      identicalSongsSkipped: identicalSongsSkipped,
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  Future<List<({Gig gig, String? replaceGigId})>> _prepareGigsForImport({
    required List<Gig> existingGigs,
    required List<({Gig gig, String? replaceGigId})> gigsToWrite,
    required String? rootDirectory,
    required List<ExportableSongEntry> songsBeingImported,
  }) async {
    if (gigsToWrite.isEmpty) return gigsToWrite;

    final replacedIds = gigsToWrite
        .map((entry) => entry.replaceGigId)
        .whereType<String>()
        .toSet();
    final usedGigIds = <String>{};
    final usedSetIds = <String>{};
    final usedSongIds = <String>{};
    for (final existing in existingGigs) {
      if (replacedIds.contains(existing.id)) continue;
      usedGigIds.add(existing.id);
      for (final songSet in existing.sets) {
        usedSetIds.add(songSet.id);
        for (final gigSong in songSet.songs) {
          usedSongIds.add(gigSong.id);
        }
      }
    }

    Set<String>? destinationRelativePaths;
    if (rootDirectory != null && rootDirectory.trim().isNotEmpty) {
      final localSongs = await _fileGateway.readLibrarySongs(rootDirectory);
      destinationRelativePaths = <String>{
        for (final song in localSongs) song.relativePath.toLowerCase(),
        for (final song in songsBeingImported) song.relativePath.toLowerCase(),
      };
    }

    var idCounter = 0;
    String allocateUniqueId(String candidate, Set<String> used) {
      if (used.add(candidate)) return candidate;
      while (true) {
        idCounter++;
        final next = '${candidate}_imp_${_now().microsecondsSinceEpoch}_$idCounter';
        if (used.add(next)) return next;
      }
    }

    final prepared = <({Gig gig, String? replaceGigId})>[];
    for (final entry in gigsToWrite) {
      final gig = entry.gig;
      final gigId = allocateUniqueId(gig.id, usedGigIds);
      final updatedSets = <SongSet>[];
      for (final songSet in gig.sets) {
        final setId = allocateUniqueId(songSet.id, usedSetIds);
        final updatedSongs = <GigSong>[];
        for (final gigSong in songSet.songs) {
          final songId = allocateUniqueId(gigSong.id, usedSongIds);
          final rawPath = gigSong.relativePath.trim();
          bool isBroken = gigSong.isBroken;
          String? brokenReason = gigSong.brokenReason;
          if (destinationRelativePaths != null) {
            if (rawPath.isEmpty) {
              isBroken = true;
              brokenReason = 'Song file path is empty';
            } else {
              try {
                final safe = ArchivePathValidator.validateSongRelativePath(
                  rawPath,
                );
                if (destinationRelativePaths.contains(safe.toLowerCase())) {
                  isBroken = false;
                  brokenReason = null;
                } else {
                  isBroken = true;
                  brokenReason = 'Song file not found in library';
                }
              } on ArchiveValidationException {
                isBroken = true;
                brokenReason = 'Invalid song file path';
              }
            }
          }
          updatedSongs.add(
            gigSong.copyWith(
              id: songId,
              isBroken: isBroken,
              brokenReason: brokenReason,
            ),
          );
        }
        updatedSets.add(songSet.copyWith(id: setId, songs: updatedSongs));
      }
      prepared.add((
        gig: gig.copyWith(id: gigId, sets: updatedSets),
        replaceGigId: entry.replaceGigId,
      ));
    }
    return prepared;
  }

  Future<void> _applyToSqliteTransaction({
    required Transaction txn,
    required List<({Gig gig, String? replaceGigId})> gigsToWrite,
    required List<ChordChart> favoritesToWrite,
    required List<InstrumentTuning> tuningsToWrite,
    required List<GuitarLick> licksToWrite,
    required List<String> directivesToWrite,
    required List<CustomDiscoverySourceConfig> discoverySourcesToWrite,
    required List<String> editorChordsToWrite,
    required Map<String, String> settingsToWrite,
  }) async {
    final nowMs = _now().millisecondsSinceEpoch;

    for (final entry in gigsToWrite) {
      final gig = entry.gig;
      if (entry.replaceGigId != null) {
        await txn.delete(
          'gigs',
          where: 'id = ?',
          whereArgs: <Object>[entry.replaceGigId!],
        );
      }
      await txn.insert('gigs', <String, Object?>{
        'id': gig.id,
        'title': gig.title,
        'date': gig.date?.toIso8601String(),
        'venue': gig.venue,
        'notes': gig.notes,
        'start_time': gig.startTime,
      });
      for (var setIndex = 0; setIndex < gig.sets.length; setIndex++) {
        final songSet = gig.sets[setIndex];
        await txn.insert('song_sets', <String, Object?>{
          'id': songSet.id,
          'gig_id': gig.id,
          'position': setIndex,
          'title': songSet.title,
        });
        for (var songIndex = 0; songIndex < songSet.songs.length; songIndex++) {
          final gigSong = songSet.songs[songIndex];
          await txn.insert('gig_songs', <String, Object?>{
            'id': gigSong.id,
            'set_id': songSet.id,
            'position': songIndex,
            'relative_path': gigSong.relativePath,
            'is_broken': gigSong.isBroken ? 1 : 0,
            'broken_reason': gigSong.brokenReason,
          });
        }
      }
    }

    for (final chart in favoritesToWrite) {
      await txn.insert('favorite_chord_charts', <String, Object?>{
        'instrument': chart.instrument.id,
        'normalized_chord_name': chart.normalizedChordName,
        'chart_id': chart.id,
        'chord_name': chart.chordName,
        'chart_json': jsonEncode(chart.toJson()),
        'created_at': nowMs,
        'tuning_id': chart.tuningId,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    for (final tuning in tuningsToWrite) {
      final custom = tuning.copyWith(isCustom: true, isDefault: false);
      await txn.insert('instrument_tunings', <String, Object?>{
        'id': custom.id,
        'instrument_id': custom.instrumentId,
        'name': custom.name,
        'open_string_midi_json': jsonEncode(custom.openStringMidi),
        'open_string_names_json': jsonEncode(custom.openStringNames),
        'max_fret': custom.maxFret,
        'max_span': custom.maxSpan,
        'is_default': 0,
        'is_reentrant': custom.isReentrant ? 1 : 0,
        'is_custom': 1,
        'short_string_capo': custom.shortStringCapo,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    for (final lick in licksToWrite) {
      await SqliteGuitarLickRepository.upsertCustomLick(txn, lick);
    }

    for (final directive in directivesToWrite) {
      await txn.insert(
        'custom_directives',
        <String, Object?>{'name': directive},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    for (final source in discoverySourcesToWrite) {
      await txn.insert(
        'discovery_custom_sources',
        <String, Object?>{
          'id': source.id,
          'name': source.name,
          'url': source.url,
          'kind': source.kind.id,
          'enabled': source.enabled ? 1 : 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    if (editorChordsToWrite.isNotEmpty) {
      final maxRows = await txn.rawQuery(
        'SELECT COALESCE(MAX(sort_order), -1) AS max_order FROM editor_chord_palette',
      );
      var nextOrder = ((maxRows.first['max_order'] as int?) ?? -1) + 1;
      for (final chord in editorChordsToWrite) {
        final inserted = await txn.insert(
          'editor_chord_palette',
          <String, Object?>{
            'chord_name': chord,
            'sort_order': nextOrder,
            'is_built_in': 0,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        if (inserted != 0) {
          nextOrder++;
        }
      }
    }

    for (final setting in settingsToWrite.entries) {
      await txn.insert('app_settings', <String, Object?>{
        'key': setting.key,
        'value': setting.value,
        'updated_at': nowMs,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> _applyToFallbackRepositoriesWithRollback({
    required List<Gig> existingGigs,
    required List<ChordChart> existingFavorites,
    required List<InstrumentTuning> existingTunings,
    required List<GuitarLick> existingLicks,
    required List<String> existingDirectives,
    required List<CustomDiscoverySourceConfig> existingDiscoverySources,
    required Map<String, String> existingSettings,
    required List<({Gig gig, String? replaceGigId})> gigsToWrite,
    required List<ChordChart> favoritesToWrite,
    required List<InstrumentTuning> tuningsToWrite,
    required List<GuitarLick> licksToWrite,
    required List<String> directivesToWrite,
    required List<CustomDiscoverySourceConfig> discoverySourcesToWrite,
    required List<String> editorChordsToWrite,
    required Map<String, String> settingsToWrite,
    required StagedSongImport staged,
    Future<void> Function()? onBeforeCommit,
  }) async {
    try {
      for (final entry in gigsToWrite) {
        if (entry.replaceGigId != null && entry.replaceGigId != entry.gig.id) {
          await _gigRepository.deleteGig(entry.replaceGigId!);
        }
        await _gigRepository.saveGig(entry.gig);
      }
      for (final chart in favoritesToWrite) {
        await _favoritesRepository.saveFavorite(chart);
      }
      for (final tuning in tuningsToWrite) {
        await _tuningRepository.saveCustomTuning(tuning);
      }
      for (final lick in licksToWrite) {
        await _lickRepository.saveCustomLick(lick);
      }
      for (final directive in directivesToWrite) {
        await _chordProPreferencesRepository.addGlobalCustomDirective(
          directive,
        );
      }
      for (final source in discoverySourcesToWrite) {
        await _discoveryCacheRepository.saveCustomSource(source);
      }
      for (final chord in editorChordsToWrite) {
        await _chordProPreferencesRepository.addChordToPalette(chord);
      }
      for (final setting in settingsToWrite.entries) {
        await _writePortableSetting(setting.key, setting.value);
      }
      if (onBeforeCommit != null) {
        await onBeforeCommit();
      }
      await staged.commit();
    } catch (_) {
      await staged.rollback();
      // Restore repository state on fallback rollback.
      final currentGigs = await _gigRepository.loadGigs();
      for (final gig in currentGigs) {
        await _gigRepository.deleteGig(gig.id);
      }
      for (final gig in existingGigs) {
        await _gigRepository.saveGig(gig);
      }
      final currentFavorites = await _favoritesRepository.loadFavorites();
      for (final chart in currentFavorites) {
        await _favoritesRepository.removeFavorite(
          instrument: chart.instrument,
          normalizedChordName: chart.normalizedChordName,
          chartId: chart.id,
        );
      }
      for (final chart in existingFavorites) {
        await _favoritesRepository.saveFavorite(chart);
      }
      final currentTunings = await _tuningRepository.loadCustomTunings();
      for (final tuning in currentTunings) {
        await _tuningRepository.deleteCustomTuning(tuning.id);
      }
      for (final tuning in existingTunings) {
        await _tuningRepository.saveCustomTuning(tuning);
      }
      final currentLicks = await _lickRepository.loadLicks(customOnly: true);
      for (final lick in currentLicks) {
        await _lickRepository.deleteCustomLick(lick.id);
      }
      for (final lick in existingLicks) {
        await _lickRepository.saveCustomLick(lick);
      }
      final currentDirectives =
          await _chordProPreferencesRepository.loadGlobalCustomDirectives();
      for (final name in currentDirectives) {
        if (!existingDirectives.contains(name)) {
          await _chordProPreferencesRepository.removeGlobalCustomDirective(
            name,
          );
        }
      }
      final currentDiscoverySources =
          await _discoveryCacheRepository.loadCustomSources();
      for (final source in currentDiscoverySources) {
        await _discoveryCacheRepository.deleteCustomSource(source.id);
      }
      for (final source in existingDiscoverySources) {
        await _discoveryCacheRepository.saveCustomSource(source);
      }
      for (final chord in editorChordsToWrite) {
        await _chordProPreferencesRepository.removeChordFromPalette(chord);
      }
      for (final key in settingsToWrite.keys) {
        final previous = existingSettings[key];
        if (previous == null) {
          await _appSettingsRepository.remove(key);
        } else {
          await _writePortableSetting(key, previous);
        }
      }
      rethrow;
    }
  }

  Future<List<String>> _loadCustomEditorChords() async {
    final palette = await _chordProPreferencesRepository.loadChordPalette();
    final defaults = BandMoleDatabase.defaultEditorChords.toSet();
    return palette
        .where((chord) => !defaults.contains(chord))
        .toList(growable: false);
  }

  Future<Map<String, String>> _loadPortableSettings() async {
    final result = <String, String>{};
    for (final key in portableSettingKeys) {
      final raw = await _readPortableSetting(key);
      if (raw != null) {
        result[key] = raw;
      }
    }
    return result;
  }

  Future<String?> _readPortableSetting(String key) async {
    if (key == SongChartsController.leftHandedPrefKey ||
        key == SqliteChordProPreferencesRepository.hintDismissedKey ||
        key == SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey) {
      final value = await _appSettingsRepository.getBool(key);
      return value == null ? null : (value ? 'true' : 'false');
    }
    if (key == SqliteChordProPreferencesRepository.recentDirectivesPrefsKey) {
      final value = await _appSettingsRepository.getStringList(key);
      return value == null ? null : jsonEncode(value);
    }
    if (key == AutoScrollableTextNotifier.defaultFontSizeSettingKey) {
      final value = await _appSettingsRepository.getDouble(key);
      return value?.toString();
    }
    return _appSettingsRepository.getString(key);
  }

  Future<void> _writePortableSetting(String key, String value) async {
    if (key == SongChartsController.leftHandedPrefKey ||
        key == SqliteChordProPreferencesRepository.hintDismissedKey ||
        key == SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey) {
      await _appSettingsRepository.setBool(key, value == 'true');
      return;
    }
    if (key == SqliteChordProPreferencesRepository.recentDirectivesPrefsKey) {
      try {
        final decoded = jsonDecode(value);
        if (decoded is List<Object?>) {
          await _appSettingsRepository.setStringList(
            key,
            decoded.whereType<String>().toList(growable: false),
          );
        }
      } catch (_) {
        // Ignore malformed string-list setting value on fallback write.
      }
      return;
    }
    if (key == AutoScrollableTextNotifier.defaultFontSizeSettingKey) {
      final parsed = double.tryParse(value);
      if (parsed != null) {
        await _appSettingsRepository.setDouble(key, parsed);
      }
      return;
    }
    await _appSettingsRepository.setString(key, value);
  }
}
