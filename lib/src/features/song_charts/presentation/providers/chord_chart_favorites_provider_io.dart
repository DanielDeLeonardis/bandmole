import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_favorites_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<ChordChartFavoritesRepository>
chordChartFavoritesRepositoryProvider =
    Provider<ChordChartFavoritesRepository>((ref) {
      final db = ref.watch(bandMoleDatabaseProvider);
      if (db == null) {
        return SharedPreferencesChordChartFavoritesRepository();
      }
      return SqliteChordChartFavoritesRepository.shared(
        openDatabase: () => db.database,
      );
    });
