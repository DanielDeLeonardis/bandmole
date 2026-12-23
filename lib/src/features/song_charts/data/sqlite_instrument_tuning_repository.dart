import 'dart:convert';

import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqlite_api.dart';

class SqliteInstrumentTuningRepository implements InstrumentTuningRepository {
  SqliteInstrumentTuningRepository.shared({
    required Future<Database> Function() openDatabase,
  }) : this._(openDatabase);

  SqliteInstrumentTuningRepository._(this._openDatabase);

  final Future<Database> Function() _openDatabase;

  @override
  Future<List<InstrumentTuning>> loadCustomTunings({
    String? instrumentId,
  }) async {
    final db = await _openDatabase();
    final rows = await db.query(
      'instrument_tunings',
      where: instrumentId != null
          ? 'is_custom = 1 AND instrument_id = ?'
          : 'is_custom = 1',
      whereArgs: instrumentId != null ? <Object>[instrumentId] : null,
      orderBy: 'instrument_id COLLATE NOCASE, name COLLATE NOCASE',
    );
    return rows.map(_rowToTuning).toList(growable: false);
  }

  @override
  Future<void> saveCustomTuning(InstrumentTuning tuning) async {
    final db = await _openDatabase();
    final custom = tuning.copyWith(isCustom: true, isDefault: false);
    await db.insert('instrument_tunings', <String, Object?>{
      'id': custom.id,
      'instrument_id': custom.instrumentId,
      'name': custom.name,
      'open_string_midi_json': jsonEncode(custom.openStringMidi),
      'open_string_names_json': jsonEncode(custom.openStringNames),
      'max_fret': custom.maxFret,
      'max_span': custom.maxSpan,
      'is_default': 0,
      'is_reentrant': custom.isReentrant ? 1 : 0,
      'is_custom': 1,
      'short_string_capo': custom.shortStringCapo,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> deleteCustomTuning(String tuningId) async {
    final db = await _openDatabase();
    await db.delete(
      'instrument_tunings',
      where: 'id = ? AND is_custom = 1',
      whereArgs: <Object>[tuningId],
    );
  }

  static InstrumentTuning _rowToTuning(Map<String, Object?> row) {
    final midi = (jsonDecode(row['open_string_midi_json']! as String)
            as List<Object?>)
        .map((value) => (value! as num).toInt())
        .toList(growable: false);
    final names = (jsonDecode(row['open_string_names_json']! as String)
            as List<Object?>)
        .map((value) => value! as String)
        .toList(growable: false);
    return InstrumentTuning(
      id: row['id']! as String,
      instrumentId: row['instrument_id']! as String,
      name: row['name']! as String,
      openStringMidi: List<int>.unmodifiable(midi),
      openStringNames: List<String>.unmodifiable(names),
      maxFret: (row['max_fret'] as num).toInt(),
      maxSpan: (row['max_span'] as num).toInt(),
      isDefault: ((row['is_default'] as num?)?.toInt() ?? 0) != 0,
      isReentrant: ((row['is_reentrant'] as num?)?.toInt() ?? 0) != 0,
      isCustom: ((row['is_custom'] as num?)?.toInt() ?? 1) != 0,
      shortStringCapo: (row['short_string_capo'] as num?)?.toInt(),
    );
  }
}

class SharedPreferencesInstrumentTuningRepository
    implements InstrumentTuningRepository {
  static const String storageKey = 'bandmole_custom_instrument_tunings_v1';

  SharedPreferencesInstrumentTuningRepository({SharedPreferences? preferences})
    : this._(preferences);

  SharedPreferencesInstrumentTuningRepository._(this._preferences);

  final SharedPreferences? _preferences;

  Future<SharedPreferences> get _asyncPreferences async =>
      _preferences ?? await SharedPreferences.getInstance();

  Future<List<InstrumentTuning>> _readAll() async {
    final prefs = await _asyncPreferences;
    final raw = prefs.getStringList(storageKey) ?? const <String>[];
    final tunings = <InstrumentTuning>[];
    for (final entry in raw) {
      try {
        tunings.add(
          InstrumentTuning.fromJson(
            jsonDecode(entry) as Map<String, Object?>,
          ).copyWith(isCustom: true, isDefault: false),
        );
      } catch (_) {
        // Skip malformed stored custom tuning entry.
      }
    }
    return tunings;
  }

  Future<void> _writeAll(List<InstrumentTuning> tunings) async {
    final prefs = await _asyncPreferences;
    await prefs.setStringList(
      storageKey,
      tunings.map((t) => jsonEncode(t.toJson())).toList(growable: false),
    );
  }

  @override
  Future<List<InstrumentTuning>> loadCustomTunings({
    String? instrumentId,
  }) async {
    final all = await _readAll();
    if (instrumentId == null) return List<InstrumentTuning>.unmodifiable(all);
    return all
        .where((tuning) => tuning.instrumentId == instrumentId)
        .toList(growable: false);
  }

  @override
  Future<void> saveCustomTuning(InstrumentTuning tuning) async {
    final all = await _readAll();
    final custom = tuning.copyWith(isCustom: true, isDefault: false);
    all.removeWhere((item) => item.id == custom.id);
    all.add(custom);
    all.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    await _writeAll(all);
  }

  @override
  Future<void> deleteCustomTuning(String tuningId) async {
    final all = await _readAll();
    all.removeWhere((item) => item.id == tuningId);
    await _writeAll(all);
  }
}
