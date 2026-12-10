import 'dart:io';

import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late ChordChartSearchService searchService;

  setUp(() {
    searchService = ChordChartSearchService();
  });

  test('SqliteChordChartFavoritesRepository persists favorites by instrument and chord across reopen', () async {
    final tempDir = await Directory.systemTemp.createTemp('bandmole_charts_db');
    addTearDown(() => tempDir.delete(recursive: true));
    final dbPath = '${tempDir.path}${Platform.pathSeparator}charts.db';

    SqliteChordChartFavoritesRepository createRepo() =>
        SqliteChordChartFavoritesRepository(
          databaseFactory: databaseFactoryFfi,
          databasePath: () async => dbPath,
        );

    final guitarC = searchService
        .search(query: 'C', instrument: ChordInstrument.guitar)
        .charts
        .first;
    final ukeG7 = searchService
        .search(query: 'G7', instrument: ChordInstrument.ukulele)
        .charts
        .first;

    final repo = createRepo();
    addTearDown(repo.close);
    await repo.saveFavorite(guitarC);
    await repo.saveFavorite(ukeG7);

    expect(
      await repo.isFavorite(
        instrument: ChordInstrument.guitar,
        normalizedChordName: guitarC.normalizedChordName,
        chartId: guitarC.id,
      ),
      isTrue,
    );
    expect(
      (await repo.loadFavorites(instrument: ChordInstrument.guitar)).length,
      1,
    );
    expect((await repo.loadFavorites()).length, 2);
    await repo.close();

    // Reopen fresh instance to verify persistence
    final reopened = createRepo();
    addTearDown(reopened.close);
    final loadedGuitar = await reopened.loadFavorites(
      instrument: ChordInstrument.guitar,
    );
    expect(loadedGuitar.single.id, guitarC.id);
    expect(loadedGuitar.single.chordName, 'C');

    final loadedUke = await reopened.loadFavorites(
      instrument: ChordInstrument.ukulele,
    );
    expect(loadedUke.single.id, ukeG7.id);

    await reopened.removeFavorite(
      instrument: ChordInstrument.guitar,
      normalizedChordName: guitarC.normalizedChordName,
      chartId: guitarC.id,
    );
    expect(
      await reopened.isFavorite(
        instrument: ChordInstrument.guitar,
        normalizedChordName: guitarC.normalizedChordName,
        chartId: guitarC.id,
      ),
      isFalse,
    );
    expect(
      await reopened.loadFavorites(instrument: ChordInstrument.guitar),
      isEmpty,
    );
  });

  test('SharedPreferencesChordChartFavoritesRepository persists, filters, and removes favorites', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = SharedPreferencesChordChartFavoritesRepository();

    final bassE = searchService
        .search(query: 'E', instrument: ChordInstrument.bass)
        .charts
        .first;
    final guitarD = searchService
        .search(query: 'D/F#', instrument: ChordInstrument.guitar)
        .charts
        .first;

    await repo.saveFavorite(bassE);
    await repo.saveFavorite(guitarD);
    // Duplicate save replaces without duplicating
    await repo.saveFavorite(bassE);

    expect((await repo.loadFavorites()).length, 2);
    expect(
      (await repo.loadFavorites(instrument: ChordInstrument.bass)).single.id,
      bassE.id,
    );
    expect(
      await repo.isFavorite(
        instrument: ChordInstrument.guitar,
        normalizedChordName: guitarD.normalizedChordName,
        chartId: guitarD.id,
      ),
      isTrue,
    );

    await repo.removeFavorite(
      instrument: ChordInstrument.guitar,
      normalizedChordName: guitarD.normalizedChordName,
      chartId: guitarD.id,
    );
    expect(
      await repo.isFavorite(
        instrument: ChordInstrument.guitar,
        normalizedChordName: guitarD.normalizedChordName,
        chartId: guitarD.id,
      ),
      isFalse,
    );
  });
}
