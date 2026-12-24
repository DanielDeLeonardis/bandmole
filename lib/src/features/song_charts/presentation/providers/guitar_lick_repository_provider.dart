import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/guitar_lick_repository_provider_stub.dart'
    if (dart.library.io) 'package:bandmole/src/features/song_charts/presentation/providers/guitar_lick_repository_provider_io.dart'
    as impl;
import 'package:flutter_riverpod/flutter_riverpod.dart';

final guitarLickRepositoryProvider = Provider<GuitarLickRepository>(
  (ref) => impl.createGuitarLickRepository(ref),
);
