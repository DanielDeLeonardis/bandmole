import 'package:bandmole/src/features/song_charts/domain/instrument_tuning_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'instrument_tuning_repository_provider_stub.dart'
    if (dart.library.io) 'instrument_tuning_repository_provider_io.dart'
    as impl;

final Provider<InstrumentTuningRepository> instrumentTuningRepositoryProvider =
    impl.instrumentTuningRepositoryProvider;
