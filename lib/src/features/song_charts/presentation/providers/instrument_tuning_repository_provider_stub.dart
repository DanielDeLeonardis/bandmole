import 'package:bandmole/src/features/song_charts/data/sqlite_instrument_tuning_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<InstrumentTuningRepository> instrumentTuningRepositoryProvider =
    Provider<InstrumentTuningRepository>(
      (ref) => SharedPreferencesInstrumentTuningRepository(),
    );
