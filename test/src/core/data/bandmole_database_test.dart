import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/core/widgets/fretboard_diagram_painter.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_preferences_provider.dart';
import 'package:bandmole/src/features/metadata/data/sqlite_metadata_cache_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/built_in_chord_library.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_groups/data/sqlite_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('BandMoleDatabase seeds lookup tables, migrates legacy split DBs, and backs all shared repositories', () async {
    SharedPreferences.setMockInitialValues({});
    final dir = await Directory.systemTemp.createTemp('bandmole_unified_db');
    addTearDown(() => dir.delete(recursive: true));
    final sep = Platform.pathSeparator;

    // Seed legacy split DB files before opening unified bandmole.db.
    final legacyEditor = SqliteChordProPreferencesRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => '${dir.path}${sep}bandmole_editor.db',
    );
    addTearDown(legacyEditor.close);
    await legacyEditor.addGlobalCustomDirective('x_legacy_dir');
    await legacyEditor.close();

    final legacyCharts = SqliteChordChartFavoritesRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => '${dir.path}${sep}bandmole_charts.db',
    );
    addTearDown(legacyCharts.close);
    final sampleChart = const BuiltInChordLibrary()
        .lookup(ParsedChord.tryParse('C')!, ChordInstrument.guitar)
        .first;
    await legacyCharts.saveFavorite(sampleChart);
    await legacyCharts.close();

    final legacyMeta = SqliteMetadataCacheRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => '${dir.path}${sep}bandmole_metadata_cache.db',
    );
    addTearDown(legacyMeta.close);
    await legacyMeta.put(
      't=legacy|a=|r=',
      const [
        MetadataCandidate(
          recordingId: 'rec-legacy',
          score: 90,
          metadata: SongMetadata(title: 'Legacy Song'),
        ),
      ],
      cachedAt: DateTime(2026, 4, 1),
    );
    await legacyMeta.close();

    // Open unified BandMoleDatabase.
    final unified = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => '${dir.path}${sep}bandmole.db',
    );
    addTearDown(unified.close);

    final tokens = await unified.loadIgnoredFilenameTokens();
    expect(tokens, contains('acoustic'));
    final starters = await unified.loadStarterChords('guitar');
    expect(starters, BandMoleDatabase.defaultStarterChords);
    final tunings = await unified.loadInstrumentTunings('ukulele');
    expect(tunings.length, 3);
    expect(tunings.first['name'], 'Standard (High G)');
    expect(tunings.first['open_string_midi'], [67, 60, 64, 69]);
    expect(tunings.first['is_reentrant'], 1);

    // Verify all 4 shared repositories read migrated data & persist new data into the same bandmole.db.
    final settings = SqliteAppSettingsRepository(
      openDatabase: () => unified.database,
    );
    final editorRepo = SqliteChordProPreferencesRepository.shared(
      openDatabase: () => unified.database,
      settingsRepository: settings,
    );
    expect(await editorRepo.loadGlobalCustomDirectives(), ['x_legacy_dir']);
    expect(await editorRepo.loadChordPalette(), contains('Am'));
    await editorRepo.addChordToPalette('Ebmaj7');
    expect(await editorRepo.loadChordPalette(), contains('Ebmaj7'));
    await editorRepo.setHintDismissed(true);
    expect(await editorRepo.isHintDismissed(), isTrue);

    final chartsRepo = SqliteChordChartFavoritesRepository.shared(
      openDatabase: () => unified.database,
    );
    final favs = await chartsRepo.loadFavorites(
      instrument: ChordInstrument.guitar,
    );
    expect(favs.map((f) => f.id), [sampleChart.id]);

    final metaRepo = SqliteMetadataCacheRepository.shared(
      openDatabase: () => unified.database,
    );
    final cached = await metaRepo.get('t=legacy|a=|r=');
    expect(cached?.candidates.single.metadata.title, 'Legacy Song');

    final gigRepo = SqliteGigRepository.shared(
      openDatabase: () => unified.database,
    );
    await gigRepo.saveGig(
      Gig(
        id: 'g1',
        title: 'Unified Gig',
        sets: [SongSet(id: 's1', title: 'Set 1')],
      ),
    );
    expect((await gigRepo.loadGigs()).single.title, 'Unified Gig');
  });

  test('SqliteAppSettingsRepository migrates legacy SharedPreferences and falls back on DB error', () async {
    SharedPreferences.setMockInitialValues({
      'legacy_str': 'hello',
      'legacy_bool': true,
      'legacy_int': 42,
      'legacy_double': 22.5,
      'legacy_list': ['a', 'b'],
    });
    final dir = await Directory.systemTemp.createTemp('bandmole_settings_db');
    addTearDown(() => dir.delete(recursive: true));

    final db = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async =>
          '${dir.path}${Platform.pathSeparator}bandmole.db',
    );
    addTearDown(db.close);

    final settings = SqliteAppSettingsRepository(
      openDatabase: () => db.database,
    );
    expect(await settings.getString('legacy_str'), 'hello');
    expect(await settings.getBool('legacy_bool'), isTrue);
    expect(await settings.getInt('legacy_int'), 42);
    expect(await settings.getDouble('legacy_double'), 22.5);
    expect(await settings.getStringList('legacy_list'), ['a', 'b']);

    await settings.setString('k1', 'v1');
    await settings.setBool('k2', false);
    await settings.setInt('k3', 7);
    await settings.setDouble('k4', 19.0);
    await settings.setStringList('k5', ['x', 'y']);
    expect(await settings.getString('k1'), 'v1');
    expect(await settings.getBool('k2'), isFalse);
    expect(await settings.getInt('k3'), 7);
    expect(await settings.getDouble('k4'), 19.0);
    expect(await settings.getStringList('k5'), ['x', 'y']);
    await settings.remove('k1');
    expect(await settings.getString('k1'), isNull);

    // Fallback when DB fails to open uses SharedPreferences cleanly.
    final fallback = SqliteAppSettingsRepository(
      openDatabase: () async => throw StateError('no sqlite'),
    );
    await fallback.setString('fb', 'ok');
    expect(await fallback.getString('fb'), 'ok');

    // SharedPreferencesAppSettingsRepository direct coverage.
    final spRepo = SharedPreferencesAppSettingsRepository();
    await spRepo.setDouble('d', 15.0);
    await spRepo.setInt('i', 9);
    await spRepo.setBool('b', true);
    await spRepo.setStringList('l', ['one']);
    expect(await spRepo.getDouble('d'), 15.0);
    expect(await spRepo.getInt('i'), 9);
    expect(await spRepo.getBool('b'), isTrue);
    expect(await spRepo.getStringList('l'), ['one']);
    await spRepo.remove('i');
    expect(await spRepo.getInt('i'), isNull);
  });

  test('BandMoleDatabase handles schema v1->v2 upgrade, reopen idempotency, corrupt legacy DBs, and open retries', () async {
    SharedPreferences.setMockInitialValues({});
    final dir = await Directory.systemTemp.createTemp('bandmole_db_edge');
    addTearDown(() => dir.delete(recursive: true));
    final sep = Platform.pathSeparator;
    final dbPath = '${dir.path}${sep}bandmole.db';

    // Pre-create a schema v1 database missing `last_accessed_at` on metadata_lookup_cache.
    final v1Db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE metadata_lookup_cache (
              cache_key TEXT PRIMARY KEY,
              candidates_json TEXT NOT NULL,
              cached_at INTEGER NOT NULL
            )
          ''');
        },
      ),
    );
    await v1Db.close();

    // Place a corrupt legacy split DB alongside bandmole.db.
    await File(
      '${dir.path}${sep}bandmole_editor.db',
    ).writeAsString('not a valid sqlite file');

    final upgraded = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => dbPath,
    );
    addTearDown(upgraded.close);

    final rawDb = await upgraded.database;
    final cols = await rawDb.rawQuery('PRAGMA table_info(metadata_lookup_cache)');
    expect(cols.map((c) => c['name']), contains('last_accessed_at'));
    await upgraded.close();

    // Reopening hits the already-migrated early return cleanly.
    final reopened = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => dbPath,
    );
    addTearDown(reopened.close);
    expect(await reopened.loadIgnoredFilenameTokens(), contains('live'));

    // Closing an unopened database is a safe no-op.
    final unopened = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => '${dir.path}${sep}never_opened.db',
    );
    await unopened.close();

    // A transient open failure clears cached future so subsequent open succeeds,
    // and calling close() while a failing open is in-flight catches errors safely.
    var failOnce = true;
    final retryable = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async {
        if (failOnce) {
          failOnce = false;
          throw StateError('transient path error');
        }
        return '${dir.path}${sep}recovered.db';
      },
    );
    addTearDown(retryable.close);
    await expectLater(retryable.database, throwsStateError);
    final recoveredDb = await retryable.database;
    expect(recoveredDb.isOpen, isTrue);

    final failCompleter = Completer<String>();
    final failingInFlight = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () => failCompleter.future,
    );
    final openFuture = failingInFlight.database;
    final closeFuture = failingInFlight.close();
    failCompleter.completeError(StateError('aborted'));
    await expectLater(openFuture, throwsStateError);
    await closeFuture;
  });

  test('SqliteAppSettingsRepository handles malformed list JSON and all fallback setters', () async {
    SharedPreferences.setMockInitialValues({});
    final dir = await Directory.systemTemp.createTemp('bandmole_settings_edge');
    addTearDown(() => dir.delete(recursive: true));

    final db = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async =>
          '${dir.path}${Platform.pathSeparator}bandmole.db',
    );
    addTearDown(db.close);

    final rawDb = await db.database;
    await rawDb.insert('app_settings', <String, Object?>{
      'key': 'bad_list',
      'value': 'not-json',
      'updated_at': 1,
    });

    final settings = SqliteAppSettingsRepository(
      openDatabase: () => db.database,
    );
    expect(await settings.getStringList('bad_list'), isNull);

    // Fallback when SQLite open fails covers every setter.
    final fallback = SqliteAppSettingsRepository(
      openDatabase: () async => throw StateError('unavailable'),
    );
    await fallback.setBool('fb_bool', true);
    await fallback.setInt('fb_int', 12);
    await fallback.setDouble('fb_double', 16.5);
    await fallback.setStringList('fb_list', ['one', 'two']);
    expect(await fallback.getBool('fb_bool'), isTrue);
    expect(await fallback.getInt('fb_int'), 12);
    expect(await fallback.getDouble('fb_double'), 16.5);
    expect(await fallback.getStringList('fb_list'), ['one', 'two']);

    // Provider wiring with non-null BandMoleDatabase uses SQLite repositories.
    final container = ProviderContainer(
      overrides: [bandMoleDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final providerSettings = container.read(appSettingsRepositoryProvider);
    await providerSettings.setString('prov_key', 'prov_val');
    expect(await providerSettings.getString('prov_key'), 'prov_val');

    final editorPrefs = container.read(chordProPreferencesRepositoryProvider);
    await editorPrefs.addGlobalCustomDirective('x_provider_test');
    expect(
      await editorPrefs.loadGlobalCustomDirectives(),
      contains('x_provider_test'),
    );
  });

  test('FretboardDiagramPainter equality and out-of-range barre guard work cleanly', () {
    const barreA = FretboardBarreSpec(
      relativeFret: 1,
      startString: 0,
      endString: 5,
    );
    const barreB = FretboardBarreSpec(
      relativeFret: 1,
      startString: 0,
      endString: 5,
    );
    const barreC = FretboardBarreSpec(
      relativeFret: 2,
      startString: 0,
      endString: 5,
    );
    expect(barreA, equals(barreB));
    expect(barreA.hashCode, equals(barreB.hashCode));
    expect(barreA, isNot(equals(barreC)));

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    const painter = FretboardDiagramPainter(
      spec: FretboardDiagramSpec(
        relativeFrets: [1, 3, 3, 2, 1, 1],
        fingers: ['1', '3', '4', '2', '1', '1'],
        baseFret: 1,
        barres: [
          FretboardBarreSpec(
            relativeFret: 0,
            startString: 0,
            endString: 5,
          ),
          FretboardBarreSpec(
            relativeFret: 99,
            startString: 0,
            endString: 5,
          ),
        ],
      ),
      showFingers: true,
      lineColor: Colors.white,
      noteColor: Colors.blue,
      onNoteColor: Colors.black,
      mutedTextColor: Colors.grey,
    );
    painter.paint(canvas, const Size(120, 120));
    final picture = recorder.endRecording();
    picture.dispose();
  });
}
