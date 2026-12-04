import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/core/domain/app_settings_repository.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<AppSettingsRepository> appSettingsRepositoryProvider =
    Provider<AppSettingsRepository>((ref) {
      final db = ref.watch(bandMoleDatabaseProvider);
      if (db == null) {
        return SharedPreferencesAppSettingsRepository();
      }
      return SqliteAppSettingsRepository(openDatabase: () => db.database);
    });
