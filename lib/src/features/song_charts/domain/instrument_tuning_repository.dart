import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';

abstract class InstrumentTuningRepository {
  Future<List<InstrumentTuning>> loadCustomTunings({String? instrumentId});

  Future<void> saveCustomTuning(InstrumentTuning tuning);

  Future<void> deleteCustomTuning(String tuningId);
}
