import 'dart:convert';

import 'package:bandmole/src/core/data/legacy_db_path_helper.dart';
import 'package:bandmole/src/features/song_charts/domain/built_in_guitar_licks.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:sqflite/sqlite_api.dart';

typedef BandMoleDatabasePathProvider = Future<String> Function();

class BandMoleDatabase {
  static const int schemaVersion = 5;
  static const String _legacySplitDbMigrationKey =
      'legacy_split_dbs_migrated_v1';

  static const List<String> defaultEditorChords = <String>[
    'C',
    'D',
    'E',
    'F',
    'G',
    'A',
    'B',
    'Am',
    'Dm',
    'Em',
    'G7',
    'C7',
    'D7',
    'F#m',
    'Bm',
  ];

  static const List<String> defaultStarterChords = <String>[
    'C',
    'G',
    'D',
    'Am',
    'Em',
    'F',
    'A7',
    'Dm7',
  ];

  static const List<String> defaultIgnoredFilenameTokens = <String>[
    'acoustic',
    'live',
    'chords',
    'chordpro',
    'lyrics',
    'demo',
    'cover',
    'official',
    'studio',
    'remastered',
    'remix',
    'radio edit',
    'unplugged',
    'instrumental',
    'version',
  ];

  BandMoleDatabase({
    required DatabaseFactory databaseFactory,
    required BandMoleDatabasePathProvider databasePath,
  }) : this._(databaseFactory, databasePath);

  BandMoleDatabase._(this._databaseFactory, this._databasePath);

  final DatabaseFactory _databaseFactory;
  final BandMoleDatabasePathProvider _databasePath;
  Future<Database>? _databaseFuture;

  Future<Database> get database =>
      _databaseFuture ??= _open().catchError((Object error, StackTrace stack) {
        _databaseFuture = null;
        Error.throwWithStackTrace(error, stack);
      });

  Future<Database> _open() async {
    final path = await _databasePath();
    final db = await _databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (database) => database.execute('PRAGMA foreign_keys = ON'),
        onCreate: (database, version) => ensureSchema(database),
        onUpgrade: (database, oldVersion, newVersion) => ensureSchema(database),
      ),
    );
    try {
      await _migrateLegacySplitDatabases(db, path);
      return db;
    } catch (_) {
      await db.close();
      rethrow;
    }
  }

  static Future<void> ensureSchema(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS gigs (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        date TEXT,
        venue TEXT,
        notes TEXT,
        start_time TEXT
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS song_sets (
        id TEXT PRIMARY KEY NOT NULL,
        gig_id TEXT NOT NULL REFERENCES gigs(id) ON DELETE CASCADE,
        position INTEGER NOT NULL,
        title TEXT NOT NULL,
        UNIQUE (gig_id, position)
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS gig_songs (
        id TEXT PRIMARY KEY NOT NULL,
        set_id TEXT NOT NULL REFERENCES song_sets(id) ON DELETE CASCADE,
        position INTEGER NOT NULL,
        relative_path TEXT NOT NULL,
        is_broken INTEGER NOT NULL DEFAULT 0,
        broken_reason TEXT,
        UNIQUE (set_id, position)
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS repository_metadata (
        key TEXT PRIMARY KEY NOT NULL,
        value TEXT NOT NULL
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS custom_directives (
        name TEXT PRIMARY KEY NOT NULL
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS editor_metadata (
        key TEXT PRIMARY KEY NOT NULL,
        value TEXT NOT NULL
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS editor_chord_palette (
        chord_name TEXT PRIMARY KEY NOT NULL,
        sort_order INTEGER NOT NULL,
        is_built_in INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS favorite_chord_charts (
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
    await database.execute('''
      CREATE TABLE IF NOT EXISTS instrument_tunings (
        id TEXT PRIMARY KEY NOT NULL,
        instrument_id TEXT NOT NULL,
        name TEXT NOT NULL,
        open_string_midi_json TEXT NOT NULL,
        open_string_names_json TEXT NOT NULL,
        max_fret INTEGER NOT NULL,
        max_span INTEGER NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0,
        is_reentrant INTEGER NOT NULL DEFAULT 0,
        is_custom INTEGER NOT NULL DEFAULT 0,
        short_string_capo INTEGER
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS starter_chords (
        instrument TEXT NOT NULL,
        chord_name TEXT NOT NULL,
        sort_order INTEGER NOT NULL,
        PRIMARY KEY (instrument, chord_name)
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS guitar_licks (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        style TEXT NOT NULL,
        difficulty TEXT NOT NULL,
        default_key TEXT NOT NULL,
        tempo_bpm INTEGER NOT NULL,
        scale_id TEXT NOT NULL,
        chord_context TEXT NOT NULL,
        description TEXT NOT NULL,
        events_json TEXT NOT NULL,
        is_custom INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS favorite_licks (
        lick_id TEXT PRIMARY KEY NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS metadata_lookup_cache (
        cache_key TEXT PRIMARY KEY,
        candidates_json TEXT NOT NULL,
        cached_at INTEGER NOT NULL,
        last_accessed_at INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS metadata_work_credits_cache (
        recording_id TEXT PRIMARY KEY NOT NULL,
        composers_json TEXT NOT NULL,
        lyricists_json TEXT NOT NULL,
        cached_at INTEGER NOT NULL
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS filename_ignored_tokens (
        token TEXT PRIMARY KEY NOT NULL,
        is_built_in INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS discovery_catalog_cache (
        cache_key TEXT PRIMARY KEY NOT NULL,
        candidates_json TEXT NOT NULL,
        etag TEXT,
        cached_at INTEGER NOT NULL
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS discovery_custom_sources (
        id TEXT PRIMARY KEY NOT NULL,
        name TEXT NOT NULL,
        url TEXT NOT NULL,
        kind TEXT NOT NULL,
        enabled INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY NOT NULL,
        value TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await _ensureColumn(
      database,
      table: 'metadata_lookup_cache',
      column: 'last_accessed_at',
      definition: 'INTEGER NOT NULL DEFAULT 0',
    );
    await _ensureColumn(
      database,
      table: 'favorite_chord_charts',
      column: 'tuning_id',
      definition: "TEXT NOT NULL DEFAULT 'standard'",
    );
    await _ensureColumn(
      database,
      table: 'instrument_tunings',
      column: 'is_reentrant',
      definition: 'INTEGER NOT NULL DEFAULT 0',
    );
    await _ensureColumn(
      database,
      table: 'instrument_tunings',
      column: 'is_custom',
      definition: 'INTEGER NOT NULL DEFAULT 0',
    );
    await _ensureColumn(
      database,
      table: 'instrument_tunings',
      column: 'short_string_capo',
      definition: 'INTEGER',
    );

    await _seedDefaults(database);
  }

  static Future<void> _ensureColumn(
    Database database, {
    required String table,
    required String column,
    required String definition,
  }) async {
    final columns = await database.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((row) => row['name'] == column);
    if (!exists) {
      await database.execute(
        'ALTER TABLE $table ADD COLUMN $column $definition',
      );
    }
  }

  static Future<void> _seedDefaults(Database database) async {
    for (var i = 0; i < defaultEditorChords.length; i++) {
      await database.insert('editor_chord_palette', <String, Object?>{
        'chord_name': defaultEditorChords[i],
        'sort_order': i,
        'is_built_in': 1,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    for (final tuning in BuiltInInstrumentCatalog.allBuiltInTunings) {
      await database.insert('instrument_tunings', <String, Object?>{
        'id': tuning.storageId,
        'instrument_id': tuning.instrumentId,
        'name': tuning.name,
        'open_string_midi_json': jsonEncode(tuning.openStringMidi),
        'open_string_names_json': jsonEncode(tuning.openStringNames),
        'max_fret': tuning.maxFret,
        'max_span': tuning.maxSpan,
        'is_default': tuning.isDefault ? 1 : 0,
        'is_reentrant': tuning.isReentrant ? 1 : 0,
        'is_custom': 0,
        'short_string_capo': tuning.shortStringCapo,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    // Backfill is_reentrant on pre-v3 ukulele_standard rows if upgraded from v2.
    await database.update(
      'instrument_tunings',
      const <String, Object?>{'is_reentrant': 1},
      where: 'id = ?',
      whereArgs: const <Object>['ukulele_standard'],
    );

    for (final instrument in ChordInstrument.values) {
      for (var i = 0; i < defaultStarterChords.length; i++) {
        await database.insert('starter_chords', <String, Object?>{
          'instrument': instrument.id,
          'chord_name': defaultStarterChords[i],
          'sort_order': i,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }

    for (final token in defaultIgnoredFilenameTokens) {
      await database.insert('filename_ignored_tokens', <String, Object?>{
        'token': token,
        'is_built_in': 1,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    for (final lick in BuiltInGuitarLicks.all) {
      await database.insert('guitar_licks', <String, Object?>{
        'id': lick.id,
        'title': lick.title,
        'style': lick.style.id,
        'difficulty': lick.difficulty.id,
        'default_key': lick.defaultKey,
        'tempo_bpm': lick.tempoBpm,
        'scale_id': lick.scaleId,
        'chord_context': lick.chordContext,
        'description': lick.description,
        'events_json': jsonEncode(
          lick.events.map((e) => e.toJson()).toList(growable: false),
        ),
        'is_custom': 0,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<void> _migrateLegacySplitDatabases(
    Database targetDb,
    String targetPath,
  ) async {
    final alreadyMigrated = await targetDb.query(
      'repository_metadata',
      columns: const ['value'],
      where: 'key = ?',
      whereArgs: const <Object>[_legacySplitDbMigrationKey],
      limit: 1,
    );
    if (alreadyMigrated.isNotEmpty) return;

    await _copyLegacyTable(
      legacyPath: siblingDatabasePath(targetPath, 'bandmole_editor.db'),
      tableName: 'custom_directives',
      targetDb: targetDb,
    );
    await _copyLegacyTable(
      legacyPath: siblingDatabasePath(targetPath, 'bandmole_editor.db'),
      tableName: 'editor_metadata',
      targetDb: targetDb,
    );
    await _copyLegacyTable(
      legacyPath: siblingDatabasePath(targetPath, 'bandmole_charts.db'),
      tableName: 'favorite_chord_charts',
      targetDb: targetDb,
    );
    await _copyLegacyTable(
      legacyPath: siblingDatabasePath(targetPath, 'bandmole_metadata_cache.db'),
      tableName: 'metadata_lookup_cache',
      targetDb: targetDb,
      transformRow: (row) => <String, Object?>{
        ...row,
        'last_accessed_at': row['last_accessed_at'] ?? row['cached_at'] ?? 0,
      },
    );

    await targetDb.insert('repository_metadata', const <String, Object?>{
      'key': _legacySplitDbMigrationKey,
      'value': 'complete',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> _copyLegacyTable({
    required String? legacyPath,
    required String tableName,
    required Database targetDb,
    Map<String, Object?> Function(Map<String, Object?> row)? transformRow,
  }) async {
    if (legacyPath == null || !localFileExists(legacyPath)) return;
    Database? legacyDb;
    try {
      legacyDb = await _databaseFactory.openDatabase(
        legacyPath,
        options: OpenDatabaseOptions(readOnly: true),
      );
      final rows = await legacyDb.query(tableName);
      if (rows.isEmpty) return;
      await targetDb.transaction((txn) async {
        for (final row in rows) {
          final mapped = transformRow != null ? transformRow(row) : row;
          await txn.insert(
            tableName,
            mapped,
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      });
    } catch (_) {
      // Ignore unreadable or missing legacy tables so startup never fails.
    } finally {
      await legacyDb?.close();
    }
  }

  Future<List<String>> loadIgnoredFilenameTokens() async {
    final db = await database;
    final rows = await db.query(
      'filename_ignored_tokens',
      columns: const ['token'],
      orderBy: 'token COLLATE NOCASE',
    );
    return rows.map((row) => row['token']! as String).toList(growable: false);
  }

  Future<List<String>> loadStarterChords(String instrumentId) async {
    final db = await database;
    final rows = await db.query(
      'starter_chords',
      columns: const ['chord_name'],
      where: 'instrument = ?',
      whereArgs: <Object>[instrumentId],
      orderBy: 'sort_order ASC',
    );
    return rows
        .map((row) => row['chord_name']! as String)
        .toList(growable: false);
  }

  Future<List<Map<String, Object?>>> loadInstrumentTunings(
    String instrumentId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'instrument_tunings',
      where: 'instrument_id = ?',
      whereArgs: <Object>[instrumentId],
      orderBy: 'is_default DESC, name COLLATE NOCASE',
    );
    return rows
        .map(
          (row) => <String, Object?>{
            ...row,
            'open_string_midi': (jsonDecode(
              row['open_string_midi_json']! as String,
            ) as List<Object?>).cast<int>(),
            'open_string_names': (jsonDecode(
              row['open_string_names_json']! as String,
            ) as List<Object?>).cast<String>(),
          },
        )
        .toList(growable: false);
  }

  Future<void> close() async {
    final future = _databaseFuture;
    _databaseFuture = null;
    if (future == null) return;
    try {
      await (await future).close();
    } catch (_) {
      // Ignore failures from an open attempt that never succeeded.
    }
  }
}
