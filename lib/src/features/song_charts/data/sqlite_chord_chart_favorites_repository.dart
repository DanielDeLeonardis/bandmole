import 'dart:convert';

import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqlite_api.dart';

typedef ChartsDatabasePathProvider = Future<String> Function();

class SqliteChordChartFavoritesRepository
    implements ChordChartFavoritesRepository {
  SqliteChordChartFavoritesRepository({
    required DatabaseFactory databaseFactory,
    required ChartsDatabasePathProvider databasePath,
  }) : this._(databaseFactory, databasePath, null);

  SqliteChordChartFavoritesRepository.shared({
    required Future<Database> Function() openDatabase,
  }) : this._(null, null, openDatabase);

  SqliteChordChartFavoritesRepository._(
    this._databaseFactory,
    this._databasePath,
    this._sharedOpener,
  );

  final DatabaseFactory? _databaseFactory;
  final ChartsDatabasePathProvider? _databasePath;
  final Future<Database> Function()? _sharedOpener;
  Future<Database>? _databaseFuture;

  Future<Database> get _database => _databaseFuture ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final sharedOpener = _sharedOpener;
    if (sharedOpener != null) return sharedOpener();
    return _databaseFactory!.openDatabase(
      await _databasePath!(),
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: _createSchema,
        onUpgrade: (database, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await database.execute(
              "ALTER TABLE favorite_chord_charts ADD COLUMN tuning_id TEXT NOT NULL DEFAULT 'standard'",
            );
          }
        },
      ),
    );
  }

  Future<void> _createSchema(Database database, int version) async {
    await database.execute('''
      CREATE TABLE favorite_chord_charts (
        instrument TEXT NOT NULL,
        normalized_chord_name TEXT NOT NULL,
        chart_id TEXT NOT NULL,
        chord_name TEXT NOT NULL,
        chart_json TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        tuning_id TEXT NOT NULL DEFAULT 'standard',
        PRIMARY KEY (instrument, normalized_chord_name, chart_id)
      )
    ''');
  }

  @override
  Future<List<ChordChart>> loadFavorites({ChordInstrument? instrument}) async {
    final database = await _database;
    final rows = await database.query(
      'favorite_chord_charts',
      columns: const ['chart_json'],
      where: instrument != null ? 'instrument = ?' : null,
      whereArgs: instrument != null ? [instrument.id] : null,
      orderBy: 'created_at DESC, chord_name COLLATE NOCASE',
    );
    return rows
        .map(
          (row) => ChordChart.fromJson(
            jsonDecode(row['chart_json']! as String) as Map<String, Object?>,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> saveFavorite(ChordChart chart) async {
    final database = await _database;
    await database.insert('favorite_chord_charts', {
      'instrument': chart.instrument.id,
      'normalized_chord_name': chart.normalizedChordName,
      'chart_id': chart.id,
      'chord_name': chart.chordName,
      'chart_json': jsonEncode(chart.toJson()),
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'tuning_id': chart.tuningId,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> removeFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async {
    final database = await _database;
    await database.delete(
      'favorite_chord_charts',
      where: 'instrument = ? AND normalized_chord_name = ? AND chart_id = ?',
      whereArgs: [instrument.id, normalizedChordName, chartId],
    );
  }

  @override
  Future<bool> isFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async {
    final database = await _database;
    final rows = await database.query(
      'favorite_chord_charts',
      columns: const ['chart_id'],
      where: 'instrument = ? AND normalized_chord_name = ? AND chart_id = ?',
      whereArgs: [instrument.id, normalizedChordName, chartId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> close() async {
    if (_sharedOpener != null) {
      _databaseFuture = null;
      return;
    }
    final future = _databaseFuture;
    if (future == null) return;
    try {
      await (await future).close();
    } finally {
      _databaseFuture = null;
    }
  }
}

class SharedPreferencesChordChartFavoritesRepository
    implements ChordChartFavoritesRepository {
  static const storageKey = 'bandmole_favorite_chord_charts_v1';

  SharedPreferencesChordChartFavoritesRepository({
    SharedPreferences? preferences,
  }) : this._(preferences);

  SharedPreferencesChordChartFavoritesRepository._(this._preferences);

  final SharedPreferences? _preferences;

  Future<SharedPreferences> get _asyncPreferences async =>
      _preferences ?? await SharedPreferences.getInstance();

  Future<List<ChordChart>> _readAll() async {
    final prefs = await _asyncPreferences;
    final raw = prefs.getStringList(storageKey) ?? const <String>[];
    return raw
        .map(
          (entry) => ChordChart.fromJson(
            jsonDecode(entry) as Map<String, Object?>,
          ),
        )
        .toList();
  }

  Future<void> _writeAll(List<ChordChart> charts) async {
    final prefs = await _asyncPreferences;
    await prefs.setStringList(
      storageKey,
      charts.map((chart) => jsonEncode(chart.toJson())).toList(growable: false),
    );
  }

  @override
  Future<List<ChordChart>> loadFavorites({ChordInstrument? instrument}) async {
    final all = await _readAll();
    if (instrument == null) return List<ChordChart>.unmodifiable(all);
    return all
        .where((chart) => chart.instrument == instrument)
        .toList(growable: false);
  }

  @override
  Future<void> saveFavorite(ChordChart chart) async {
    final all = await _readAll();
    all.removeWhere(
      (item) =>
          item.instrument == chart.instrument &&
          item.normalizedChordName == chart.normalizedChordName &&
          item.id == chart.id,
    );
    all.insert(0, chart);
    await _writeAll(all);
  }

  @override
  Future<void> removeFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async {
    final all = await _readAll();
    all.removeWhere(
      (item) =>
          item.instrument == instrument &&
          item.normalizedChordName == normalizedChordName &&
          item.id == chartId,
    );
    await _writeAll(all);
  }

  @override
  Future<bool> isFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async {
    final all = await _readAll();
    return all.any(
      (item) =>
          item.instrument == instrument &&
          item.normalizedChordName == normalizedChordName &&
          item.id == chartId,
    );
  }
}
