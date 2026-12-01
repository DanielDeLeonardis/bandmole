import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';

abstract class ChordChartFavoritesRepository {
  Future<List<ChordChart>> loadFavorites({ChordInstrument? instrument});

  Future<void> saveFavorite(ChordChart chart);

  Future<void> removeFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  });

  Future<bool> isFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  });
}
