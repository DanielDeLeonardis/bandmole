import 'dart:convert';

import 'package:bandmole/src/features/song_charts/domain/built_in_guitar_licks.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqlite_api.dart';

typedef LickDatabaseOpener = Future<Database> Function();

/// SQLite-backed repository for built-in + custom guitar licks and favorite
/// lick IDs inside unified `bandmole.db`.
class SqliteGuitarLickRepository implements GuitarLickRepository {
  SqliteGuitarLickRepository.shared({required this.openDatabase});

  final LickDatabaseOpener openDatabase;

  @override
  Future<List<GuitarLick>> loadLicks({bool customOnly = false}) async {
    final db = await openDatabase();
    final rows = await db.query(
      'guitar_licks',
      where: customOnly ? 'is_custom = 1' : null,
      orderBy: 'is_custom DESC, style ASC, title ASC',
    );
    final result = <GuitarLick>[];
    for (final row in rows) {
      final decoded = _rowToLick(row);
      if (decoded != null) result.add(decoded);
    }
    return List<GuitarLick>.unmodifiable(result);
  }

  @override
  Future<void> saveCustomLick(GuitarLick lick) async {
    final db = await openDatabase();
    await upsertCustomLick(db, lick);
  }

  static Future<void> upsertCustomLick(
    DatabaseExecutor executor,
    GuitarLick lick,
  ) async {
    await executor.insert(
      'guitar_licks',
      <String, Object?>{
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
        'is_custom': 1,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteCustomLick(String lickId) async {
    final db = await openDatabase();
    await db.delete(
      'guitar_licks',
      where: 'id = ? AND is_custom = 1',
      whereArgs: <Object>[lickId],
    );
    await db.delete(
      'favorite_licks',
      where: 'lick_id = ?',
      whereArgs: <Object>[lickId],
    );
  }

  @override
  Future<Set<String>> loadFavoriteLickIds() async {
    final db = await openDatabase();
    final rows = await db.query('favorite_licks', columns: const ['lick_id']);
    return rows.map((row) => row['lick_id']! as String).toSet();
  }

  @override
  Future<void> toggleFavoriteLick(String lickId) async {
    final db = await openDatabase();
    final existing = await db.query(
      'favorite_licks',
      columns: const ['lick_id'],
      where: 'lick_id = ?',
      whereArgs: <Object>[lickId],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      await db.delete(
        'favorite_licks',
        where: 'lick_id = ?',
        whereArgs: <Object>[lickId],
      );
    } else {
      await db.insert(
        'favorite_licks',
        <String, Object?>{
          'lick_id': lickId,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  static GuitarLick? _rowToLick(Map<String, Object?> row) {
    try {
      final rawEvents = jsonDecode(row['events_json']! as String) as List<Object?>;
      final events = rawEvents
          .map((e) => LickTabEvent.fromJson((e! as Map).cast<String, Object?>()))
          .toList(growable: false);
      return GuitarLick(
        id: row['id']! as String,
        title: row['title']! as String,
        style: LickStyle.fromId(row['style'] as String?),
        difficulty: LickDifficulty.fromId(row['difficulty'] as String?),
        defaultKey: (row['default_key'] as String?) ?? 'A',
        tempoBpm: (row['tempo_bpm'] as num?)?.toInt() ?? 100,
        scaleId: (row['scale_id'] as String?) ?? 'minor_pentatonic',
        chordContext: (row['chord_context'] as String?) ?? '',
        description: (row['description'] as String?) ?? '',
        events: events,
        isCustom: ((row['is_custom'] as num?)?.toInt() ?? 0) == 1,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Non-IO / Web & test fallback repository backed by `BuiltInGuitarLicks` plus
/// `SharedPreferences` for custom licks and favorites.
class SharedPreferencesGuitarLickRepository implements GuitarLickRepository {
  static const String customLicksKey = 'bandmole_custom_guitar_licks_v1';
  static const String favoriteLicksKey = 'bandmole_favorite_guitar_licks_v1';

  Future<List<GuitarLick>> _loadCustomOnly() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(customLicksKey);
    if (raw == null || raw.trim().isEmpty) return const <GuitarLick>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<Object?>) return const <GuitarLick>[];
      final list = <GuitarLick>[];
      for (final item in decoded) {
        if (item is Map<Object?, Object?>) {
          try {
            list.add(
              GuitarLick.fromJson(item.cast<String, Object?>()).copyWith(
                isCustom: true,
              ),
            );
          } catch (_) {
            // Skip corrupt entries gracefully
          }
        }
      }
      return list;
    } catch (_) {
      return const <GuitarLick>[];
    }
  }

  Future<void> _saveCustomList(List<GuitarLick> customLicks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      customLicksKey,
      jsonEncode(customLicks.map((l) => l.toJson()).toList(growable: false)),
    );
  }

  @override
  Future<List<GuitarLick>> loadLicks({bool customOnly = false}) async {
    final custom = await _loadCustomOnly();
    if (customOnly) return List<GuitarLick>.unmodifiable(custom);
    return List<GuitarLick>.unmodifiable(<GuitarLick>[
      ...custom,
      ...BuiltInGuitarLicks.all,
    ]);
  }

  @override
  Future<void> saveCustomLick(GuitarLick lick) async {
    final normalized = lick.copyWith(isCustom: true);
    final current = List<GuitarLick>.of(await _loadCustomOnly())
      ..removeWhere((item) => item.id == normalized.id)
      ..add(normalized);
    await _saveCustomList(current);
  }

  @override
  Future<void> deleteCustomLick(String lickId) async {
    final current = List<GuitarLick>.of(await _loadCustomOnly())
      ..removeWhere((item) => item.id == lickId);
    await _saveCustomList(current);

    final prefs = await SharedPreferences.getInstance();
    final favs = (prefs.getStringList(favoriteLicksKey) ?? const <String>[])
        .where((id) => id != lickId)
        .toList(growable: false);
    await prefs.setStringList(favoriteLicksKey, favs);
  }

  @override
  Future<Set<String>> loadFavoriteLickIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(favoriteLicksKey) ?? const <String>[]).toSet();
  }

  @override
  Future<void> toggleFavoriteLick(String lickId) async {
    final prefs = await SharedPreferences.getInstance();
    final favs = (prefs.getStringList(favoriteLicksKey) ?? const <String>[])
        .toSet();
    if (!favs.add(lickId)) {
      favs.remove(lickId);
    }
    await prefs.setStringList(favoriteLicksKey, favs.toList(growable: false));
  }
}
