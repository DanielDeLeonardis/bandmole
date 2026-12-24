import 'dart:convert';

import 'package:bandmole/src/features/song_discovery/domain/discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqlite_api.dart';

typedef DiscoveryDatabaseOpener = Future<Database> Function();

/// SQLite-backed catalog cache and custom-source registry in unified `bandmole.db`.
class SqliteDiscoveryCacheRepository implements DiscoveryCacheRepository {
  SqliteDiscoveryCacheRepository.shared({
    required this.openDatabase,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final DiscoveryDatabaseOpener openDatabase;
  final DateTime Function() _now;

  @override
  Future<DiscoveryCachedCatalog?> getCatalog(String cacheKey) async {
    final db = await openDatabase();
    final rows = await db.query(
      'discovery_catalog_cache',
      where: 'cache_key = ?',
      whereArgs: <Object>[cacheKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    try {
      final raw = jsonDecode(row['candidates_json']! as String) as List<Object?>;
      final candidates = raw
          .whereType<Map<Object?, Object?>>()
          .map((m) => DiscoveryCandidate.fromJson(m.cast<String, Object?>()))
          .toList(growable: false);
      return DiscoveryCachedCatalog(
        cacheKey: cacheKey,
        candidates: List<DiscoveryCandidate>.unmodifiable(candidates),
        cachedAt: DateTime.fromMillisecondsSinceEpoch(
          (row['cached_at']! as num).toInt(),
          isUtc: true,
        ),
        etag: row['etag'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> putCatalog(
    String cacheKey,
    List<DiscoveryCandidate> candidates, {
    String? etag,
  }) async {
    final db = await openDatabase();
    await db.insert(
      'discovery_catalog_cache',
      <String, Object?>{
        'cache_key': cacheKey,
        'candidates_json': jsonEncode(
          candidates.map((c) => c.toJson()).toList(growable: false),
        ),
        'etag': etag,
        'cached_at': _now().toUtc().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> clearCache() async {
    final db = await openDatabase();
    await db.delete('discovery_catalog_cache');
  }

  @override
  Future<List<CustomDiscoverySourceConfig>> loadCustomSources() async {
    final db = await openDatabase();
    final rows = await db.query(
      'discovery_custom_sources',
      orderBy: 'name ASC',
    );
    return rows
        .map(
          (row) => CustomDiscoverySourceConfig(
            id: row['id']! as String,
            name: row['name']! as String,
            url: row['url']! as String,
            kind: CustomSourceKind.fromId(row['kind'] as String?),
            enabled: ((row['enabled'] as num?)?.toInt() ?? 1) == 1,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> saveCustomSource(CustomDiscoverySourceConfig source) async {
    final db = await openDatabase();
    await db.insert(
      'discovery_custom_sources',
      <String, Object?>{
        'id': source.id,
        'name': source.name,
        'url': source.url,
        'kind': source.kind.id,
        'enabled': source.enabled ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteCustomSource(String id) async {
    final db = await openDatabase();
    await db.delete(
      'discovery_custom_sources',
      where: 'id = ?',
      whereArgs: <Object>[id],
    );
  }
}

/// Non-IO / Web & test fallback repository backed by `SharedPreferences`.
class SharedPreferencesDiscoveryCacheRepository
    implements DiscoveryCacheRepository {
  SharedPreferencesDiscoveryCacheRepository({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const String catalogCacheKey = 'bandmole_discovery_catalog_cache_v1';
  static const String customSourcesKey = 'bandmole_discovery_custom_sources_v1';

  final DateTime Function() _now;

  Future<Map<String, Object?>> _loadCacheMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(catalogCacheKey);
    if (raw == null || raw.trim().isEmpty) return <String, Object?>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<Object?, Object?>) {
        return decoded.cast<String, Object?>();
      }
    } catch (_) {
      // Ignore malformed cache payload.
    }
    return <String, Object?>{};
  }

  @override
  Future<DiscoveryCachedCatalog?> getCatalog(String cacheKey) async {
    final map = await _loadCacheMap();
    final entry = map[cacheKey];
    if (entry is! Map<Object?, Object?>) return null;
    try {
      final rawList = entry['candidates'] as List<Object?>? ?? const <Object?>[];
      final candidates = rawList
          .whereType<Map<Object?, Object?>>()
          .map((m) => DiscoveryCandidate.fromJson(m.cast<String, Object?>()))
          .toList(growable: false);
      return DiscoveryCachedCatalog(
        cacheKey: cacheKey,
        candidates: List<DiscoveryCandidate>.unmodifiable(candidates),
        cachedAt: DateTime.fromMillisecondsSinceEpoch(
          (entry['cachedAt']! as num).toInt(),
          isUtc: true,
        ),
        etag: entry['etag'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> putCatalog(
    String cacheKey,
    List<DiscoveryCandidate> candidates, {
    String? etag,
  }) async {
    final map = await _loadCacheMap();
    map[cacheKey] = <String, Object?>{
      'candidates': candidates.map((c) => c.toJson()).toList(growable: false),
      'etag': etag,
      'cachedAt': _now().toUtc().millisecondsSinceEpoch,
    };
    final prefs = await SharedPreferences.getInstance();
    try {
      await prefs.setString(catalogCacheKey, jsonEncode(map));
    } catch (_) {
      // Ignore Web localStorage quota errors for large catalogs so search stays usable.
    }
  }

  @override
  Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(catalogCacheKey);
  }

  @override
  Future<List<CustomDiscoverySourceConfig>> loadCustomSources() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(customSourcesKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <CustomDiscoverySourceConfig>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<Object?>) {
        return const <CustomDiscoverySourceConfig>[];
      }
      final result = decoded
          .whereType<Map<Object?, Object?>>()
          .map(
            (m) => CustomDiscoverySourceConfig.fromJson(
              m.cast<String, Object?>(),
            ),
          )
          .where((s) => s.id.isNotEmpty && s.url.isNotEmpty)
          .toList();
      result.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return List<CustomDiscoverySourceConfig>.unmodifiable(result);
    } catch (_) {
      return const <CustomDiscoverySourceConfig>[];
    }
  }

  @override
  Future<void> saveCustomSource(CustomDiscoverySourceConfig source) async {
    final existing = (await loadCustomSources()).toList();
    existing.removeWhere((s) => s.id == source.id);
    existing.add(source);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      customSourcesKey,
      jsonEncode(existing.map((s) => s.toJson()).toList(growable: false)),
    );
  }

  @override
  Future<void> deleteCustomSource(String id) async {
    final existing = (await loadCustomSources()).toList();
    existing.removeWhere((s) => s.id == id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      customSourcesKey,
      jsonEncode(existing.map((s) => s.toJson()).toList(growable: false)),
    );
  }
}
