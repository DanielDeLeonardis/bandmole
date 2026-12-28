import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/domain/app_settings_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_preferences_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqlite_api.dart';

typedef EditorDatabasePathProvider = Future<String> Function();

class SqliteChordProPreferencesRepository
    implements ChordProPreferencesRepository {
  static const legacyCustomDirectivesKey = 'chordpro_custom_directives';
  static const chordPalettePrefsKey = 'chordpro_editor_chord_palette';
  static const hintDismissedKey = 'chordpro_editor_hint_dismissed';
  static const recentDirectivesPrefsKey = 'chordpro_recent_directives';
  static const paletteCollapsedPrefsKey = 'chordpro_palette_collapsed';
  static const _legacyMigrationKey = 'legacy_preferences_custom_directives_v1';

  SqliteChordProPreferencesRepository({
    required DatabaseFactory databaseFactory,
    required EditorDatabasePathProvider databasePath,
    SharedPreferences? preferences,
    AppSettingsRepository? settingsRepository,
  }) : this._(
         databaseFactory,
         databasePath,
         null,
         preferences,
         settingsRepository,
       );

  SqliteChordProPreferencesRepository.shared({
    required Future<Database> Function() openDatabase,
    AppSettingsRepository? settingsRepository,
    SharedPreferences? preferences,
  }) : this._(null, null, openDatabase, preferences, settingsRepository);

  SqliteChordProPreferencesRepository._(
    this._databaseFactory,
    this._databasePath,
    this._sharedOpener,
    this._preferences,
    this._settingsRepository,
  );

  final DatabaseFactory? _databaseFactory;
  final EditorDatabasePathProvider? _databasePath;
  final Future<Database> Function()? _sharedOpener;
  final SharedPreferences? _preferences;
  final AppSettingsRepository? _settingsRepository;
  Future<Database>? _databaseFuture;

  Future<Database> get _database => _databaseFuture ??= _openDatabase();

  Future<SharedPreferences> get _asyncPreferences async =>
      _preferences ?? await SharedPreferences.getInstance();

  Future<Database> _openDatabase() async {
    final sharedOpener = _sharedOpener;
    final database = sharedOpener != null
        ? await sharedOpener()
        : await _databaseFactory!.openDatabase(
            await _databasePath!(),
            options: OpenDatabaseOptions(version: 1, onCreate: _createSchema),
          );
    try {
      await _migrateLegacyDirectives(database);
      return database;
    } catch (_) {
      if (sharedOpener == null) {
        await database.close();
      }
      rethrow;
    }
  }

  Future<void> _createSchema(Database database, int version) async {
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
    for (var i = 0; i < BandMoleDatabase.defaultEditorChords.length; i++) {
      await database.insert('editor_chord_palette', <String, Object?>{
        'chord_name': BandMoleDatabase.defaultEditorChords[i],
        'sort_order': i,
        'is_built_in': 1,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<void> _migrateLegacyDirectives(Database database) async {
    final preferences = await _asyncPreferences;
    final legacy = preferences.getStringList(legacyCustomDirectivesKey);
    if (legacy == null) return;

    await database.transaction((transaction) async {
      final migrated = await transaction.query(
        'editor_metadata',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [_legacyMigrationKey],
        limit: 1,
      );
      if (migrated.isNotEmpty) return;

      for (final raw in legacy) {
        final normalized = ChordProDocument.normalizeDirectiveName(raw);
        if (ChordProDocument.isValidCustomDirectiveName(normalized)) {
          await transaction.insert(
            'custom_directives',
            {'name': normalized},
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }
      await transaction.insert('editor_metadata', {
        'key': _legacyMigrationKey,
        'value': 'complete',
      });
    });

    await preferences.remove(legacyCustomDirectivesKey);
  }

  @override
  Future<List<String>> loadGlobalCustomDirectives() async {
    final database = await _database;
    final rows = await database.query(
      'custom_directives',
      columns: ['name'],
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map((row) => row['name']! as String).toList(growable: false);
  }

  @override
  Future<void> addGlobalCustomDirective(String name) async {
    final normalized = ChordProDocument.normalizeDirectiveName(name);
    final database = await _database;
    await database.insert(
      'custom_directives',
      {'name': normalized},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  @override
  Future<void> removeGlobalCustomDirective(String name) async {
    final normalized = ChordProDocument.normalizeDirectiveName(name);
    final database = await _database;
    await database.delete(
      'custom_directives',
      where: 'name = ?',
      whereArgs: [normalized],
    );
  }

  @override
  Future<List<String>> loadChordPalette() async {
    final database = await _database;
    final rows = await database.query(
      'editor_chord_palette',
      columns: const ['chord_name'],
      orderBy: 'sort_order ASC, chord_name COLLATE NOCASE',
    );
    if (rows.isEmpty) return BandMoleDatabase.defaultEditorChords;
    return rows
        .map((row) => row['chord_name']! as String)
        .toList(growable: false);
  }

  @override
  Future<void> addChordToPalette(String chord) async {
    final cleaned = chord.replaceAll('[', '').replaceAll(']', '').trim();
    if (cleaned.isEmpty) return;
    final database = await _database;
    final countResult = await database.rawQuery(
      'SELECT COALESCE(MAX(sort_order), -1) + 1 AS next_order FROM editor_chord_palette',
    );
    final nextOrder = (countResult.first['next_order'] as num?)?.toInt() ?? 100;
    await database.insert('editor_chord_palette', <String, Object?>{
      'chord_name': cleaned,
      'sort_order': nextOrder,
      'is_built_in': 0,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  @override
  Future<void> removeChordFromPalette(String chord) async {
    final cleaned = chord.replaceAll('[', '').replaceAll(']', '').trim();
    if (cleaned.isEmpty) return;
    final database = await _database;
    await database.delete(
      'editor_chord_palette',
      where: 'chord_name = ? AND is_built_in = 0',
      whereArgs: <Object?>[cleaned],
    );
  }

  @override
  Future<bool> isHintDismissed() async {
    final settings = _settingsRepository;
    if (settings != null) {
      return (await settings.getBool(hintDismissedKey)) ?? false;
    }
    final preferences = await _asyncPreferences;
    return preferences.getBool(hintDismissedKey) ?? false;
  }

  @override
  Future<void> setHintDismissed(bool dismissed) async {
    final settings = _settingsRepository;
    if (settings != null) {
      await settings.setBool(hintDismissedKey, dismissed);
      return;
    }
    final preferences = await _asyncPreferences;
    await preferences.setBool(hintDismissedKey, dismissed);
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

class SharedPreferencesChordProPreferencesRepository
    implements ChordProPreferencesRepository {
  SharedPreferencesChordProPreferencesRepository({
    SharedPreferences? preferences,
  }) : this._(preferences);

  SharedPreferencesChordProPreferencesRepository._(this._preferences);

  final SharedPreferences? _preferences;

  Future<SharedPreferences> get _asyncPreferences async =>
      _preferences ?? await SharedPreferences.getInstance();

  @override
  Future<List<String>> loadGlobalCustomDirectives() async {
    final preferences = await _asyncPreferences;
    final stored =
        preferences.getStringList(
          SqliteChordProPreferencesRepository.legacyCustomDirectivesKey,
        ) ??
        const <String>[];
    final result = stored
        .map(ChordProDocument.normalizeDirectiveName)
        .where(ChordProDocument.isValidCustomDirectiveName)
        .toSet()
        .toList()
      ..sort();
    return result;
  }

  @override
  Future<void> addGlobalCustomDirective(String name) async {
    final normalized = ChordProDocument.normalizeDirectiveName(name);
    final current = await loadGlobalCustomDirectives();
    if (current.contains(normalized)) return;
    final updated = [...current, normalized]..sort();
    final preferences = await _asyncPreferences;
    await preferences.setStringList(
      SqliteChordProPreferencesRepository.legacyCustomDirectivesKey,
      updated,
    );
  }

  @override
  Future<void> removeGlobalCustomDirective(String name) async {
    final normalized = ChordProDocument.normalizeDirectiveName(name);
    final current = await loadGlobalCustomDirectives();
    final updated = current.where((item) => item != normalized).toList();
    final preferences = await _asyncPreferences;
    await preferences.setStringList(
      SqliteChordProPreferencesRepository.legacyCustomDirectivesKey,
      updated,
    );
  }

  @override
  Future<List<String>> loadChordPalette() async {
    final preferences = await _asyncPreferences;
    final stored = preferences.getStringList(
      SqliteChordProPreferencesRepository.chordPalettePrefsKey,
    );
    if (stored == null || stored.isEmpty) {
      return BandMoleDatabase.defaultEditorChords;
    }
    return List<String>.unmodifiable(stored);
  }

  @override
  Future<void> addChordToPalette(String chord) async {
    final cleaned = chord.replaceAll('[', '').replaceAll(']', '').trim();
    if (cleaned.isEmpty) return;
    final current = await loadChordPalette();
    if (current.contains(cleaned)) return;
    final preferences = await _asyncPreferences;
    await preferences.setStringList(
      SqliteChordProPreferencesRepository.chordPalettePrefsKey,
      <String>[...current, cleaned],
    );
  }

  @override
  Future<void> removeChordFromPalette(String chord) async {
    final cleaned = chord.replaceAll('[', '').replaceAll(']', '').trim();
    if (cleaned.isEmpty) return;
    final current = await loadChordPalette();
    final updated = current.where((item) => item != cleaned).toList();
    final preferences = await _asyncPreferences;
    await preferences.setStringList(
      SqliteChordProPreferencesRepository.chordPalettePrefsKey,
      updated,
    );
  }

  @override
  Future<bool> isHintDismissed() async {
    final preferences = await _asyncPreferences;
    return preferences.getBool(
          SqliteChordProPreferencesRepository.hintDismissedKey,
        ) ??
        false;
  }

  @override
  Future<void> setHintDismissed(bool dismissed) async {
    final preferences = await _asyncPreferences;
    await preferences.setBool(
      SqliteChordProPreferencesRepository.hintDismissedKey,
      dismissed,
    );
  }
}
