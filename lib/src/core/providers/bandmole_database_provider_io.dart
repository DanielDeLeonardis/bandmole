import 'dart:io';

import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' show databaseFactorySqflitePlugin;
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

final Provider<BandMoleDatabase?> bandMoleDatabaseProvider =
    Provider<BandMoleDatabase?>((ref) {
      // Never touch the developer's real AppData database during `flutter test`.
      // Tests exercising SQLite inject BandMoleDatabase with a temporary path.
      if (Platform.environment.containsKey('FLUTTER_TEST')) {
        return null;
      }
      final isMobile = Platform.isAndroid || Platform.isIOS;
      final factory = isMobile
          ? databaseFactorySqflitePlugin
          : databaseFactoryFfi;
      if (!isMobile) {
        sqfliteFfiInit();
      }
      final database = BandMoleDatabase(
        databaseFactory: factory,
        databasePath: _bandMoleDatabasePath,
      );
      ref.onDispose(database.close);
      return database;
    });

Future<String> _bandMoleDatabasePath() async {
  final supportDirectory = await getApplicationSupportDirectory();
  final databaseDirectory = Directory(
    '${supportDirectory.path}${Platform.pathSeparator}databases',
  );
  await databaseDirectory.create(recursive: true);
  return '${databaseDirectory.path}${Platform.pathSeparator}bandmole.db';
}
