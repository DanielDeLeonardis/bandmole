import 'dart:io';

import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/main.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/views/song_view.dart';
import 'package:bandmole/src/features/song_loader/presentation/views/main_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/integration_test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Release 1 scans library recursively, opens and scrolls songs, persists Light/Dark toggle, and supports keyboard focus traversal',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final tempDir = await Directory.systemTemp.createTemp(
        'bandmole_release_1_it',
      );
      addTearDown(() => deleteDirectoryWithRetry(tempDir));
      final sep = Platform.pathSeparator;
      final songsDir = Directory('${tempDir.path}${sep}songs')
        ..createSync(recursive: true);
      final subDir = Directory('${songsDir.path}${sep}acoustic')
        ..createSync(recursive: true);

      final longLyrics = List.generate(
        40,
        (i) => 'Opening line ${i + 1}',
      ).join('\n');
      final openingFile = File('${songsDir.path}${sep}opening.txt')
        ..writeAsStringSync(longLyrics);
      final balladFile = File('${subDir.path}${sep}ballad.chopro')
        ..writeAsStringSync('{title: Acoustic Ballad}\n[G]Softly strum');

      final unifiedDb = createIsolatedBandMoleDb(tempDir);
      addTearDown(unifiedDb.close);
      final settings = SqliteAppSettingsRepository(
        openDatabase: () => unifiedDb.database,
      );
      await settings.setString('song_root_directory', songsDir.path);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [bandMoleDatabaseProvider.overrideWithValue(unifiedDb)],
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();

      await waitForFinder(
        tester,
        find.byKey(ValueKey<String>('song:${openingFile.path}')),
      );
      expect(find.byTooltip('Choose song library folder'), findsOneWidget);
      expect(find.byTooltip('Preferences'), findsOneWidget);
      expect(find.text('2 songs'), findsOneWidget);
      expect(find.text('acoustic'), findsOneWidget);

      // Search filters nested folder contents.
      await tester.enterText(find.byType(TextField), 'ballad');
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey<String>('song:${balladFile.path}')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey<String>('song:${openingFile.path}')),
        findsNothing,
      );
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      // Open opening.txt in SongView and exercise font size & auto-scroll toggle.
      await tester.tap(find.byKey(ValueKey<String>('song:${openingFile.path}')));
      await tester.pumpAndSettle();
      await waitForFinder(tester, find.byType(SongView));
      expect(
        tester.widget<SongView>(find.byType(SongView)).text,
        contains('Opening line 1'),
      );

      await tester.tap(find.byIcon(Icons.format_size));
      await tester.pumpAndSettle();
      expect(find.text('19', skipOffstage: false), findsOneWidget);

      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump();
      expect(find.byIcon(Icons.stop), findsOneWidget);
      await tester.tap(find.byIcon(Icons.stop));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);

      // Toggle Light/Dark mode from top toolbar and verify persistence in unified SQLite.
      await tester.tap(
        find.byKey(const ValueKey<String>('toolbar_theme_toggle_button')),
      );
      await waitUntil(
        tester,
        () async => (await settings.getString('themeData')) == 'light',
        reason: 'Light theme preference was not persisted to BandMoleDatabase.',
      );
      await tester.pumpAndSettle();

      // Keyboard focus traversal moves focus across toolbar/search controls without error.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(tester.binding.focusManager.primaryFocus, isNotNull);
    },
  );

  testWidgets(
    'Release 1 surfaces unavailable persisted root guidance and recovers when folder is re-selected',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final tempDir = await Directory.systemTemp.createTemp(
        'bandmole_release_1_recovery_it',
      );
      addTearDown(() => deleteDirectoryWithRetry(tempDir));
      final sep = Platform.pathSeparator;
      final missingPath = '${tempDir.path}${sep}deleted_library';
      final validLibrary = Directory('${tempDir.path}${sep}restored_songs')
        ..createSync(recursive: true);
      final restoredSong = File('${validLibrary.path}${sep}recovered.chopro')
        ..writeAsStringSync('{title: Recovered}\n[C]Back online');

      final unifiedDb = createIsolatedBandMoleDb(tempDir);
      addTearDown(unifiedDb.close);
      final settings = SqliteAppSettingsRepository(
        openDatabase: () => unifiedDb.database,
      );
      await settings.setString('song_root_directory', missingPath);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [bandMoleDatabaseProvider.overrideWithValue(unifiedDb)],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: MainView(directoryPicker: () async => validLibrary.path),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await waitForFinder(
        tester,
        find.byKey(const ValueKey<String>('empty_choose_folder_button')),
      );
      expect(
        find.text('The song library is unavailable. Choose it again.'),
        findsWidgets,
      );

      // Re-select valid folder via inline recovery CTA.
      await tester.tap(
        find.byKey(const ValueKey<String>('empty_choose_folder_button')),
      );
      await waitForFinder(
        tester,
        find.byKey(ValueKey<String>('song:${restoredSong.path}')),
      );
      await tester.pumpAndSettle();
      expect(find.text('recovered.chopro'), findsOneWidget);
      expect(await settings.getString('song_root_directory'), validLibrary.path);
    },
  );
}
