import 'dart:convert';

import 'package:bandmole/src/features/metadata/domain/metadata_cache_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqlite_api.dart';

typedef MetadataDatabasePathProvider = Future<String> Function();

class SqliteMetadataCacheRepository implements MetadataCacheRepository {
  static const int defaultMaxEntries = 250;

  SqliteMetadataCacheRepository({
    required DatabaseFactory databaseFactory,
    required MetadataDatabasePathProvider databasePath,
    int maxEntries = defaultMaxEntries,
  }) : this._(databaseFactory, databasePath, null, maxEntries);

  SqliteMetadataCacheRepository.shared({
    required Future<Database> Function() openDatabase,
    int maxEntries = defaultMaxEntries,
  }) : this._(null, null, openDatabase, maxEntries);

  SqliteMetadataCacheRepository._(
    this._databaseFactory,
    this._databasePath,
    this._sharedOpener,
    this._maxEntries,
  );

  final DatabaseFactory? _databaseFactory;
  final MetadataDatabasePathProvider? _databasePath;
  final Future<Database> Function()? _sharedOpener;
  final int _maxEntries;
  Future<Database>? _databaseFuture;

  Future<Database> get _database => _databaseFuture ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final sharedOpener = _sharedOpener;
    if (sharedOpener != null) return sharedOpener();
    return _databaseFactory!.openDatabase(
      await _databasePath!(),
      options: OpenDatabaseOptions(version: 1, onCreate: _createSchema),
    );
  }

  Future<void> _createSchema(Database database, int version) async {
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
  }

  @override
  Future<CachedMetadataEntry?> get(String cacheKey) async {
    final database = await _database;
    final rows = await database.query(
      'metadata_lookup_cache',
      columns: const ['cache_key', 'candidates_json', 'cached_at'],
      where: 'cache_key = ?',
      whereArgs: <Object>[cacheKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    await database.update(
      'metadata_lookup_cache',
      <String, Object?>{
        'last_accessed_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'cache_key = ?',
      whereArgs: <Object>[cacheKey],
    );
    final decoded =
        jsonDecode(row['candidates_json']! as String) as List<Object?>;
    final candidates = decoded
        .whereType<Map<Object?, Object?>>()
        .map(
          (entry) => MetadataCandidate.fromJson(entry.cast<String, Object?>()),
        )
        .toList(growable: false);
    return CachedMetadataEntry(
      cacheKey: row['cache_key']! as String,
      candidates: candidates,
      cachedAt: DateTime.fromMillisecondsSinceEpoch(row['cached_at']! as int),
    );
  }

  @override
  Future<void> put(
    String cacheKey,
    List<MetadataCandidate> candidates, {
    DateTime? cachedAt,
  }) async {
    final database = await _database;
    final timestamp = (cachedAt ?? DateTime.now()).millisecondsSinceEpoch;
    await database.insert('metadata_lookup_cache', <String, Object?>{
      'cache_key': cacheKey,
      'candidates_json': jsonEncode(
        candidates.map((candidate) => candidate.toJson()).toList(),
      ),
      'cached_at': timestamp,
      'last_accessed_at': timestamp,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await _evictLruOverflow(database);
  }

  Future<void> _evictLruOverflow(Database database) async {
    if (_maxEntries <= 0) return;
    await database.delete(
      'metadata_lookup_cache',
      where:
          'cache_key NOT IN (SELECT cache_key FROM metadata_lookup_cache ORDER BY last_accessed_at DESC, cached_at DESC LIMIT ?)',
      whereArgs: <Object>[_maxEntries],
    );
  }

  @override
  Future<CachedWorkCreditsEntry?> getWorkCredits(String recordingId) async {
    final database = await _database;
    final rows = await database.query(
      'metadata_work_credits_cache',
      columns: const ['recording_id', 'composers_json', 'lyricists_json', 'cached_at'],
      where: 'recording_id = ?',
      whereArgs: <Object>[recordingId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    final composers =
        (jsonDecode(row['composers_json']! as String) as List<Object?>)
            .whereType<String>()
            .toList(growable: false);
    final lyricists =
        (jsonDecode(row['lyricists_json']! as String) as List<Object?>)
            .whereType<String>()
            .toList(growable: false);
    return CachedWorkCreditsEntry(
      recordingId: row['recording_id']! as String,
      composers: composers,
      lyricists: lyricists,
      cachedAt: DateTime.fromMillisecondsSinceEpoch(row['cached_at']! as int),
    );
  }

  @override
  Future<void> putWorkCredits(
    String recordingId, {
    required List<String> composers,
    required List<String> lyricists,
    DateTime? cachedAt,
  }) async {
    final database = await _database;
    final timestamp = (cachedAt ?? DateTime.now()).millisecondsSinceEpoch;
    await database.insert('metadata_work_credits_cache', <String, Object?>{
      'recording_id': recordingId,
      'composers_json': jsonEncode(composers),
      'lyricists_json': jsonEncode(lyricists),
      'cached_at': timestamp,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> pruneExpired({
    Duration ttl = CachedMetadataEntry.defaultTtl,
    DateTime? now,
  }) async {
    final database = await _database;
    final cutoff = (now ?? DateTime.now()).subtract(ttl).millisecondsSinceEpoch;
    await database.delete(
      'metadata_lookup_cache',
      where: 'cached_at < ?',
      whereArgs: <Object>[cutoff],
    );
    await database.delete(
      'metadata_work_credits_cache',
      where: 'cached_at < ?',
      whereArgs: <Object>[cutoff],
    );
  }

  @override
  Future<void> clear() async {
    final database = await _database;
    await database.delete('metadata_lookup_cache');
    await database.delete('metadata_work_credits_cache');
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

class SharedPreferencesMetadataCacheRepository
    implements MetadataCacheRepository {
  static const String storageKey = 'bandmole_metadata_lookup_cache_v1';
  static const String creditsStorageKey = 'bandmole_metadata_credits_cache_v1';

  SharedPreferencesMetadataCacheRepository({SharedPreferences? preferences})
    : this._(preferences);

  SharedPreferencesMetadataCacheRepository._(this._preferences);

  final SharedPreferences? _preferences;

  Future<SharedPreferences> get _asyncPreferences async =>
      _preferences ?? await SharedPreferences.getInstance();

  Future<Map<String, Object?>> _readMap(String key) async {
    final prefs = await _asyncPreferences;
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return <String, Object?>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<Object?, Object?>) {
        return decoded.cast<String, Object?>();
      }
    } catch (_) {
      return <String, Object?>{};
    }
    return <String, Object?>{};
  }

  @override
  Future<CachedMetadataEntry?> get(String cacheKey) async {
    final map = await _readMap(storageKey);
    final rawEntry = map[cacheKey];
    if (rawEntry is! Map<Object?, Object?>) return null;
    final entry = rawEntry.cast<String, Object?>();
    final rawList = entry['candidates'] as List<Object?>? ?? const <Object?>[];
    final cachedAtMs = (entry['cachedAt'] as num?)?.toInt();
    if (cachedAtMs == null) return null;
    return CachedMetadataEntry(
      cacheKey: cacheKey,
      candidates: rawList
          .whereType<Map<Object?, Object?>>()
          .map(
            (item) => MetadataCandidate.fromJson(item.cast<String, Object?>()),
          )
          .toList(growable: false),
      cachedAt: DateTime.fromMillisecondsSinceEpoch(cachedAtMs),
    );
  }

  @override
  Future<void> put(
    String cacheKey,
    List<MetadataCandidate> candidates, {
    DateTime? cachedAt,
  }) async {
    final map = await _readMap(storageKey);
    map[cacheKey] = <String, Object?>{
      'candidates': candidates.map((candidate) => candidate.toJson()).toList(),
      'cachedAt': (cachedAt ?? DateTime.now()).millisecondsSinceEpoch,
    };
    final prefs = await _asyncPreferences;
    await prefs.setString(storageKey, jsonEncode(map));
  }

  @override
  Future<CachedWorkCreditsEntry?> getWorkCredits(String recordingId) async {
    final map = await _readMap(creditsStorageKey);
    final rawEntry = map[recordingId];
    if (rawEntry is! Map<Object?, Object?>) return null;
    final entry = rawEntry.cast<String, Object?>();
    final cachedAtMs = (entry['cachedAt'] as num?)?.toInt();
    if (cachedAtMs == null) return null;
    return CachedWorkCreditsEntry(
      recordingId: recordingId,
      composers: (entry['composers'] as List<Object?>? ?? const <Object?>[])
          .whereType<String>()
          .toList(growable: false),
      lyricists: (entry['lyricists'] as List<Object?>? ?? const <Object?>[])
          .whereType<String>()
          .toList(growable: false),
      cachedAt: DateTime.fromMillisecondsSinceEpoch(cachedAtMs),
    );
  }

  @override
  Future<void> putWorkCredits(
    String recordingId, {
    required List<String> composers,
    required List<String> lyricists,
    DateTime? cachedAt,
  }) async {
    final map = await _readMap(creditsStorageKey);
    map[recordingId] = <String, Object?>{
      'composers': composers,
      'lyricists': lyricists,
      'cachedAt': (cachedAt ?? DateTime.now()).millisecondsSinceEpoch,
    };
    final prefs = await _asyncPreferences;
    await prefs.setString(creditsStorageKey, jsonEncode(map));
  }

  @override
  Future<void> pruneExpired({
    Duration ttl = CachedMetadataEntry.defaultTtl,
    DateTime? now,
  }) async {
    final cutoff = (now ?? DateTime.now()).subtract(ttl).millisecondsSinceEpoch;
    final prefs = await _asyncPreferences;
    for (final key in const <String>[storageKey, creditsStorageKey]) {
      final map = await _readMap(key);
      map.removeWhere((_, value) {
        if (value is! Map<Object?, Object?>) return true;
        final cachedAtMs = (value['cachedAt'] as num?)?.toInt() ?? 0;
        return cachedAtMs < cutoff;
      });
      await prefs.setString(key, jsonEncode(map));
    }
  }

  @override
  Future<void> clear() async {
    final prefs = await _asyncPreferences;
    await prefs.remove(storageKey);
    await prefs.remove(creditsStorageKey);
  }
}
