import 'dart:io';

import 'package:bandmole/main.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_guitar_lick_repository.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_instrument_tuning_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_diagram_widget.dart';
import 'package:bandmole/src/core/widgets/keyboard_diagram_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/integration_test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Song charts search across instruments, filter views, toggle left-handed & shortcuts, open song chord popover, and persist SQLite favorites',
    skip: Platform.isAndroid || Platform.isIOS,
    (tester) async {
      final tempDir = await Directory.systemTemp.createTemp(
        'bandmole_release_4_it',
      );
      addTearDown(() => deleteDirectoryWithRetry(tempDir));
      final sep = Platform.pathSeparator;
      final songsDir = Directory('${tempDir.path}${sep}songs')
        ..createSync(recursive: true);
      final songFile = File('${songsDir.path}${sep}chord_popover.chopro')
        ..writeAsStringSync('{title: Popover Song}\n{key: D}\n[G]Tap this chord');

      SharedPreferences.setMockInitialValues({});

      var unifiedDb = createIsolatedBandMoleDb(tempDir);
      addTearDown(() => unifiedDb.close());
      final settingsRepo = SqliteAppSettingsRepository(
        openDatabase: () => unifiedDb.database,
      );
      await settingsRepo.setString('song_root_directory', songsDir.path);
      final favoritesRepo = SqliteChordChartFavoritesRepository.shared(
        openDatabase: () => unifiedDb.database,
      );

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [bandMoleDatabaseProvider.overrideWithValue(unifiedDb)],
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open ChordPro song first and verify tap-to-inspect chord popover in performance view.
      final songTile = find.byKey(ValueKey<String>('song:${songFile.path}'));
      await waitForFinder(tester, songTile);
      await tester.tap(songTile);
      await tester.pumpAndSettle();
      await waitForFinder(tester, find.text('G'));
      await tester.tap(find.text('G').first);
      await tester.pumpAndSettle();
      expect(find.byType(ChordDiagramWidget), findsWidgets);
      expect(find.text('G major'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // Open Charts tab in MainView
      await tester.tap(find.byKey(const ValueKey<String>('charts_tab')));
      await tester.pumpAndSettle();
      expect(find.byType(ChartsPanelView), findsOneWidget);

      Future<void> enterSearchQuery(String query) async {
        final searchField = find.byKey(
          const ValueKey<String>('charts_search_input'),
        );
        await tester.tap(searchField);
        await tester.pumpAndSettle();
        await tester.enterText(searchField, query);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump(const Duration(milliseconds: 180));
        await tester.pumpAndSettle();
      }

      // Search a sharp/altered slash-capable query on Guitar (both built-in and generated)
      await enterSearchQuery('F#m7');
      expect(find.textContaining('chart(s) for F#m7'), findsOneWidget);
      expect(find.text('Built-in'), findsWidgets);
      expect(find.text('Generated'), findsWidgets);

      // Save the top F#m7 guitar chart to unified SQLite favorites
      await tester.tap(find.byTooltip('Save to favorites').first);
      await waitUntil(
        tester,
        () async => (await favoritesRepo.loadFavorites(
          instrument: ChordInstrument.guitar,
        )).isNotEmpty,
        reason: 'Guitar F#m7 favorite was not persisted to BandMoleDatabase.',
      );
      await tester.pumpAndSettle();
      expect(find.text('Favorites (1)'), findsOneWidget);

      // Filter to Voicings, then Fingerings, then All
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_aspect_voicings')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ChordDiagramWidget), findsNothing);
      expect(find.textContaining('Notes:'), findsWidgets);

      await tester.tap(
        find.byKey(const ValueKey<String>('charts_aspect_fingerings')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Frets:'), findsWidgets);

      await tester.tap(
        find.byKey(const ValueKey<String>('charts_aspect_all')),
      );
      await tester.pumpAndSettle();

      // Focus inside ChartsPanelView, switch to Ukulele via Alt+3, and clear search via Esc
      await tester.tap(find.byKey(const ValueKey<String>('charts_search_input')));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await waitForFinder(tester, find.text('Tuning: G C E A'));
      await tester.pumpAndSettle();
      expect(find.text('Tuning: G C E A'), findsOneWidget);

      // Clear search via Escape shortcut and search an altered Ukulele chord
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await enterSearchQuery('G7#9');
      expect(find.textContaining('chart(s) for G7#9'), findsOneWidget);

      // Save Ukulele G7#9 favorite
      await tester.tap(find.byTooltip('Save to favorites').first);
      await waitUntil(
        tester,
        () async => (await favoritesRepo.loadFavorites(
          instrument: ChordInstrument.ukulele,
        )).isNotEmpty,
        reason: 'Ukulele G7#9 favorite was not persisted to BandMoleDatabase.',
      );
      await tester.pumpAndSettle();
      expect(find.text('Favorites (1)'), findsOneWidget);

      // Clear search, enable Favorites-only + All Instruments to view both saved favorites together
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_clear_search')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_favorites_toggle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_all_instruments_toggle')),
      );
      await waitForFinder(tester, find.text('F#m7'));
      await tester.pumpAndSettle();
      expect(find.text('F#m7'), findsWidgets);
      expect(find.text('G7#9'), findsWidgets);
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_favorites_toggle')),
      );
      await tester.pumpAndSettle();

      // Toggle Left-handed mode and verify persisted setting in unified SQLite
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_left_handed_toggle')),
      );
      await waitUntil(
        tester,
        () async =>
            (await settingsRepo.getBool('song_charts_left_handed')) == true,
        reason: 'Left-handed chart setting was not persisted.',
      );
      await tester.pumpAndSettle();

      // Switch to Bass Guitar via grouped instrument picker and verify slash chord generation
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_instrument_selector')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('instrument_option_bass')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tuning: E A D G'), findsOneWidget);

      await enterSearchQuery('C/G');
      expect(find.textContaining('chart(s) for C/G'), findsOneWidget);

      // Switch to Piano / Keyboard and verify interactive keyboard diagram + polychord rendering
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_instrument_selector')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('charts_instrument_filter_input')),
        'piano',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('instrument_option_piano')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Standard Keyboard'), findsOneWidget);
      expect(find.byType(KeyboardDiagramWidget), findsWidgets);

      // Verify Phase 5 polychord (D|C), full name, forgiving alias (F6ad9 -> F6add9),
      // inversion filtering (G7 -> 3rd inversion), and Shorthand Help "Try" flow.
      await enterSearchQuery('D|C');
      expect(find.text('D major over C major (polychord)'), findsWidgets);
      expect(find.textContaining('Upper:'), findsWidgets);
      expect(find.textContaining('Lower:'), findsWidgets);

      await enterSearchQuery('F6ad9');
      expect(find.textContaining('chart(s) for F6add9'), findsOneWidget);
      expect(find.text('F major sixth added ninth'), findsWidgets);

      await enterSearchQuery('G7');
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_inversion_third')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('chart(s) for G7'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('charts_shorthand_help_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('shorthand_help_filter')),
        'half-diminished',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('shorthand_try_Bm7b5')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('chart(s) for Bm7b5'), findsOneWidget);
      expect(find.text('B half-diminished seventh'), findsWidgets);

      // Focus inside ChartsPanelView and switch back to Guitar via Alt+1 keyboard shortcut
      await tester.tap(find.byKey(const ValueKey<String>('charts_search_input')));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await waitForFinder(tester, find.text('Tuning: E A D G B E'));
      await tester.pumpAndSettle();
      expect(find.text('Tuning: E A D G B E'), findsOneWidget);

      // Switch Guitar to Drop D tuning and create a custom tuning persisted in SQLite v3
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_tuning_selector')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Drop D').last);
      await tester.pumpAndSettle();
      expect(find.text('Tuning: D A D G B E'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('charts_manage_tunings_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_tuning_name_input')),
        'Stage Custom',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_tuning_save_button')),
      );
      await waitForFinder(
        tester,
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byIcon(Icons.delete_outline),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Phase 6 & 8: Verify renamed Music Theory Studio tab, Scales & Modes + help,
      // Circle of Fifths (Sync with Open Song D) + help, and Licks custom persistence.
      expect(find.text('Music Theory Studio'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_scales')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scales_modes_view')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('scales_help_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scales_modes_help_dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('scales_help_done')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_circle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('circle_help_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('circle_of_fifths_help_dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('circle_help_done')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('circle_sync_song_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('D Major'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_licks')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('licks_add_custom_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_lick_title_input')),
        'Integration Stage Lick',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_lick_save_button')),
      );
      await tester.pumpAndSettle();
      await waitForFinder(tester, find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Integration Stage Lick'), findsOneWidget);

      // Reopen unified SQLite database from disk to verify persistence across restart
      await tester.pumpWidget(const SizedBox.shrink());
      await unifiedDb.close();
      unifiedDb = createIsolatedBandMoleDb(tempDir);
      final reopenedFavRepo = SqliteChordChartFavoritesRepository.shared(
        openDatabase: () => unifiedDb.database,
      );
      final reopenedSettings = SqliteAppSettingsRepository(
        openDatabase: () => unifiedDb.database,
      );
      final reopenedTunings = SqliteInstrumentTuningRepository.shared(
        openDatabase: () => unifiedDb.database,
      );
      final reopenedLicks = SqliteGuitarLickRepository.shared(
        openDatabase: () => unifiedDb.database,
      );

      final persistedGuitar = await reopenedFavRepo.loadFavorites(
        instrument: ChordInstrument.guitar,
      );
      final persistedUkulele = await reopenedFavRepo.loadFavorites(
        instrument: ChordInstrument.ukulele,
      );
      expect(persistedGuitar.length, 1);
      expect(persistedGuitar.single.chordName, 'F#m7');
      expect(persistedUkulele.length, 1);
      expect(persistedUkulele.single.chordName, 'G7#9');
      expect(await reopenedSettings.getBool('song_charts_left_handed'), isTrue);
      final customTunings = await reopenedTunings.loadCustomTunings(
        instrumentId: 'guitar',
      );
      expect(customTunings.map((t) => t.name), contains('Stage Custom'));
      final customLicks = await reopenedLicks.loadLicks(customOnly: true);
      expect(
        customLicks.map((l) => l.title),
        contains('Integration Stage Lick'),
      );
    },
  );
}
