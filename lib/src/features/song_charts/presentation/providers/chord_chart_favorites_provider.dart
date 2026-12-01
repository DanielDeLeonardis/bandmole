import 'package:bandmole/src/features/song_charts/domain/chord_chart_favorites_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'chord_chart_favorites_provider_stub.dart'
    if (dart.library.io) 'chord_chart_favorites_provider_io.dart'
    as impl;

final Provider<ChordChartFavoritesRepository>
chordChartFavoritesRepositoryProvider =
    impl.chordChartFavoritesRepositoryProvider;
