import 'dart:io';

import 'package:bandmole/main.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_diagram_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Release 4 searches built-in and generated charts across instruments, filters views, and persists SQLite favorites',
    (tester) async {
      if (Platform.isAndroid || Platform.isIOS) return;

      sqfliteFfiInit();
      final dbDir = await Directory.systemTemp.createTemp('bandmole_charts_it');
      addTearDown(() => dbDir.delete(recursive: true));

      SharedPreferences.setMockInitialValues({});

      SqliteChordChartFavoritesRepository createFavoritesRepo() =>
          SqliteChordChartFavoritesRepository(
            databaseFactory: databaseFactoryFfi,
            databasePath: () async =>
                '${dbDir.path}${Platform.pathSeparator}charts.db',
          );

      final firstRepo = createFavoritesRepo();
      addTearDown(firstRepo.close);

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bandMoleDatabaseProvider.overrideWithValue(null),
            chordChartFavoritesRepositoryProvider.overrideWithValue(firstRepo),
          ],
          child: const MyApp(),
        ),
      );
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
        await tester.pump(const Duration(milliseconds: 180));
        await tester.pumpAndSettle();
      }

      // Search a sharp/altered slash-capable query on Guitar (both built-in and generated)
      await enterSearchQuery('F#m7');
      expect(find.textContaining('chart(s) for F#m7'), findsOneWidget);
      expect(find.text('Built-in'), findsWidgets);
      expect(find.text('Generated'), findsWidgets);

      // Save the top F#m7 guitar chart to SQLite favorites
      await tester.tap(find.byTooltip('Save to favorites').first);
      for (var attempt = 0; attempt < 50; attempt++) {
        final favs = await firstRepo.loadFavorites(
          instrument: ChordInstrument.guitar,
        );
        await tester.pump(const Duration(milliseconds: 50));
        if (favs.isNotEmpty) break;
      }
      await tester.pumpAndSettle();
      expect(find.text('Favorites (1)'), findsOneWidget);

      // Filter to Voicings, then Fingerings, then Diagrams, then All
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

      // Switch to Ukulele and search an altered chord (generated)
      await tester.tap(find.text('Ukulele'));
      await tester.pumpAndSettle();
      expect(find.text('Tuning: G C E A'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('charts_clear_search')),
      );
      await tester.pumpAndSettle();
      await enterSearchQuery('G7#9');
      expect(find.textContaining('chart(s) for G7#9'), findsOneWidget);

      // Save Ukulele G7#9 favorite
      await tester.tap(find.byTooltip('Save to favorites').first);
      for (var attempt = 0; attempt < 50; attempt++) {
        final favs = await firstRepo.loadFavorites(
          instrument: ChordInstrument.ukulele,
        );
        await tester.pump(const Duration(milliseconds: 50));
        if (favs.isNotEmpty) break;
      }
      await tester.pumpAndSettle();
      expect(find.text('Favorites (1)'), findsOneWidget);

      // Switch to Bass Guitar and verify slash chord generation
      await tester.tap(find.text('Bass Guitar'));
      await tester.pumpAndSettle();
      expect(find.text('Tuning: E A D G'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('charts_clear_search')),
      );
      await tester.pumpAndSettle();
      await enterSearchQuery('C/G');
      expect(find.textContaining('chart(s) for C/G'), findsOneWidget);

      // Verify keyboard traversal reaches controls without throwing
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      // Reopen SQLite repository from disk to verify persistence across restart
      await firstRepo.close();
      final reopenedRepo = createFavoritesRepo();
      addTearDown(reopenedRepo.close);

      final persistedGuitar = await reopenedRepo.loadFavorites(
        instrument: ChordInstrument.guitar,
      );
      final persistedUkulele = await reopenedRepo.loadFavorites(
        instrument: ChordInstrument.ukulele,
      );
      expect(persistedGuitar.length, 1);
      expect(persistedGuitar.single.chordName, 'F#m7');
      expect(persistedUkulele.length, 1);
      expect(persistedUkulele.single.chordName, 'G7#9');
    },
  );
}
