import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/data_transfer/data/data_transfer_service.dart';
import 'package:bandmole/src/features/data_transfer/data/io_data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/bandmole_archive_codec.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/data_transfer/presentation/data_transfer_l10n.dart';
import 'package:bandmole/src/features/preferences/data/preference_service.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/built_in_chord_library.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_groups/data/sqlite_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:bandmole/src/features/song_loader/data/android_saf_library.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  final chartC = const BuiltInChordLibrary()
      .lookup(ParsedChord.tryParse('C')!, ChordInstrument.guitar)
      .first;
  final chartG = const BuiltInChordLibrary()
      .lookup(ParsedChord.tryParse('G')!, ChordInstrument.guitar)
      .first;

  Future<
    ({
      Directory tempDir,
      Directory songsDir,
      BandMoleDatabase db,
      SqliteGigRepository gigs,
      SqliteChordChartFavoritesRepository favs,
      SqliteChordProPreferencesRepository editorPrefs,
      SqliteAppSettingsRepository settings,
      DataTransferService service,
    })
  >
  createHarness() async {
    final tempDir = await Directory.systemTemp.createTemp('bandmole_dt_test_');
    final songsDir = Directory('${tempDir.path}${Platform.pathSeparator}songs')
      ..createSync(recursive: true);
    final db = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async =>
          '${tempDir.path}${Platform.pathSeparator}bandmole.db',
    );
    final settings = SqliteAppSettingsRepository(
      openDatabase: () => db.database,
    );
    final gigs = SqliteGigRepository.shared(openDatabase: () => db.database);
    final favs = SqliteChordChartFavoritesRepository.shared(
      openDatabase: () => db.database,
    );
    final editorPrefs = SqliteChordProPreferencesRepository.shared(
      openDatabase: () => db.database,
      settingsRepository: settings,
    );
    final gateway = IoDataTransferFileGateway();
    final service = DataTransferService(
      gigRepository: gigs,
      favoritesRepository: favs,
      chordProPreferencesRepository: editorPrefs,
      appSettingsRepository: settings,
      fileGateway: gateway,
      unifiedDatabase: db,
    );
    addTearDown(() async {
      await db.close();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    return (
      tempDir: tempDir,
      songsDir: songsDir,
      db: db,
      gigs: gigs,
      favs: favs,
      editorPrefs: editorPrefs,
      settings: settings,
      service: service,
    );
  }

  test('exports ZIP, skips identical songs silently, resolves per-item Skip/Overwrite and bulk SkipAll/OverwriteAll', () async {
    final h = await createHarness();
    addTearDown(() async {
      await h.db.close();
      if (h.tempDir.existsSync()) h.tempDir.deleteSync(recursive: true);
    });

    // Seed initial export state.
    final sep = Platform.pathSeparator;
    File('${h.songsDir.path}${sep}same.chopro')
        .writeAsStringSync('{title: Same}\n[C]Identical');
    Directory('${h.songsDir.path}${sep}rock').createSync(recursive: true);
    File('${h.songsDir.path}${sep}rock${sep}diff.chopro')
        .writeAsStringSync('{title: Diff v1}\n[G]Archive version');
    File('${h.songsDir.path}${sep}brand_new.chopro')
        .writeAsStringSync('{title: Brand New}\n[D]Fresh');

    await h.gigs.saveGig(
      Gig(
        id: 'gig-1',
        title: 'Club Show',
        venue: 'Archive Venue',
        sets: [
          SongSet(
            id: 'set-1',
            title: 'Set 1',
            songs: const [GigSong(id: 'gs-1', relativePath: 'same.chopro')],
          ),
        ],
      ),
    );
    await h.gigs.saveGig(
      Gig(
        id: 'gig-2',
        title: 'Acoustic Set',
        sets: [SongSet(id: 'set-2', title: 'Set 1')],
      ),
    );
    await h.favs.saveFavorite(chartC);
    await h.editorPrefs.addGlobalCustomDirective('x_cue');
    await h.settings.setString(themePreferenceKey, 'greenDark');
    await h.settings.setString('song_root_directory', h.songsDir.path);

    // Export full snapshot.
    final snapshot = await h.service.loadExportSnapshot(
      rootDirectory: h.songsDir.path,
    );
    expect(snapshot.settings.containsKey('song_root_directory'), isFalse);
    expect(snapshot.songs.length, 3);

    final zipBytes = h.service.encodeSelectedBundle(
      snapshot,
      snapshot.selectAll(),
    );
    final bundle = h.service.inspectArchiveBytes(zipBytes);

    // Mutate local state to create conflicts + missing new items + identical song.
    await h.gigs.deleteGig('gig-2'); // Acoustic Set will be a clean new import.
    await h.gigs.deleteGig('gig-1');
    await h.gigs.saveGig(
      Gig(
        id: 'gig-local-different-id',
        title: '  club   show ', // Same normalized title -> conflict!
        venue: 'Local Venue',
        sets: [SongSet(id: 'set-local', title: 'Local Set')],
      ),
    );
    await h.favs.removeFavorite(
      instrument: chartC.instrument,
      normalizedChordName: chartC.normalizedChordName,
      chartId: chartC.id,
    );
    await h.favs.saveFavorite(chartG);
    await h.settings.setString(themePreferenceKey, 'blueLight'); // Conflict!
    File('${h.songsDir.path}${sep}rock${sep}diff.chopro')
        .writeAsStringSync('{title: Diff Local}\n[A]Local version');
    File('${h.songsDir.path}${sep}brand_new.chopro').deleteSync();

    // Import #1: Skip all conflicts -> non-conflicting items imported, conflicts preserved!
    final prompted1 = <ImportConflict>[];
    final summarySkip = await h.service.executeImport(
      bundle: bundle,
      selection: bundle.selectAll(),
      rootDirectory: h.songsDir.path,
      resolveConflict: (conflict) async {
        prompted1.add(conflict);
        return ConflictDecision.skipAll;
      },
    );

    expect(prompted1.length, 1); // Bulk Skip All stopped further prompts!
    expect(summarySkip.cancelled, isFalse);
    expect(summarySkip.identicalSongsSkipped, 1); // same.chopro skipped silently
    expect(summarySkip.importedCount, 3); // gig-2, chartC, brand_new.chopro
    expect(summarySkip.skippedCount, 4); // gig-1, x_cue, themeData, diff.chopro
    expect(summarySkip.overwrittenCount, 0);

    expect(
      (await h.gigs.loadGigs()).map((g) => g.title).toSet(),
      {'  club   show ', 'Acoustic Set'},
    );
    expect(await h.settings.getString(themePreferenceKey), 'blueLight');
    expect(
      File('${h.songsDir.path}${sep}rock${sep}diff.chopro').readAsStringSync(),
      contains('Local version'),
    );
    expect(File('${h.songsDir.path}${sep}brand_new.chopro').existsSync(), isTrue);

    // Import #2: Overwrite All conflicts -> updates gig (replacing old ID), setting, and diff.chopro!
    final prompted2 = <ImportConflict>[];
    final summaryOverwrite = await h.service.executeImport(
      bundle: bundle,
      selection: bundle.selectAll(),
      rootDirectory: h.songsDir.path,
      resolveConflict: (conflict) async {
        prompted2.add(conflict);
        return ConflictDecision.overwriteAll;
      },
    );
    expect(prompted2.length, 1);
    expect(summaryOverwrite.overwrittenCount, greaterThanOrEqualTo(4));
    expect(summaryOverwrite.identicalSongsSkipped, 2); // same + brand_new now identical

    final gigsAfter = await h.gigs.loadGigs();
    expect(gigsAfter.length, 2);
    expect(
      gigsAfter.firstWhere((g) => g.title == 'Club Show').venue,
      'Archive Venue',
    );
    expect(await h.settings.getString(themePreferenceKey), 'greenDark');
    expect(
      File('${h.songsDir.path}${sep}rock${sep}diff.chopro').readAsStringSync(),
      contains('Archive version'),
    );
  });

  test('rolls back BOTH SQLite database and staged song files atomically on failure or cancel', () async {
    final h = await createHarness();
    addTearDown(() async {
      await h.db.close();
      if (h.tempDir.existsSync()) h.tempDir.deleteSync(recursive: true);
    });

    final sep = Platform.pathSeparator;
    final existingFile = File('${h.songsDir.path}${sep}existing.chopro')
      ..writeAsStringSync('{title: Original Local}');

    await h.gigs.saveGig(
      Gig(
        id: 'local-gig',
        title: 'Local Gig',
        venue: 'Original Venue',
        sets: [SongSet(id: 's-local', title: 'Set 1')],
      ),
    );
    await h.settings.setString(themePreferenceKey, 'blueDark');

    final incomingBundle = DataTransferBundle(
      manifest: DataTransferManifest(
        createdAt: DateTime.utc(2026, 12, 4),
        entityTypes: DataTransferCategory.values,
      ),
      gigs: [
        Gig(
          id: 'incoming-gig',
          title: 'Local Gig',
          venue: 'Replaced Venue',
          sets: [SongSet(id: 's-inc', title: 'Set 1')],
        ),
        Gig(
          id: 'new-gig',
          title: 'New Gig',
          sets: [SongSet(id: 's-new', title: 'Set 1')],
        ),
      ],
      customDirectives: const ['x_rollback_dir'],
      settings: const {themePreferenceKey: 'greenLight'},
      songs: [
        ExportableSongEntry(
          relativePath: 'existing.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Overwritten}')),
        ),
        ExportableSongEntry(
          relativePath: 'nested/extracted.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Should Roll Back}')),
        ),
      ],
    );

    // 1. Cancel during conflict resolution makes zero changes.
    final cancelled = await h.service.executeImport(
      bundle: incomingBundle,
      selection: incomingBundle.selectAll(),
      rootDirectory: h.songsDir.path,
      resolveConflict: (_) async => ConflictDecision.cancel,
    );
    expect(cancelled.cancelled, isTrue);
    expect((await h.gigs.loadGigs()).length, 1);
    expect(existingFile.readAsStringSync(), '{title: Original Local}');

    // 2. Failure right before commit rolls back BOTH SQLite transaction and staged song files!
    await expectLater(
      h.service.executeImport(
        bundle: incomingBundle,
        selection: incomingBundle.selectAll(),
        rootDirectory: h.songsDir.path,
        resolveConflict: (_) async => ConflictDecision.overwriteAll,
        onBeforeCommit: () async => throw StateError('simulated crash'),
      ),
      throwsStateError,
    );

    final gigsAfterCrash = await h.gigs.loadGigs();
    expect(gigsAfterCrash.length, 1);
    expect(gigsAfterCrash.single.venue, 'Original Venue');
    expect(await h.editorPrefs.loadGlobalCustomDirectives(), isEmpty);
    expect(await h.settings.getString(themePreferenceKey), 'blueDark');
    expect(existingFile.readAsStringSync(), '{title: Original Local}');
    expect(
      File('${h.songsDir.path}${sep}nested${sep}extracted.chopro').existsSync(),
      isFalse,
    );
  });

  test('fallback repository import commits and rolls back cleanly without unifiedDatabase', () async {
    final h = await createHarness();
    final sep = Platform.pathSeparator;
    final existingFile = File('${h.songsDir.path}${sep}keep.chopro')
      ..writeAsStringSync('{title: Local Keep}');

    await h.gigs.saveGig(
      Gig(
        id: 'local-gig',
        title: 'Tour Gig',
        venue: 'Local Club',
        sets: [SongSet(id: 's-local', title: 'Set 1')],
      ),
    );
    await h.favs.saveFavorite(chartC);
    await h.editorPrefs.addGlobalCustomDirective('x_existing');
    await h.settings.setString(themePreferenceKey, 'blueDark');

    // Service WITHOUT unifiedDatabase exercises fallback repository commit & rollback.
    final fallbackService = DataTransferService(
      gigRepository: h.gigs,
      favoritesRepository: h.favs,
      chordProPreferencesRepository: h.editorPrefs,
      appSettingsRepository: h.settings,
      fileGateway: IoDataTransferFileGateway(
        saveZipPicker: ({required suggestedFileName, required bytes}) async =>
            null,
        pickZipArchive: () async => null,
      ),
    );

    // Cancelled save / pick return null cleanly.
    final snap = await fallbackService.loadExportSnapshot(
      rootDirectory: h.songsDir.path,
    );
    expect(
      await fallbackService.exportSelectionToFile(
        snapshot: snap,
        selection: snap.selectAll(),
      ),
      isNull,
    );
    expect(await fallbackService.pickAndInspectArchive(), isNull);

    final incoming = DataTransferBundle(
      manifest: DataTransferManifest(
        createdAt: DateTime.utc(2026, 12, 4),
        entityTypes: DataTransferCategory.values,
      ),
      gigs: [
        Gig(
          id: 'incoming-gig',
          title: '  tour   gig ',
          venue: 'New Arena',
          sets: [SongSet(id: 's-in-1', title: 'Set 1')],
        ),
        Gig(
          id: 'brand-new-gig',
          title: 'Brand New Gig',
          sets: [SongSet(id: 's-in-2', title: 'Set 1')],
        ),
      ],
      favorites: [chartC, chartG],
      customDirectives: const ['x_existing', 'x_new_dir'],
      settings: const {
        themePreferenceKey: 'redLight',
        'reader_default_font_size': '26',
      },
      songs: [
        ExportableSongEntry(
          relativePath: 'keep.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Overwritten}')),
        ),
        ExportableSongEntry(
          relativePath: 'brand_new.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Brand New}')),
        ),
      ],
    );

    // First verify rollback on error restores gigs, favorites, directives, settings, and songs.
    await expectLater(
      () => fallbackService.executeImport(
        bundle: incoming,
        selection: incoming.selectAll(),
        rootDirectory: h.songsDir.path,
        resolveConflict: (_) async => ConflictDecision.overwriteAll,
        onBeforeCommit: () async => throw StateError('fallback fail'),
      ),
      throwsStateError,
    );

    expect((await h.gigs.loadGigs()).map((g) => g.venue).toList(), ['Local Club']);
    expect((await h.favs.loadFavorites()).length, 1);
    expect(await h.editorPrefs.loadGlobalCustomDirectives(), ['x_existing']);
    expect(await h.settings.getString(themePreferenceKey), 'blueDark');
    expect(await h.settings.getString('reader_default_font_size'), isNull);
    expect(existingFile.readAsStringSync(), '{title: Local Keep}');
    expect(File('${h.songsDir.path}${sep}brand_new.chopro').existsSync(), isFalse);

    // Next verify identical directives & identical favorites skip silently without prompting,
    // while differing favorites, gigs, settings, and songs prompt conflict resolution.
    final modifiedChartC = ChordChart.fromJson(<String, Object?>{
      ...chartC.toJson(),
      'voicingName': 'Alternate C Voicing',
    });
    final incomingWithDiffFavorite = DataTransferBundle(
      manifest: incoming.manifest,
      gigs: incoming.gigs,
      favorites: [modifiedChartC, chartG],
      customDirectives: incoming.customDirectives,
      customEditorChords: const ['Cmaj9'],
      settings: incoming.settings,
      songs: incoming.songs,
    );

    final seenCategories = <DataTransferCategory>[];
    final summary = await fallbackService.executeImport(
      bundle: incomingWithDiffFavorite,
      selection: incomingWithDiffFavorite.selectAll(),
      rootDirectory: h.songsDir.path,
      resolveConflict: (conflict) async {
        seenCategories.add(conflict.category);
        if (conflict.category == DataTransferCategory.favorites) {
          return ConflictDecision.skip;
        }
        return ConflictDecision.overwrite;
      },
    );

    expect(summary.cancelled, isFalse);
    expect(seenCategories, containsAll(<DataTransferCategory>[
      DataTransferCategory.gigs,
      DataTransferCategory.favorites,
      DataTransferCategory.settings,
      DataTransferCategory.songs,
    ]));
    // Identical custom directive skipped silently without prompting.
    expect(seenCategories, isNot(contains(DataTransferCategory.customDirectives)));
    expect(summary.overwrittenCount, 3); // gig + themeData + keep.chopro
    expect(summary.skippedCount, 2); // differing favorite skipped + x_existing skipped silently
    expect(summary.importedCount, 6); // brand-new-gig + chartG + x_new_dir + font_size + editorChords + brand_new.chopro
    expect(await h.editorPrefs.loadChordPalette(), contains('Cmaj9'));
    expect(await h.settings.getString(themePreferenceKey), 'redLight');
    expect(await h.settings.getDouble('reader_default_font_size'), 26.0);
    expect(existingFile.readAsStringSync(), '{title: Overwritten}');
    expect(File('${h.songsDir.path}${sep}brand_new.chopro').existsSync(), isTrue);
  });

  test('R6-TD-02/04/05: preserves renamed gig with colliding UUID, round-trips custom editor chords, revalidates is_broken, and warns on missing local songs', () async {
    final h = await createHarness();
    final sep = Platform.pathSeparator;
    File('${h.songsDir.path}${sep}present.chopro')
        .writeAsStringSync('{title: Present}');

    // Export an archive with a gig ("Friday Gig") + custom editor chord ("Cmaj9").
    await h.gigs.saveGig(
      Gig(
        id: 'shared-gig-id',
        title: 'Friday Gig',
        venue: 'Original Hall',
        sets: [
          SongSet(
            id: 'shared-set-id',
            title: 'Set 1',
            songs: [
              GigSong(
                id: 'shared-song-id',
                relativePath: 'present.chopro',
                isBroken: true,
                brokenReason: 'Was missing on old device',
              ),
              GigSong(
                id: 'shared-song-missing',
                relativePath: 'absent.chopro',
                isBroken: false,
              ),
            ],
          ),
        ],
      ),
    );
    await h.editorPrefs.addChordToPalette('Cmaj9');

    final snapshot = await h.service.loadExportSnapshot(
      rootDirectory: h.songsDir.path,
    );
    expect(snapshot.customEditorChords, contains('Cmaj9'));
    // Export gigs + settings (gigs-only without songs) to verify gigs-only local warning too.
    final gigsOnlySelection = DataTransferSelection(
      gigIds: snapshot.gigs.map((g) => g.id).toSet(),
      settingKeys: const {DataTransferBundle.customEditorChordsSettingKey},
    );
    final archiveBytes = h.service.encodeSelectedBundle(
      snapshot,
      gigsOnlySelection,
    );

    // Rename the local gig to "Saturday Gig" keeping the SAME gig/set/song UUIDs!
    await h.gigs.saveGig(
      Gig(
        id: 'shared-gig-id',
        title: 'Saturday Gig',
        venue: 'Renamed Local Hall',
        sets: [
          SongSet(
            id: 'shared-set-id',
            title: 'Set 1',
            songs: [
              GigSong(id: 'shared-song-id', relativePath: 'present.chopro'),
            ],
          ),
        ],
      ),
    );

    // Pick archive via gateway with rootDirectory -> gigs-only missing local song warning emitted!
    final pickService = DataTransferService(
      gigRepository: h.gigs,
      favoritesRepository: h.favs,
      chordProPreferencesRepository: h.editorPrefs,
      appSettingsRepository: h.settings,
      unifiedDatabase: h.db,
      fileGateway: IoDataTransferFileGateway(
        pickZipArchive: () async => (fileName: 'gigs.zip', bytes: archiveBytes),
      ),
    );
    final inspected = await pickService.pickAndInspectArchive(
      rootDirectory: h.songsDir.path,
    );
    expect(inspected, isNotNull);
    expect(
      inspected!.bundle.warnings.any((w) => w.contains('absent.chopro')),
      isTrue,
    );

    // Execute import -> MUST NOT silently overwrite "Saturday Gig" and MUST NOT fail PK constraints!
    var conflictsPrompted = 0;
    final summary = await pickService.executeImport(
      bundle: inspected.bundle,
      selection: inspected.bundle.selectAll(),
      rootDirectory: h.songsDir.path,
      resolveConflict: (_) async {
        conflictsPrompted++;
        return ConflictDecision.overwrite;
      },
    );
    expect(conflictsPrompted, 0);
    expect(summary.cancelled, isFalse);

    final allGigs = await h.gigs.loadGigs();
    expect(allGigs.length, 2);
    final saturday = allGigs.firstWhere((g) => g.title == 'Saturday Gig');
    final friday = allGigs.firstWhere((g) => g.title == 'Friday Gig');
    expect(saturday.venue, 'Renamed Local Hall');
    expect(friday.id, isNot(saturday.id));
    expect(friday.sets.single.id, isNot(saturday.sets.single.id));
    // is_broken recalculated against destination library: present.chopro cleared, absent.chopro marked broken!
    final presentSong = friday.sets.single.songs.firstWhere(
      (s) => s.relativePath == 'present.chopro',
    );
    final absentSong = friday.sets.single.songs.firstWhere(
      (s) => s.relativePath == 'absent.chopro',
    );
    expect(presentSong.isBroken, isFalse);
    expect(absentSong.isBroken, isTrue);

    // Default backup filename includes UTC date stamp.
    expect(
      RegExp(r'^bandmole_backup_\d{4}-\d{2}-\d{2}\.zip$').hasMatch(
        pickService.defaultBackupFileName(),
      ),
      isTrue,
    );
  });

  test('IoDataTransferFileGateway handles empty root, disk rollback, and Android SAF staging/rollback', () async {
    final tempDir = await Directory.systemTemp.createTemp('bandmole_gw_test_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });
    final sep = Platform.pathSeparator;
    final existingSong = File('${tempDir.path}${sep}exist.chopro')
      ..writeAsStringSync('{title: Original}');

    final diskGateway = IoDataTransferFileGateway();
    expect(await diskGateway.readLibrarySongs('  '), isEmpty);
    expect(
      await diskGateway.readLocalSongBytes(
        rootDirectory: ' ',
        relativePath: 'exist.chopro',
      ),
      isNull,
    );
    expect(
      await diskGateway.readLocalSongBytes(
        rootDirectory: tempDir.path,
        relativePath: 'missing.chopro',
      ),
      isNull,
    );

    // Empty songs list uses no-op staging; empty root throws unsafePath.
    final noop = await diskGateway.stageSongWrites(
      rootDirectory: tempDir.path,
      songsToWrite: const [],
    );
    await noop.commit();
    await noop.rollback();

    await expectLater(
      () => diskGateway.stageSongWrites(
        rootDirectory: '',
        songsToWrite: [
          ExportableSongEntry(
            relativePath: 'a.chopro',
            bytes: Uint8List.fromList(utf8.encode('a')),
          ),
        ],
      ),
      throwsA(isA<ArchiveValidationException>()),
    );

    // Commit and then trigger rollback when a subsequent write fails (destination is a directory).
    final collisionDir = Directory('${tempDir.path}${sep}blocked.chopro')
      ..createSync();
    expect(collisionDir.existsSync(), isTrue);
    final failingStage = await diskGateway.stageSongWrites(
      rootDirectory: tempDir.path,
      songsToWrite: [
        ExportableSongEntry(
          relativePath: 'exist.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Mutated}')),
        ),
        ExportableSongEntry(
          relativePath: 'fresh.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Fresh}')),
        ),
        ExportableSongEntry(
          relativePath: 'blocked.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Fails}')),
        ),
      ],
    );
    await expectLater(
      () => failingStage.commit(),
      throwsA(isA<FileSystemException>()),
    );
    // Original restored and newly written file deleted!
    expect(existingSong.readAsStringSync(), '{title: Original}');
    expect(File('${tempDir.path}${sep}fresh.chopro').existsSync(), isFalse);

    // Android SAF gateway coverage: readLibrarySongs, readLocalSongBytes, commit, and rollback on failure.
    final fakeSaf = _FakeAndroidSafLibrary();
    final fakeScanner = _FakeSafScanner([
      const SongFile(
        path: 'content://tree/doc1',
        displayPath: 'rock/a.chopro',
      ),
    ]);
    fakeSaf.files['content://tree/doc1'] = '{title: Original SAF}';

    final safGateway = IoDataTransferFileGateway(
      scanner: fakeScanner,
      safLibrary: fakeSaf,
    );
    final safSongs = await safGateway.readLibrarySongs('content://tree');
    expect(safSongs.single.relativePath, 'rock/a.chopro');
    expect(
      utf8.decode(
        (await safGateway.readLocalSongBytes(
          rootDirectory: 'content://tree',
          relativePath: 'rock/a.chopro',
        ))!,
      ),
      '{title: Original SAF}',
    );
    expect(
      await safGateway.readLocalSongBytes(
        rootDirectory: 'content://tree',
        relativePath: 'missing.chopro',
      ),
      isNull,
    );

    final safStageOk = await safGateway.stageSongWrites(
      rootDirectory: 'content://tree',
      songsToWrite: [
        ExportableSongEntry(
          relativePath: 'rock/a.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Updated SAF}')),
        ),
        ExportableSongEntry(
          relativePath: 'new.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: New SAF}')),
        ),
      ],
    );
    await safStageOk.commit();
    expect(fakeSaf.files['content://tree/doc1'], '{title: Updated SAF}');
    expect(fakeSaf.files['content://tree/new.chopro'], '{title: New SAF}');

    // Trigger SAF failure on third write and verify first file restores and second new file is DELETED!
    fakeSaf.failOnRelativePath = 'boom.chopro';
    final safStageFail = await safGateway.stageSongWrites(
      rootDirectory: 'content://tree',
      songsToWrite: [
        ExportableSongEntry(
          relativePath: 'rock/a.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Should Rollback}')),
        ),
        ExportableSongEntry(
          relativePath: 'nested/new_orphan.txt',
          bytes: Uint8List.fromList(utf8.encode('Orphan lyrics')),
        ),
        ExportableSongEntry(
          relativePath: 'boom.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Boom}')),
        ),
      ],
    );
    await expectLater(() => safStageFail.commit(), throwsStateError);
    expect(fakeSaf.files['content://tree/doc1'], '{title: Updated SAF}');
    expect(fakeSaf.sawCreateSubfolders, isTrue);
    expect(
      fakeSaf.deletedUris,
      contains('content://tree/nested/new_orphan.txt'),
    );
    expect(
      fakeSaf.files.containsKey('content://tree/nested/new_orphan.txt'),
      isFalse,
    );
  });

  test('DataTransferService handles granular selection, empty selection, cancel decisions, identical settings, and invalid gig paths', () async {
    final h = await createHarness();
    final sep = Platform.pathSeparator;
    final sampleG = const BuiltInChordLibrary()
        .lookup(ParsedChord.tryParse('G')!, ChordInstrument.guitar)
        .first;
    final sampleC = const BuiltInChordLibrary()
        .lookup(ParsedChord.tryParse('C')!, ChordInstrument.guitar)
        .first;
    final altG = ChordChart.fromJson({
      ...sampleG.toJson(),
      'frets': const [3, 2, 0, 0, 3, 3],
    });

    // Seed local state that will conflict with archive items.
    await h.gigs.saveGig(
      Gig(
        id: 'local-g1',
        title: 'Local Keep',
        sets: [SongSet(id: 's1', title: 'Set 1')],
      ),
    );
    await h.favs.saveFavorite(sampleG);
    await h.editorPrefs.addGlobalCustomDirective('x_existing');
    await h.settings.setString(themePreferenceKey, 'light');
    await h.settings.setString(
      'reader_default_font_size',
      '20.0',
    );
    File('${h.songsDir.path}${sep}conflict.chopro')
        .writeAsStringSync('{title: Local}');

    final archiveBundle = DataTransferBundle(
      manifest: DataTransferManifest(
        createdAt: DateTime.utc(2026, 12, 10),
        entityTypes: DataTransferCategory.values,
      ),
      gigs: [
        Gig(
          id: 'imp-g1',
          title: 'Imported Selected',
          sets: [
            SongSet(
              id: 'is1',
              title: 'Set 1',
              songs: const [
                GigSong(id: 'igs1', relativePath: ''),
                GigSong(id: 'igs2', relativePath: '../escape.chopro'),
              ],
            ),
          ],
        ),
        Gig(
          id: 'imp-g2',
          title: 'Imported Unselected',
          sets: [SongSet(id: 'is2', title: 'Set 1')],
        ),
      ],
      favorites: [altG, sampleC],
      customDirectives: const ['x_selected', 'x_skipped'],
      customEditorChords: const ['Ebmaj9'],
      settings: const {
        themePreferenceKey: 'dark', // differs from local 'light' -> conflicts
        'reader_default_font_size': '20.0', // identical to local -> skipped silently
      },
      songs: [
        ExportableSongEntry(
          relativePath: 'conflict.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Archive}')),
        ),
      ],
    );
    final zipBytes = BandMoleArchiveCodec().encode(archiveBundle);

    // Inspect archive with invalid gig song path.
    final inspected = h.service.inspectArchiveBytes(zipBytes);
    expect(inspected.warnings, isNotEmpty);

    // Empty selection is a safe no-op.
    final emptySummary = await h.service.executeImport(
      bundle: archiveBundle,
      selection: const DataTransferSelection(),
      rootDirectory: h.songsDir.path,
      resolveConflict: (_) async => ConflictDecision.skip,
    );
    expect(emptySummary.cancelled, isFalse);
    expect(emptySummary.importedCount, 0);

    // Cancel on favorite conflict, setting conflict, and song conflict each abort cleanly.
    final cancelFav = await h.service.executeImport(
      bundle: archiveBundle,
      selection: DataTransferSelection(
        favoriteKeys: {DataTransferBundle.favoriteKey(altG)},
      ),
      rootDirectory: h.songsDir.path,
      resolveConflict: (_) async => ConflictDecision.cancel,
    );
    expect(cancelFav.cancelled, isTrue);

    final cancelSetting = await h.service.executeImport(
      bundle: archiveBundle,
      selection: const DataTransferSelection(
        settingKeys: {themePreferenceKey},
      ),
      rootDirectory: h.songsDir.path,
      resolveConflict: (_) async => ConflictDecision.cancel,
    );
    expect(cancelSetting.cancelled, isTrue);

    final cancelSong = await h.service.executeImport(
      bundle: archiveBundle,
      selection: const DataTransferSelection(
        songRelativePaths: {'conflict.chopro'},
      ),
      rootDirectory: h.songsDir.path,
      resolveConflict: (_) async => ConflictDecision.cancel,
    );
    expect(cancelSong.cancelled, isTrue);

    // Granular partial import: select 1 gig, 1 non-conflicting favorite, 1 directive,
    // custom editor chords, and identical setting (skipped silently without prompting).
    var prompts = 0;
    final partialSummary = await h.service.executeImport(
      bundle: archiveBundle,
      selection: DataTransferSelection(
        gigIds: const {'imp-g1'},
        favoriteKeys: {DataTransferBundle.favoriteKey(sampleC)},
        customDirectives: const {'x_selected'},
        settingKeys: const {
          'reader_default_font_size',
          DataTransferBundle.customEditorChordsSettingKey,
        },
      ),
      rootDirectory: h.songsDir.path,
      resolveConflict: (_) async {
        prompts++;
        return ConflictDecision.skip;
      },
    );
    expect(partialSummary.cancelled, isFalse);
    expect(prompts, 0);
    expect(partialSummary.importedCount, greaterThanOrEqualTo(4));
    expect(
      await h.editorPrefs.loadChordPalette(),
      contains('Ebmaj9'),
    );
    final loadedImportedGig = (await h.gigs.loadGigs()).singleWhere(
      (g) => g.title == 'Imported Selected',
    );
    expect(loadedImportedGig.sets.single.songs.any((s) => s.isBroken), isTrue);

    // Fallback non-SQLite service writes hintDismissedKey via ChordProPreferencesRepository.
    final spEditorPrefs = SharedPreferencesChordProPreferencesRepository();
    final fallbackService = DataTransferService(
      gigRepository: h.gigs,
      favoritesRepository: h.favs,
      chordProPreferencesRepository: spEditorPrefs,
      appSettingsRepository: SharedPreferencesAppSettingsRepository(),
      fileGateway: IoDataTransferFileGateway(),
    );
    final hintBundle = DataTransferBundle(
      manifest: DataTransferManifest(
        createdAt: DateTime.utc(2026, 12, 10),
        entityTypes: const [DataTransferCategory.settings],
      ),
      settings: const {
        SqliteChordProPreferencesRepository.hintDismissedKey: 'true',
      },
    );
    final hintSummary = await fallbackService.executeImport(
      bundle: hintBundle,
      selection: const DataTransferSelection(
        settingKeys: {SqliteChordProPreferencesRepository.hintDismissedKey},
      ),
      resolveConflict: (_) async => ConflictDecision.overwrite,
    );
    expect(hintSummary.importedCount + hintSummary.overwrittenCount, 1);
    expect(await spEditorPrefs.isHintDismissed(), isTrue);
  });

  test('Portable settings include recent editor directives and palette collapsed state (TD-14)', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final h = await createHarness();

    await h.settings.setStringList(
      SqliteChordProPreferencesRepository.recentDirectivesPrefsKey,
      const <String>['comment_box', 'highlight', 'title'],
    );
    await h.settings.setBool(
      SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey,
      true,
    );

    final snapshot = await h.service.loadExportSnapshot();
    expect(
      snapshot.settings[SqliteChordProPreferencesRepository.recentDirectivesPrefsKey],
      jsonEncode(const <String>['comment_box', 'highlight', 'title']),
    );
    expect(
      snapshot.settings[SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey],
      'true',
    );

    final encoded = h.service.encodeSelectedBundle(
      snapshot,
      snapshot.selectAll(),
    );
    final decoded = h.service.inspectArchiveBytes(encoded);

    // Import into SharedPreferences fallback repository to verify non-SQLite type fidelity.
    final spSettings = SharedPreferencesAppSettingsRepository();
    final fallbackService = DataTransferService(
      gigRepository: h.gigs,
      favoritesRepository: h.favs,
      chordProPreferencesRepository: SharedPreferencesChordProPreferencesRepository(),
      appSettingsRepository: spSettings,
      fileGateway: IoDataTransferFileGateway(),
    );
    final summary = await fallbackService.executeImport(
      bundle: decoded,
      selection: DataTransferSelection(
        settingKeys: const <String>{
          SqliteChordProPreferencesRepository.recentDirectivesPrefsKey,
          SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey,
        },
      ),
      resolveConflict: (_) async => ConflictDecision.overwrite,
    );
    expect(summary.cancelled, isFalse);
    expect(
      await spSettings.getStringList(
        SqliteChordProPreferencesRepository.recentDirectivesPrefsKey,
      ),
      const <String>['comment_box', 'highlight', 'title'],
    );
    expect(
      await spSettings.getBool(
        SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey,
      ),
      isTrue,
    );

    // Verify localized labels and summaries in DataTransferL10n.
    final l10n = EnglishAppLocalizations();
    expect(
      DataTransferL10n.settingLabel(
        SqliteChordProPreferencesRepository.recentDirectivesPrefsKey,
        l10n,
      ),
      l10n.dataTransferSettingRecentDirectives,
    );
    expect(
      DataTransferL10n.settingLabel(
        SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey,
        l10n,
      ),
      l10n.dataTransferSettingPaletteCollapsed,
    );
    expect(
      DataTransferL10n.settingValueSummary(
        SqliteChordProPreferencesRepository.recentDirectivesPrefsKey,
        '["comment_box"]',
        l10n,
      ),
      l10n.dataTransferValueCustomConfig,
    );
    expect(
      DataTransferL10n.settingValueSummary(
        SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey,
        'true',
        l10n,
      ),
      l10n.dataTransferValueEnabled,
    );
  });
}

class _FakeSafScanner implements SongLibraryScanner {
  _FakeSafScanner(this.songs);
  final List<SongFile> songs;

  @override
  Future<SongLibraryScanResult> scan(String rootPath) async {
    return SongLibraryScanResult(songs: songs);
  }
}

class _FakeAndroidSafLibrary extends AndroidSafLibrary {
  final Map<String, String> files = <String, String>{};
  final List<String> deletedUris = <String>[];
  bool sawCreateSubfolders = false;
  String? failOnRelativePath;

  @override
  Future<List<int>> readBytes(String documentUri) async {
    return utf8.encode(files[documentUri] ?? '');
  }

  @override
  Future<String> writeBytes({
    String? uri,
    String? treeUri,
    String? relativePath,
    required Uint8List bytes,
    bool overwrite = false,
    bool createSubfolders = false,
  }) async {
    return writeSong(
      uri: uri,
      treeUri: treeUri,
      relativePath: relativePath,
      text: utf8.decode(bytes, allowMalformed: true),
      overwrite: overwrite,
      createSubfolders: createSubfolders,
    );
  }

  @override
  Future<String> writeSong({
    String? uri,
    String? treeUri,
    String? relativePath,
    required String text,
    bool overwrite = false,
    bool createSubfolders = false,
  }) async {
    if (createSubfolders) {
      sawCreateSubfolders = true;
    }
    if (failOnRelativePath != null && relativePath == failOnRelativePath) {
      throw StateError('SAF write failed');
    }
    final targetUri = uri ?? '$treeUri/$relativePath';
    files[targetUri] = text;
    return targetUri;
  }

  @override
  Future<bool> deleteDocument(String documentUri) async {
    deletedUris.add(documentUri);
    files.remove(documentUri);
    return true;
  }
}
