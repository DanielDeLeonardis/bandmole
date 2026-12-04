import 'dart:io';

import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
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
    await legacyEditor.addGlobalCustomDirective('x_legacy_dir');
    await legacyEditor.close();

    final legacyCharts = SqliteChordChartFavoritesRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => '${dir.path}${sep}bandmole_charts.db',
    );
    final sampleChart = const BuiltInChordLibrary()
        .lookup(ParsedChord.tryParse('C')!, ChordInstrument.guitar)
        .first;
    await legacyCharts.saveFavorite(sampleChart);
    await legacyCharts.close();

    final legacyMeta = SqliteMetadataCacheRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => '${dir.path}${sep}bandmole_metadata_cache.db',
    );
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
    expect(tunings.single['name'], 'Standard (High G)');
    expect(tunings.single['open_string_midi'], [67, 60, 64, 69]);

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
}
