import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_preferences_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<ChordProPreferencesRepository>
chordProPreferencesRepositoryProvider =
    Provider<ChordProPreferencesRepository>((ref) {
      final db = ref.watch(bandMoleDatabaseProvider);
      if (db == null) {
        return SharedPreferencesChordProPreferencesRepository();
      }
      final settings = ref.watch(appSettingsRepositoryProvider);
      return SqliteChordProPreferencesRepository.shared(
        openDatabase: () => db.database,
        settingsRepository: settings,
      );
    });
