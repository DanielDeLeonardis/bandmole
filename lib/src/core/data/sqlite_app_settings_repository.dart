import 'dart:convert';

import 'package:bandmole/src/core/domain/app_settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqlite_api.dart';

typedef DatabaseOpener = Future<Database> Function();

class SqliteAppSettingsRepository implements AppSettingsRepository {
  SqliteAppSettingsRepository({
    required DatabaseOpener openDatabase,
    SharedPreferences? legacyPreferences,
  }) : this._(openDatabase, legacyPreferences);

  SqliteAppSettingsRepository._(this._openDatabase, this._legacyPreferences);

  final DatabaseOpener _openDatabase;
  final SharedPreferences? _legacyPreferences;
  bool _sqliteUnavailable = false;

  Future<SharedPreferences> get _prefs async =>
      _legacyPreferences ?? await SharedPreferences.getInstance();

  Future<Database?> _tryDatabase() async {
    if (_sqliteUnavailable) return null;
    try {
      return await _openDatabase();
    } catch (_) {
      _sqliteUnavailable = true;
      return null;
    }
  }

  Future<String?> _readRaw(String key) async {
    final db = await _tryDatabase();
    if (db == null) return null;
    final rows = await db.query(
      'app_settings',
      columns: const ['value'],
      where: 'key = ?',
      whereArgs: <Object>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> _writeRaw(String key, String value) async {
    final db = await _tryDatabase();
    if (db == null) return;
    await db.insert('app_settings', <String, Object?>{
      'key': key,
      'value': value,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<String?> getString(String key) async {
    final raw = await _readRaw(key);
    if (raw != null) return raw;
    final prefs = await _prefs;
    final legacy = prefs.getString(key);
    if (legacy != null) {
      await _writeRaw(key, legacy);
    }
    return legacy;
  }

  @override
  Future<void> setString(String key, String value) async {
    final db = await _tryDatabase();
    if (db == null) {
      await (await _prefs).setString(key, value);
      return;
    }
    await _writeRaw(key, value);
  }

  @override
  Future<bool?> getBool(String key) async {
    final raw = await _readRaw(key);
    if (raw != null) return raw == 'true';
    final prefs = await _prefs;
    final legacy = prefs.getBool(key);
    if (legacy != null) {
      await _writeRaw(key, legacy ? 'true' : 'false');
    }
    return legacy;
  }

  @override
  Future<void> setBool(String key, bool value) async {
    final db = await _tryDatabase();
    if (db == null) {
      await (await _prefs).setBool(key, value);
      return;
    }
    await _writeRaw(key, value ? 'true' : 'false');
  }

  @override
  Future<int?> getInt(String key) async {
    final raw = await _readRaw(key);
    if (raw != null) return int.tryParse(raw);
    final prefs = await _prefs;
    final legacy = prefs.getInt(key);
    if (legacy != null) {
      await _writeRaw(key, '$legacy');
    }
    return legacy;
  }

  @override
  Future<void> setInt(String key, int value) async {
    final db = await _tryDatabase();
    if (db == null) {
      await (await _prefs).setInt(key, value);
      return;
    }
    await _writeRaw(key, '$value');
  }

  @override
  Future<double?> getDouble(String key) async {
    final raw = await _readRaw(key);
    if (raw != null) return double.tryParse(raw);
    final prefs = await _prefs;
    final legacy = prefs.getDouble(key);
    if (legacy != null) {
      await _writeRaw(key, '$legacy');
    }
    return legacy;
  }

  @override
  Future<void> setDouble(String key, double value) async {
    final db = await _tryDatabase();
    if (db == null) {
      await (await _prefs).setDouble(key, value);
      return;
    }
    await _writeRaw(key, '$value');
  }

  @override
  Future<List<String>?> getStringList(String key) async {
    final raw = await _readRaw(key);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List<Object?>) {
          return decoded.whereType<String>().toList(growable: false);
        }
      } catch (_) {
        return null;
      }
    }
    final prefs = await _prefs;
    final legacy = prefs.getStringList(key);
    if (legacy != null) {
      await _writeRaw(key, jsonEncode(legacy));
    }
    return legacy;
  }

  @override
  Future<void> setStringList(String key, List<String> value) async {
    final db = await _tryDatabase();
    if (db == null) {
      await (await _prefs).setStringList(key, value);
      return;
    }
    await _writeRaw(key, jsonEncode(value));
  }

  @override
  Future<void> remove(String key) async {
    final db = await _tryDatabase();
    if (db != null) {
      await db.delete(
        'app_settings',
        where: 'key = ?',
        whereArgs: <Object>[key],
      );
    }
    final prefs = await _prefs;
    await prefs.remove(key);
  }
}

class SharedPreferencesAppSettingsRepository implements AppSettingsRepository {
  SharedPreferencesAppSettingsRepository({SharedPreferences? preferences})
    : this._(preferences);

  SharedPreferencesAppSettingsRepository._(this._preferences);

  final SharedPreferences? _preferences;

  Future<SharedPreferences> get _prefs async =>
      _preferences ?? await SharedPreferences.getInstance();

  @override
  Future<String?> getString(String key) async => (await _prefs).getString(key);

  @override
  Future<void> setString(String key, String value) async =>
      (await _prefs).setString(key, value);

  @override
  Future<bool?> getBool(String key) async => (await _prefs).getBool(key);

  @override
  Future<void> setBool(String key, bool value) async =>
      (await _prefs).setBool(key, value);

  @override
  Future<int?> getInt(String key) async => (await _prefs).getInt(key);

  @override
  Future<void> setInt(String key, int value) async =>
      (await _prefs).setInt(key, value);

  @override
  Future<double?> getDouble(String key) async => (await _prefs).getDouble(key);

  @override
  Future<void> setDouble(String key, double value) async =>
      (await _prefs).setDouble(key, value);

  @override
  Future<List<String>?> getStringList(String key) async =>
      (await _prefs).getStringList(key);

  @override
  Future<void> setStringList(String key, List<String> value) async =>
      (await _prefs).setStringList(key, value);

  @override
  Future<void> remove(String key) async => (await _prefs).remove(key);
}
