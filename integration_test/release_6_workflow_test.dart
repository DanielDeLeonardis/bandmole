import 'dart:io';

import 'package:bandmole/main.dart';
import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/data_transfer/data/io_data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/built_in_chord_library.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_groups/data/sqlite_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Release 6 exports full ZIP backup and selectively restores with conflict resolution and identical-song reuse',
    (tester) async {
      if (Platform.isAndroid || Platform.isIOS) return;

      sqfliteFfiInit();
      final tempDir = await Directory.systemTemp.createTemp('bandmole_r6_it');
      addTearDown(() => tempDir.delete(recursive: true));
      final sep = Platform.pathSeparator;

      final songsDir = Directory('${tempDir.path}${sep}songs')
        ..createSync(recursive: true);
      final sameSong = File('${songsDir.path}${sep}same.chopro')
        ..writeAsStringSync('{title: Same Song}\n[C]Keep identical');
      final diffSong = File('${songsDir.path}${sep}diff.chopro')
        ..writeAsStringSync('{title: Archive Song}\n[G]Archive lyrics');
      final zipFile = File('${tempDir.path}${sep}backup.zip');

      SharedPreferences.setMockInitialValues({
        'song_root_directory': songsDir.path,
      });

      final unifiedDb = BandMoleDatabase(
        databaseFactory: databaseFactoryFfi,
        databasePath: () async => '${tempDir.path}${sep}bandmole.db',
      );
      addTearDown(unifiedDb.close);

      final settings = SqliteAppSettingsRepository(
        openDatabase: () => unifiedDb.database,
      );
      await settings.setString('song_root_directory', songsDir.path);
      await settings.setString('themeData', 'greenDark');

      final gigRepo = SqliteGigRepository.shared(
        openDatabase: () => unifiedDb.database,
      );
      await gigRepo.saveGig(
        Gig(
          id: 'gig-it-1',
          title: 'Tour Opener',
          venue: 'Archive Hall',
          sets: [
            SongSet(
              id: 'set-it-1',
              title: 'Set 1',
              songs: const [GigSong(id: 'gs-1', relativePath: 'same.chopro')],
            ),
          ],
        ),
      );
      final favRepo = SqliteChordChartFavoritesRepository.shared(
        openDatabase: () => unifiedDb.database,
      );
      final cChart = const BuiltInChordLibrary()
          .lookup(ParsedChord.tryParse('C')!, ChordInstrument.guitar)
          .first;
      await favRepo.saveFavorite(cChart);
      final editorPrefs = SqliteChordProPreferencesRepository.shared(
        openDatabase: () => unifiedDb.database,
        settingsRepository: settings,
      );
      await editorPrefs.addGlobalCustomDirective('x_it_cue');

      final gateway = IoDataTransferFileGateway(
        saveZipPicker: ({required suggestedFileName, required bytes}) async {
          await zipFile.writeAsBytes(bytes, flush: true);
          return zipFile.path;
        },
        pickZipArchive: () async => (
          fileName: 'backup.zip',
          bytes: await zipFile.readAsBytes(),
        ),
      );

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bandMoleDatabaseProvider.overrideWithValue(unifiedDb),
            dataTransferFileGatewayProvider.overrideWithValue(gateway),
          ],
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open Preferences -> Backup & Restore.
      await tester.tap(find.byTooltip('Preferences'));
      await tester.pumpAndSettle();

      final openDataTransferFinder = find.byKey(
        const ValueKey<String>('pref_open_data_transfer'),
      );
      await tester.scrollUntilVisible(openDataTransferFinder, 300);
      await tester.ensureVisible(openDataTransferFinder);
      await tester.pumpAndSettle();
      await tester.tap(openDataTransferFinder);
      await tester.pumpAndSettle();

      // Wait for export snapshot to load.
      for (var attempt = 0; attempt < 50; attempt++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find
            .byKey(const ValueKey<String>('data_transfer_export_button'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      // Export full backup to real ZIP file on disk.
      await tester.tap(
        find.byKey(const ValueKey<String>('data_transfer_export_button')),
      );
      for (var attempt = 0; attempt < 50; attempt++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (zipFile.existsSync()) break;
      }
      await tester.pumpAndSettle();
      expect(zipFile.existsSync(), isTrue);

      // Modify local gig and diff.chopro while keeping same.chopro identical.
      await gigRepo.saveGig(
        Gig(
          id: 'gig-it-1',
          title: 'Tour Opener',
          venue: 'Modified Local Hall',
          sets: [SongSet(id: 'set-it-1', title: 'Set 1')],
        ),
      );
      diffSong.writeAsStringSync('{title: Local Edit}\n[A]Different');

      // Switch to Import tab, pick backup.zip, and resolve conflicts with Overwrite All.
      await tester.tap(
        find.byKey(const ValueKey<String>('data_transfer_import_tab')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('data_transfer_pick_archive_button')),
      );
      for (var attempt = 0; attempt < 50; attempt++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find
            .byKey(const ValueKey<String>('data_transfer_import_button'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('data_transfer_import_button')),
      );
      for (var attempt = 0; attempt < 50; attempt++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find
            .byKey(const ValueKey<String>('data_transfer_conflict_dialog'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }

      // Conflict dialog appears -> choose Overwrite All.
      expect(
        find.byKey(const ValueKey<String>('data_transfer_conflict_dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('conflict_overwrite_all_button')),
      );
      for (var attempt = 0; attempt < 50; attempt++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find
            .byKey(const ValueKey<String>('data_transfer_import_summary'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('data_transfer_import_summary')),
        findsOneWidget,
      );
      expect(find.textContaining('Identical local songs retained'), findsOneWidget);
      expect((await gigRepo.loadGigs()).single.venue, 'Archive Hall');
      expect(diffSong.readAsStringSync(), contains('Archive lyrics'));
      expect(sameSong.readAsStringSync(), contains('Keep identical'));
    },
  );
}
