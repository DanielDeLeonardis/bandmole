import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_instrument_tuning_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<InstrumentTuningRepository> instrumentTuningRepositoryProvider =
    Provider<InstrumentTuningRepository>((ref) {
      final db = ref.watch(bandMoleDatabaseProvider);
      if (db == null) {
        return SharedPreferencesInstrumentTuningRepository();
      }
      return SqliteInstrumentTuningRepository.shared(
        openDatabase: () => db.database,
      );
    });
