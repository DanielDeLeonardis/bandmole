import 'dart:convert';
import 'dart:io';

import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_instrument_tuning_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/built_in_chord_library.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('SqliteInstrumentTuningRepository persists custom tunings CRUD across reopen', () async {
    final dir = await Directory.systemTemp.createTemp('bandmole_tunings_repo');
    addTearDown(() => dir.deleteSync(recursive: true));
    final dbPath = '${dir.path}${Platform.pathSeparator}bandmole.db';

    var db = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => dbPath,
    );
    var repo = SqliteInstrumentTuningRepository.shared(
      openDatabase: () => db.database,
    );

    expect(await repo.loadCustomTunings(), isEmpty);

    const openB = InstrumentTuning(
      id: 'custom_guitar_open_b',
      instrumentId: 'guitar',
      name: 'Open B',
      openStringMidi: <int>[35, 42, 47, 54, 59, 63],
      openStringNames: <String>['B', 'F#', 'B', 'F#', 'B', 'D#'],
      isCustom: true,
    );
    const customBanjo = InstrumentTuning(
      id: 'custom_banjo_c',
      instrumentId: 'banjo5',
      name: 'Custom C',
      openStringMidi: <int>[67, 48, 55, 60, 62],
      openStringNames: <String>['g', 'C', 'G', 'C', 'D'],
      isReentrant: true,
      isCustom: true,
      shortStringCapo: 5,
    );

    await repo.saveCustomTuning(openB);
    await repo.saveCustomTuning(customBanjo);

    final all = await repo.loadCustomTunings();
    expect(all.length, 2);
    final guitarOnly = await repo.loadCustomTunings(instrumentId: 'guitar');
    expect(guitarOnly.single, openB);

    // Reopen DB from disk to verify persistence.
    await db.close();
    db = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => dbPath,
    );
    addTearDown(db.close);
    repo = SqliteInstrumentTuningRepository.shared(
      openDatabase: () => db.database,
    );

    final reloadedBanjo = await repo.loadCustomTunings(instrumentId: 'banjo5');
    expect(reloadedBanjo.single, customBanjo);

    // Built-in tuning row is protected from deleteCustomTuning.
    await repo.deleteCustomTuning('guitar_standard');
    expect(await db.loadInstrumentTunings('guitar'), isNotEmpty);

    // Custom tuning deletes cleanly.
    await repo.deleteCustomTuning(openB.id);
    expect(await repo.loadCustomTunings(instrumentId: 'guitar'), isEmpty);
  });

  test('SharedPreferencesInstrumentTuningRepository persists, filters, skips corrupt entries, and deletes', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      SharedPreferencesInstrumentTuningRepository.storageKey,
      const <String>['{not valid json'],
    );
    final repo = SharedPreferencesInstrumentTuningRepository(
      preferences: prefs,
    );
    expect(await repo.loadCustomTunings(), isEmpty);

    const tuning = InstrumentTuning(
      id: 'custom_sp_1',
      instrumentId: 'mandolin',
      name: 'Calico',
      openStringMidi: <int>[57, 64, 69, 73],
      openStringNames: <String>['A', 'E', 'A', 'C#'],
      maxFret: 12,
      maxSpan: 5,
      isCustom: true,
    );
    await repo.saveCustomTuning(tuning);
    expect(await repo.loadCustomTunings(), [tuning]);
    expect(await repo.loadCustomTunings(instrumentId: 'mandolin'), [tuning]);
    expect(await repo.loadCustomTunings(instrumentId: 'guitar'), isEmpty);

    await repo.deleteCustomTuning(tuning.id);
    expect(await repo.loadCustomTunings(), isEmpty);
  });

  test('BandMoleDatabase migrates schema v2 -> v3 losslessly preserving existing favorites and seeding all 12 instruments', () async {
    final dir = await Directory.systemTemp.createTemp('bandmole_v2_to_v3');
    addTearDown(() => dir.deleteSync(recursive: true));
    final dbPath = '${dir.path}${Platform.pathSeparator}bandmole.db';

    final sampleGuitarG = const BuiltInChordLibrary()
        .lookup(ParsedChord.tryParse('G')!, ChordInstrument.guitar)
        .first;
    final legacyChartJson = Map<String, Object?>.from(sampleGuitarG.toJson())
      ..remove('tuningId')
      ..remove('stringNames');

    // Create an authentic v2 database without tuning_id / is_reentrant / is_custom / short_string_capo.
    final v2Db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE favorite_chord_charts (
              instrument TEXT NOT NULL,
              normalized_chord_name TEXT NOT NULL,
              chart_id TEXT NOT NULL,
              chord_name TEXT NOT NULL,
              chart_json TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              PRIMARY KEY (instrument, normalized_chord_name, chart_id)
            )
          ''');
          await db.execute('''
            CREATE TABLE instrument_tunings (
              id TEXT PRIMARY KEY NOT NULL,
              instrument_id TEXT NOT NULL,
              name TEXT NOT NULL,
              open_string_midi_json TEXT NOT NULL,
              open_string_names_json TEXT NOT NULL,
              max_fret INTEGER NOT NULL,
              max_span INTEGER NOT NULL,
              is_default INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.insert('instrument_tunings', <String, Object?>{
            'id': 'ukulele_standard',
            'instrument_id': 'ukulele',
            'name': 'Standard (High G)',
            'open_string_midi_json': '[67,60,64,69]',
            'open_string_names_json': '["G","C","E","A"]',
            'max_fret': 12,
            'max_span': 4,
            'is_default': 1,
          });
          await db.insert('favorite_chord_charts', <String, Object?>{
            'instrument': 'guitar',
            'normalized_chord_name': sampleGuitarG.normalizedChordName,
            'chart_id': sampleGuitarG.id,
            'chord_name': sampleGuitarG.chordName,
            'chart_json': jsonEncode(legacyChartJson),
            'created_at': 123456,
          });
        },
      ),
    );
    await v2Db.close();

    // Reopen through BandMoleDatabase (v3).
    final v3 = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => dbPath,
    );
    addTearDown(v3.close);

    final db = await v3.database;
    final favRows = await db.query('favorite_chord_charts');
    expect(favRows, hasLength(1));
    expect(favRows.single['tuning_id'], 'standard');

    final favRepo = SqliteChordChartFavoritesRepository.shared(
      openDatabase: () => v3.database,
    );
    final loadedFavs = await favRepo.loadFavorites(
      instrument: ChordInstrument.guitar,
    );
    expect(loadedFavs.single.id, sampleGuitarG.id);
    expect(loadedFavs.single.tuningId, InstrumentTuning.standardId);

    final ukeTunings = await v3.loadInstrumentTunings('ukulele');
    expect(ukeTunings.length, 3);
    expect(ukeTunings.first['is_reentrant'], 1);

    final banjoTunings = await v3.loadInstrumentTunings('banjo5');
    expect(banjoTunings.length, 4);
    expect(banjoTunings.first['short_string_capo'], 5);
  });

  test('standalone SqliteChordChartFavoritesRepository upgrades v1 -> v2 cleanly', () async {
    final dir = await Directory.systemTemp.createTemp('bandmole_fav_v1_v2');
    addTearDown(() => dir.deleteSync(recursive: true));
    final dbPath = '${dir.path}${Platform.pathSeparator}favs.db';

    final v1 = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE favorite_chord_charts (
              instrument TEXT NOT NULL,
              normalized_chord_name TEXT NOT NULL,
              chart_id TEXT NOT NULL,
              chord_name TEXT NOT NULL,
              chart_json TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              PRIMARY KEY (instrument, normalized_chord_name, chart_id)
            )
          ''');
        },
      ),
    );
    await v1.close();

    final repo = SqliteChordChartFavoritesRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => dbPath,
    );
    addTearDown(repo.close);

    final chart = const BuiltInChordLibrary()
        .lookup(
          ParsedChord.tryParse('D')!,
          ChordInstrument.guitar,
          tuning: BuiltInInstrumentCatalog.findTuning(
            ChordInstrument.guitar,
            'drop_d',
          ),
        )
        .first;
    await repo.saveFavorite(chart);
    final loaded = await repo.loadFavorites(instrument: ChordInstrument.guitar);
    expect(loaded.single.tuningId, 'drop_d');
  });
}
