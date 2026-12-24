import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/data_transfer/data/data_transfer_service.dart';
import 'package:bandmole/src/features/data_transfer/domain/bandmole_archive_codec.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_guitar_lick_repository.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_instrument_tuning_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/built_in_guitar_licks.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/circle_of_fifths.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/scale_library.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/circle_of_fifths_view.dart';
import 'package:bandmole/src/features/song_groups/data/shared_preferences_gig_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _NoopStaged implements StagedSongImport {
  @override
  Future<void> commit() async {}
  @override
  Future<void> rollback() async {}
}

class _NoopGateway implements DataTransferFileGateway {
  @override
  Future<({String fileName, Uint8List bytes})?> pickArchiveBytes() async =>
      null;
  @override
  Future<List<ExportableSongEntry>> readLibrarySongs(
    String rootDirectory,
  ) async => const <ExportableSongEntry>[];
  @override
  Future<Uint8List?> readLocalSongBytes({
    required String rootDirectory,
    required String relativePath,
  }) async => null;
  @override
  Future<String?> saveArchiveBytes({
    required String suggestedFileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) async => suggestedFileName;
  @override
  Future<StagedSongImport> stageSongWrites({
    required String rootDirectory,
    required List<ExportableSongEntry> songsToWrite,
  }) async => _NoopStaged();
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 6 ScaleLibrary', () {
    test('spells diatonic, modal, and synthetic scales enharmonically with accurate chords', () {
      expect(ScaleLibrary.allScales.length, greaterThanOrEqualTo(28));
      expect(
        ScaleLibrary.allScales.map((s) => s.family).toSet(),
        ScaleFamily.values.toSet(),
      );

      final dMajor = ScaleLibrary.build(
        rootPitchClass: 2,
        scale: ScaleLibrary.byId('major'),
      );
      expect(dMajor.notes, ['D', 'E', 'F#', 'G', 'A', 'B', 'C#']);
      expect(
        dMajor.diatonicChords.map((c) => c.triadSymbol).toList(),
        ['D', 'Em', 'F#m', 'G', 'A', 'Bm', 'C#dim'],
      );
      expect(
        dMajor.diatonicChords.map((c) => c.seventhSymbol).toList(),
        ['Dmaj7', 'Em7', 'F#m7', 'Gmaj7', 'A7', 'Bm7', 'C#m7b5'],
      );
      expect(dMajor.relativeParentSummary, 'D Major');

      final fSharpMaj = ScaleLibrary.build(
        rootPitchClass: 6,
        scale: ScaleLibrary.byId('major'),
        preferFlats: false,
      );
      expect(fSharpMaj.notes, ['F#', 'G#', 'A#', 'B', 'C#', 'D#', 'E#']);

      final gbMaj = ScaleLibrary.build(
        rootPitchClass: 6,
        scale: ScaleLibrary.byId('major'),
        preferFlats: true,
      );
      expect(gbMaj.notes, ['Gb', 'Ab', 'Bb', 'Cb', 'Db', 'Eb', 'F']);

      final dDorian = ScaleLibrary.build(
        rootPitchClass: 2,
        scale: ScaleLibrary.byId('dorian'),
      );
      expect(dDorian.notes, ['D', 'E', 'F', 'G', 'A', 'B', 'C']);
      expect(dDorian.relativeParentSummary, 'C Major');

      final aHarmonic = ScaleLibrary.build(
        rootPitchClass: 9,
        scale: ScaleLibrary.byId('harmonic_minor'),
      );
      expect(aHarmonic.notes, ['A', 'B', 'C', 'D', 'E', 'F', 'G#']);
      expect(aHarmonic.diatonicChords[2].triadSymbol, 'Caug');
      expect(aHarmonic.diatonicChords[4].seventhSymbol, 'E7');

      final phrygDom = ScaleLibrary.build(
        rootPitchClass: 4,
        scale: ScaleLibrary.byId('phrygian_dominant'),
      );
      expect(phrygDom.relativeParentSummary, contains('Harmonic Minor'));

      // Non-heptatonic scales discover playable chords cleanly.
      for (final id in const [
        'minor_pentatonic',
        'minor_blues',
        'whole_tone',
        'diminished_wh',
        'diminished_hw',
        'augmented',
        'double_harmonic_major',
        'hungarian_minor',
        'neapolitan_major',
        'neapolitan_minor',
        'enigmatic',
        'prometheus',
        'hirajoshi',
        'in_sen',
      ]) {
        final inst = ScaleLibrary.build(
          rootPitchClass: 0,
          scale: ScaleLibrary.byId(id),
        );
        expect(inst.notes.length, inst.definition.intervals.length, reason: id);
        expect(inst.keyboardKeys, isNotEmpty, reason: id);
        expect(inst.degreeForPitchClass(inst.rootPitchClass), '1', reason: id);
        expect(inst.noteForPitchClass(inst.rootPitchClass), inst.rootName);
      }

      // Search by name, alias, family, and mood
      expect(ScaleLibrary.search('byzantine').single.id, 'double_harmonic_major');
      expect(ScaleLibrary.search('super locrian').single.id, 'altered');
      expect(
        ScaleLibrary.search('', family: ScaleFamily.modes),
        isNotEmpty,
      );
      expect(ScaleLibrary.byId('unknown_id').id, 'major');
    });

    test('computes fretboard positions across all instruments, tunings, banjo capo, and boxes', () {
      final aMinorBlues = ScaleLibrary.build(
        rootPitchClass: 9,
        scale: ScaleLibrary.byId('minor_blues'),
      );

      for (final instrument in ChordInstrument.values) {
        if (instrument.isKeyboard) continue;
        final tuning = BuiltInInstrumentCatalog.defaultTuningFor(instrument);
        final fullNotes = ScaleLibrary.fretboardNotes(
          instance: aMinorBlues,
          tuning: tuning,
        );
        expect(fullNotes, isNotEmpty, reason: instrument.id);
        expect(fullNotes.any((n) => n.isRoot), isTrue, reason: instrument.id);
        expect(
          fullNotes.any((n) => n.isCharacteristic),
          isTrue,
          reason: instrument.id,
        );

        if (instrument == ChordInstrument.banjo5) {
          // 5-string banjo short drone string never plots frets 1..5
          expect(
            fullNotes.where((n) => n.stringIndex == 0 && n.fret >= 1 && n.fret <= 5),
            isEmpty,
          );
          // TD-33: Banjo open 5th drone (G, pitch class 7) sits physically at
          // fret 5, so Box 1 (0..4) excludes it while Box 2 (3..7) includes it.
          final gMajor = ScaleLibrary.build(
            rootPitchClass: 7,
            scale: ScaleLibrary.byId('major'),
          );
          final box1Banjo = ScaleLibrary.fretboardNotes(
            instance: gMajor,
            tuning: tuning,
            box: ScalePositionBox.box1,
          );
          final box2Banjo = ScaleLibrary.fretboardNotes(
            instance: gMajor,
            tuning: tuning,
            box: ScalePositionBox.box2,
          );
          expect(
            box1Banjo.where((n) => n.stringIndex == 0 && n.fret == 0),
            isEmpty,
          );
          expect(
            box2Banjo.where((n) => n.stringIndex == 0 && n.fret == 0),
            hasLength(1),
          );
        }
      }

      // TD-38: Canonical Circle-of-Fifths parent major key spelling
      // (C Dorian's parent is Bb Major, never A# Major).
      final cDorian = ScaleLibrary.build(
        rootPitchClass: 0,
        scale: ScaleLibrary.byId('dorian'),
        preferFlats: false,
      );
      expect(cDorian.relativeParentSummary, 'Bb Major');

      final guitar = BuiltInInstrumentCatalog.defaultTuningFor(
        ChordInstrument.guitar,
      );
      for (final box in ScalePositionBox.values) {
        final boxNotes = ScaleLibrary.fretboardNotes(
          instance: aMinorBlues,
          tuning: guitar,
          box: box,
        );
        expect(boxNotes, isNotEmpty, reason: box.id);
        for (final note in boxNotes) {
          expect(note.fret, inInclusiveRange(box.minFret, box.maxFret));
        }
      }
    });
  });

  group('Phase 6 CircleOfFifths', () {
    test('computes all 12 sectors, signatures, diatonic chords, modulations, progressions, song key sync, and polar hit-testing', () {
      expect(CircleOfFifths.sectors, hasLength(12));

      for (var i = 0; i < 12; i++) {
        final majorDetail = CircleOfFifths.detailFor(
          sectorIndex: i,
          isMinor: false,
        );
        expect(majorDetail.diatonicChords, hasLength(7));
        expect(majorDetail.progressions, hasLength(4));
        expect(majorDetail.relatedKeys, hasLength(4));

        final minorDetail = CircleOfFifths.detailFor(
          sectorIndex: i,
          isMinor: true,
        );
        expect(minorDetail.diatonicChords, hasLength(7));
        expect(minorDetail.progressions, hasLength(4));
        expect(minorDetail.relatedKeys, hasLength(4));
      }

      // Specific key signature spot checks
      expect(CircleOfFifths.sectors[0].signatureSummary, '0 sharps / 0 flats');
      expect(CircleOfFifths.sectors[3].accidentals, ['F#', 'C#', 'G#']);
      expect(CircleOfFifths.sectors[10].accidentals, ['Bb', 'Eb']);

      // Song key resolution including transposition & enharmonics (TD-34)
      expect(CircleOfFifths.resolveSongKey('G'), (
        sectorIndex: 1,
        isMinor: false,
        useEnharmonic: false,
      ));
      expect(
        CircleOfFifths.resolveSongKey('G', transposeSemitones: 2),
        (sectorIndex: 3, isMinor: false, useEnharmonic: false),
      );
      expect(
        CircleOfFifths.resolveSongKey('C', transposeSemitones: 2),
        (sectorIndex: 2, isMinor: false, useEnharmonic: false),
      );
      expect(
        CircleOfFifths.resolveSongKey('A minor'),
        (sectorIndex: 0, isMinor: true, useEnharmonic: false),
      );
      expect(
        CircleOfFifths.resolveSongKey('F#m'),
        (sectorIndex: 3, isMinor: true, useEnharmonic: false),
      );
      expect(
        CircleOfFifths.resolveSongKey('Gb'),
        (sectorIndex: 6, isMinor: false, useEnharmonic: true),
      );
      expect(
        CircleOfFifths.resolveSongKey('C#'),
        (sectorIndex: 7, isMinor: false, useEnharmonic: true),
      );
      expect(
        CircleOfFifths.resolveSongKey('Ebm'),
        (sectorIndex: 6, isMinor: true, useEnharmonic: true),
      );
      final gbDetail = CircleOfFifths.detailFor(
        sectorIndex: 6,
        isMinor: false,
        useEnharmonic: true,
      );
      expect(gbDetail.primaryKeyLabel, 'Gb');
      expect(gbDetail.flats, 6);
      expect(gbDetail.sharps, 0);
      expect(gbDetail.accidentals, ['Bb', 'Eb', 'Ab', 'Db', 'Gb', 'Cb']);

      final cSharpDetail = CircleOfFifths.detailFor(
        sectorIndex: 7,
        isMinor: false,
        useEnharmonic: true,
      );
      expect(cSharpDetail.primaryKeyLabel, 'C#');
      expect(cSharpDetail.sharps, 7);
      expect(cSharpDetail.flats, 0);

      expect(CircleOfFifths.resolveSongKey(null), isNull);
      expect(CircleOfFifths.resolveSongKey('invalid'), isNull);

      // Polar hit-testing on 200x200 wheel (center = (100, 100))
      expect(
        CircleOfFifthsPainter.hitTestSector(const Offset(100, 100), 200),
        isNull,
      );
      expect(
        CircleOfFifthsPainter.hitTestSector(const Offset(100, 20), 200),
        (sectorIndex: 0, isMinor: false),
      );
      expect(
        CircleOfFifthsPainter.hitTestSector(const Offset(100, 55), 200),
        (sectorIndex: 0, isMinor: true),
      );
      expect(
        CircleOfFifthsPainter.hitTestSector(const Offset(180, 100), 200),
        (sectorIndex: 3, isMinor: false),
      );
      expect(
        CircleOfFifthsPainter.hitTestSector(const Offset(100, 180), 200),
        (sectorIndex: 6, isMinor: false),
      );
      expect(
        CircleOfFifthsPainter.hitTestSector(const Offset(20, 100), 200),
        (sectorIndex: 9, isMinor: false),
      );
    });
  });

  group('Phase 6 GuitarLicks, BandMoleDatabase v4 & Backup v4', () {
    test('catalog has >=40 licks across all styles, round-trips compact TAB & JSON, and transposes cleanly', () {
      expect(BuiltInGuitarLicks.all.length, greaterThanOrEqualTo(40));
      expect(
        BuiltInGuitarLicks.all.map((l) => l.style).toSet(),
        LickStyle.values.toSet(),
      );
      expect(
        BuiltInGuitarLicks.all.map((l) => l.difficulty).toSet(),
        LickDifficulty.values.toSet(),
      );

      for (final lick in BuiltInGuitarLicks.all) {
        expect(ScaleLibrary.byId(lick.scaleId).id, lick.scaleId);
        final compact = lick.toCompactNotation();
        final reparsed = GuitarLick.parseCompactNotation(compact);
        expect(reparsed, lick.events, reason: lick.id);

        final tab = lick.renderAsciiTab();
        expect(tab.split('\n'), hasLength(6));
        final chordPro = lick.toChordProTabBlock(transposeSemitones: 2);
        expect(chordPro, contains('{start_of_tab}'));
        expect(chordPro, contains('{end_of_tab}'));

        final roundTrip = GuitarLick.fromJson(lick.toJson());
        expect(roundTrip, lick);
      }

      final blues = BuiltInGuitarLicks.all.firstWhere(
        (l) => l.id == 'blues_e_turnaround',
      );
      expect(blues.transposedKey(2), 'F#');
      expect(blues.transposedChordContext(2), contains('F#7'));
      // Open-string lick shifted down -2 wraps up +10 onto playable frets >= 0
      expect(blues.effectiveFretShift(-2), 10);
      expect(GuitarLick.parseCompactNotation(''), isNull);
      expect(GuitarLick.parseCompactNotation('9:5'), isNull);
      expect(GuitarLick.parseCompactNotation('1:99'), isNull);
    });

    test('BandMoleDatabase upgrades v3 -> v4 cleanly, seeds licks, and persists custom licks & favorites', () async {
      final dir = await Directory.systemTemp.createTemp('bandmole_db_v4');
      addTearDown(() => dir.deleteSync(recursive: true));
      final dbPath = '${dir.path}${Platform.pathSeparator}bandmole.db';

      // Create an authentic v3 database first.
      final v3 = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: (db, _) async {
            await db.execute(
              'CREATE TABLE custom_directives (name TEXT PRIMARY KEY NOT NULL)',
            );
            await db.insert('custom_directives', {'name': 'x_v3_keep'});
          },
        ),
      );
      await v3.close();

      // Reopen via BandMoleDatabase v4 -> migrates losslessly & seeds 42 licks.
      final unified = BandMoleDatabase(
        databaseFactory: databaseFactoryFfi,
        databasePath: () async => dbPath,
      );
      addTearDown(unified.close);

      final db = await unified.database;
      final directives = await db.query('custom_directives');
      expect(directives.single['name'], 'x_v3_keep');

      final repo = SqliteGuitarLickRepository.shared(
        openDatabase: () => unified.database,
      );
      final allLicks = await repo.loadLicks();
      expect(allLicks.length, BuiltInGuitarLicks.all.length);

      final custom = GuitarLick(
        id: 'custom_test_lick',
        title: 'My Stage Lick',
        style: LickStyle.blues,
        difficulty: LickDifficulty.intermediate,
        defaultKey: 'A',
        tempoBpm: 105,
        scaleId: 'minor_blues',
        chordContext: 'A7 - D7',
        description: 'Custom test phrase',
        events: GuitarLick.parseCompactNotation('4:5h 4:7 3:5 2:8b')!,
        isCustom: true,
      );
      await repo.saveCustomLick(custom);
      expect(await repo.loadLicks(customOnly: true), [custom]);

      await repo.toggleFavoriteLick(custom.id);
      expect(await repo.loadFavoriteLickIds(), contains(custom.id));
      await repo.toggleFavoriteLick(custom.id);
      expect(await repo.loadFavoriteLickIds(), isNot(contains(custom.id)));

      await repo.toggleFavoriteLick(custom.id);
      await repo.deleteCustomLick(custom.id);
      expect(await repo.loadLicks(customOnly: true), isEmpty);
      expect(await repo.loadFavoriteLickIds(), isNot(contains(custom.id)));
    });

    test('SharedPreferencesGuitarLickRepository CRUD & Backup Archive v4 round-trip custom licks with rollback', () async {
      final spRepo = SharedPreferencesGuitarLickRepository();
      final custom = GuitarLick(
        id: 'custom_backup_lick',
        title: 'Portable Funk Riff',
        style: LickStyle.funk,
        difficulty: LickDifficulty.beginner,
        defaultKey: 'E',
        tempoBpm: 112,
        scaleId: 'dorian',
        chordContext: 'E9',
        description: 'Pocket groove',
        events: GuitarLick.parseCompactNotation('3:7+2:7 3:5+2:5')!,
        isCustom: true,
      );
      await spRepo.saveCustomLick(custom);
      expect(await spRepo.loadLicks(customOnly: true), [custom]);
      expect(
        (await spRepo.loadLicks()).length,
        BuiltInGuitarLicks.all.length + 1,
      );
      await spRepo.toggleFavoriteLick(custom.id);
      expect(await spRepo.loadFavoriteLickIds(), {custom.id});

      // Codec round-trip + v3 -> v4 migration + malformed custom_licks rejection
      final codec = BandMoleArchiveCodec();
      final bundle = DataTransferBundle(
        manifest: DataTransferManifest(
          createdAt: DateTime.utc(2026, 12, 23),
          entityTypes: const [DataTransferCategory.customLicks],
        ),
        customLicks: [custom],
      );
      final decoded = codec.decode(codec.encode(bundle));
      expect(
        decoded.manifest.schemaVersion,
        DataTransferManifest.currentSchemaVersion,
      );
      expect(decoded.customLicks, [custom]);

      Uint8List zipFiles(Map<String, String> files) {
        final archive = Archive();
        for (final entry in files.entries) {
          final bytes = utf8.encode(entry.value);
          archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
        }
        return Uint8List.fromList(ZipEncoder().encode(archive));
      }

      final v3Bytes = zipFiles({
        'manifest.json':
            '{"format":"bandmole-backup","schemaVersion":3,"createdAt":"2026-12-21T00:00:00Z","entityTypes":["settings"]}',
        'data/settings.json': '{"song_charts_selected_instrument":"guitar"}',
      });
      final migrated = codec.decode(v3Bytes);
      expect(
        migrated.manifest.schemaVersion,
        DataTransferManifest.currentSchemaVersion,
      );
      expect(migrated.customLicks, isEmpty);

      for (final badPayload in const [
        '{}',
        '[42]',
        '[{"id":"","title":"Bad","events":[{"step":0,"string":0,"fret":0}],"tempoBpm":100}]',
        '[{"id":"x","title":"No Events","events":[],"tempoBpm":100}]',
      ]) {
        final badZip = zipFiles({
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":4,"createdAt":"2026-12-23T00:00:00Z","entityTypes":["customLicks"]}',
          'data/custom_licks.json': badPayload,
        });
        expect(
          () => codec.decode(badZip),
          throwsA(
            isA<ArchiveValidationException>().having(
              (e) => e.code,
              'code',
              ArchiveValidationErrorCode.invalidJsonSchema,
            ),
          ),
        );
      }

      // DataTransferService export/import/conflict/rollback on fallback repo
      final spSettings = SharedPreferencesAppSettingsRepository();
      final spService = DataTransferService(
        gigRepository: SharedPreferencesGigRepository(spSettings),
        favoritesRepository: SharedPreferencesChordChartFavoritesRepository(),
        tuningRepository: SharedPreferencesInstrumentTuningRepository(),
        lickRepository: spRepo,
        chordProPreferencesRepository:
            SharedPreferencesChordProPreferencesRepository(),
        appSettingsRepository: spSettings,
        fileGateway: _NoopGateway(),
      );

      final snap = await spService.loadExportSnapshot();
      expect(snap.customLicks, [custom]);
      final zipBytes = spService.encodeSelectedBundle(snap, snap.selectAll());
      final inspected = spService.inspectArchiveBytes(zipBytes);

      // Identical lick skipped silently
      final same = await spService.executeImport(
        bundle: inspected,
        selection: inspected.selectAll(),
        resolveConflict: (_) async => ConflictDecision.overwrite,
      );
      expect(same.skippedCount, greaterThanOrEqualTo(1));

      // Conflict Skip / Cancel / Overwrite / Rollback
      final modified = custom.copyWith(title: 'Portable Funk Riff v2');
      final modBundle = DataTransferBundle(
        manifest: inspected.manifest,
        customLicks: [modified],
      );
      expect(
        (await spService.executeImport(
          bundle: modBundle,
          selection: modBundle.selectAll(),
          resolveConflict: (_) async => ConflictDecision.cancel,
        )).cancelled,
        isTrue,
      );
      expect(
        (await spService.executeImport(
          bundle: modBundle,
          selection: modBundle.selectAll(),
          resolveConflict: (_) async => ConflictDecision.skip,
        )).skippedCount,
        1,
      );
      await expectLater(
        () => spService.executeImport(
          bundle: modBundle,
          selection: modBundle.selectAll(),
          resolveConflict: (_) async => ConflictDecision.overwrite,
          onBeforeCommit: () async => throw StateError('boom'),
        ),
        throwsStateError,
      );
      expect(
        (await spRepo.loadLicks(customOnly: true)).single.title,
        'Portable Funk Riff',
      );
      await spService.executeImport(
        bundle: modBundle,
        selection: modBundle.selectAll(),
        resolveConflict: (_) async => ConflictDecision.overwrite,
      );
      expect(
        (await spRepo.loadLicks(customOnly: true)).single.title,
        'Portable Funk Riff v2',
      );

      // Delete custom lick cleans up favorite too
      await spRepo.deleteCustomLick(custom.id);
      expect(await spRepo.loadLicks(customOnly: true), isEmpty);
      expect(await spRepo.loadFavoriteLickIds(), isEmpty);
    });

    test('TD-32 & TD-36: transposes sharp/extended/polychord contexts, handles sparse steps, and strictly validates Backup v4 custom_licks.json', () {
      const sharpLick = GuitarLick(
        id: 'td32_test',
        title: 'Sharp & Extended Context',
        style: LickStyle.jazz,
        difficulty: LickDifficulty.advanced,
        defaultKey: 'F#',
        tempoBpm: 120,
        scaleId: 'major',
        chordContext: 'D - F# - D/F# - C# - C6/9 - F6add9 - D|C - Am7-D7',
        description: 'Tests sharp-ending and extended chords.',
        events: <LickTabEvent>[
          LickTabEvent(step: 0, stringIndex: 0, fret: 2),
          LickTabEvent(step: 100000, stringIndex: 5, fret: 2, technique: 'h'),
        ],
      );
      final transposed = sharpLick.transposedChordContext(2);
      expect(transposed, contains('E - G#'));
      expect(transposed, contains('E/G#'));
      expect(transposed, contains('D#'));
      expect(transposed, contains('D6/9'));
      expect(transposed, contains('G6add9'));
      expect(transposed, contains('E|D'));
      expect(transposed, contains('Bm7-E7'));

      // Sparse step index renders cleanly without stalling
      final tab = sharpLick.renderAsciiTab();
      expect(tab.split('\n'), hasLength(6));
      expect(tab, contains('2h'));

      // Backup v4 strict validation rejects malformed custom_licks.json records
      final codec = BandMoleArchiveCodec();
      Uint8List buildZipWithLicks(List<Map<String, Object?>> licks) {
        final archive = Archive();
        final manifest = jsonEncode(<String, Object?>{
          'schemaVersion': 4,
          'appVersion': '1.0.0',
          'createdAt': '2026-12-23T00:00:00Z',
          'entityTypes': <String>['customLicks'],
        });
        final licksJson = jsonEncode(licks);
        archive.addFile(
          ArchiveFile('manifest.json', manifest.length, utf8.encode(manifest)),
        );
        archive.addFile(
          ArchiveFile(
            'data/custom_licks.json',
            licksJson.length,
            utf8.encode(licksJson),
          ),
        );
        return Uint8List.fromList(ZipEncoder().encode(archive));
      }

      Map<String, Object?> validLickJson({
        int tempoBpm = 120,
        List<Map<String, Object?>>? events,
      }) => <String, Object?>{
        'id': 'custom_1',
        'title': 'Valid',
        'style': 'rock',
        'difficulty': 'beginner',
        'defaultKey': 'A',
        'tempoBpm': tempoBpm,
        'scaleId': 'minor_pentatonic',
        'chordContext': 'A5',
        'description': '',
        'events':
            events ??
            <Map<String, Object?>>[
              <String, Object?>{'step': 0, 'string': 3, 'fret': 5},
            ],
      };

      // Rejects out-of-range tempo (> 300 or < 30)
      expect(
        () => codec.decode(
          buildZipWithLicks([validLickJson(tempoBpm: 999)]),
        ),
        throwsA(isA<ArchiveValidationException>()),
      );
      expect(
        () => codec.decode(
          buildZipWithLicks([validLickJson(tempoBpm: 10)]),
        ),
        throwsA(isA<ArchiveValidationException>()),
      );
      // Rejects invalid technique marker
      expect(
        () => codec.decode(
          buildZipWithLicks([
            validLickJson(
              events: [
                {'step': 0, 'string': 3, 'fret': 5, 'tech': 'bad'},
              ],
            ),
          ]),
        ),
        throwsA(isA<ArchiveValidationException>()),
      );
      // Rejects out-of-range stringIndex / fret / step
      expect(
        () => codec.decode(
          buildZipWithLicks([
            validLickJson(
              events: [
                {'step': 0, 'string': 9, 'fret': 5},
              ],
            ),
          ]),
        ),
        throwsA(isA<ArchiveValidationException>()),
      );
      expect(
        () => codec.decode(
          buildZipWithLicks([
            validLickJson(
              events: [
                {'step': 0, 'string': 2, 'fret': 40},
              ],
            ),
          ]),
        ),
        throwsA(isA<ArchiveValidationException>()),
      );
      expect(
        () => codec.decode(
          buildZipWithLicks([
            validLickJson(
              events: [
                {'step': 999, 'string': 2, 'fret': 5},
              ],
            ),
          ]),
        ),
        throwsA(isA<ArchiveValidationException>()),
      );
    });
  });
}
