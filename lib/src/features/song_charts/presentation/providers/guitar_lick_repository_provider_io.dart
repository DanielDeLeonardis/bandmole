import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_guitar_lick_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

GuitarLickRepository createGuitarLickRepository(Ref ref) {
  final db = ref.watch(bandMoleDatabaseProvider);
  if (db == null) {
    return SharedPreferencesGuitarLickRepository();
  }
  return SqliteGuitarLickRepository.shared(openDatabase: () => db.database);
}
