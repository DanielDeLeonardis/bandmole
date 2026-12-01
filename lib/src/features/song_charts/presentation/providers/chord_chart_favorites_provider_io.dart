import 'dart:io';

import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_favorites_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' show databaseFactorySqflitePlugin;
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

final Provider<ChordChartFavoritesRepository>
chordChartFavoritesRepositoryProvider =
    Provider<ChordChartFavoritesRepository>((ref) {
      final isMobile = Platform.isAndroid || Platform.isIOS;
      final factory = isMobile
          ? databaseFactorySqflitePlugin
          : databaseFactoryFfi;
      if (!isMobile) {
        sqfliteFfiInit();
      }
      final repository = SqliteChordChartFavoritesRepository(
        databaseFactory: factory,
        databasePath: _chartsDatabasePath,
      );
      ref.onDispose(repository.close);
      return repository;
    });

Future<String> _chartsDatabasePath() async {
  final supportDirectory = await getApplicationSupportDirectory();
  final databaseDirectory = Directory(
    '${supportDirectory.path}${Platform.pathSeparator}databases',
  );
  await databaseDirectory.create(recursive: true);
  return '${databaseDirectory.path}${Platform.pathSeparator}bandmole_charts.db';
}
