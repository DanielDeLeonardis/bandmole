import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_diagram_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FailingFavoritesRepository implements ChordChartFavoritesRepository {
  bool failLoad = false;
  bool failSave = false;

  @override
  Future<bool> isFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async => false;

  @override
  Future<List<ChordChart>> loadFavorites({ChordInstrument? instrument}) async {
    if (failLoad) throw StateError('db load failed');
    return const <ChordChart>[];
  }

  @override
  Future<void> removeFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async {
    if (failSave) throw StateError('db remove failed');
  }

  @override
  Future<void> saveFavorite(ChordChart chart) async {
    if (failSave) throw StateError('db save failed');
  }
}

void main() {
  String? copiedClipboardText;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    copiedClipboardText = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedClipboardText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Widget wrapPanel(
    ChordChartFavoritesRepository repo, {
    ValueChanged<String>? onInsertChordProDefine,
  }) {
    return ProviderScope(
      overrides: [
        chordChartFavoritesRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: ChartsPanelView(
            favoritesRepository: repo,
            onInsertChordProDefine: onInsertChordProDefine,
          ),
        ),
      ),
    );
  }

  testWidgets(
    'searches chords across instruments, filters diagrams/voicings/fingerings, supports shortcuts, left-handed mode, and manages favorites',
    (tester) async {
      final repo = SharedPreferencesChordChartFavoritesRepository();
      String? insertedDefine;
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        wrapPanel(repo, onInsertChordProDefine: (d) => insertedDefine = d),
      );
      await tester.pumpAndSettle();

      // Default guitar starter set
      expect(find.text('Tuning: E A D G B E'), findsOneWidget);
      expect(find.byType(ChordDiagramWidget), findsWidgets);

      // Search altered chord (wait past 120ms debounce)
      await tester.enterText(
        find.byKey(const ValueKey<String>('charts_search_input')),
        'G7#9',
      );
      await tester.pump(const Duration(milliseconds: 160));
      await tester.pumpAndSettle();
      expect(find.textContaining('chart(s) for G7#9'), findsOneWidget);
      expect(find.text('Generated'), findsWidgets);

      // Filter to Voicings only -> diagrams hidden, voicings visible
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_aspect_voicings')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ChordDiagramWidget), findsNothing);
      expect(find.textContaining('Notes:'), findsWidgets);

      // Filter to Fingerings only -> frets/fingers visible, notes hidden
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_aspect_fingerings')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Frets:'), findsWidgets);
      expect(find.textContaining('Notes:'), findsNothing);

      // Filter to Diagrams only -> diagrams visible, frets text hidden
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_aspect_diagrams')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ChordDiagramWidget), findsWidgets);
      expect(find.textContaining('Frets:'), findsNothing);

      // Back to All
      await tester.tap(find.byKey(const ValueKey<String>('charts_aspect_all')));
      await tester.pumpAndSettle();

      // Toggle Left-handed mode and verify persistence
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_left_handed_toggle')),
      );
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(SongChartsController.leftHandedPrefKey), isTrue);

      // Insert {define} callback works
      await tester.tap(find.byTooltip('Insert ChordPro define').first);
      await tester.pump();
      expect(insertedDefine, startsWith('{define: G7#9'));

      // Favorite first chart
      await tester.tap(find.byTooltip('Save to favorites').first);
      await tester.pumpAndSettle();
      expect(find.text('Favorites (1)'), findsOneWidget);

      // Copy ChordPro define
      await tester.tap(find.byTooltip('Copy ChordPro define').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(copiedClipboardText, startsWith('{define: G7#9'));
      expect(find.text('Copied ChordPro definition.'), findsOneWidget);

      // Switch to Favorites-only view and test All instruments toggle + All voicings jump
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_favorites_toggle')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Favorites • Guitar'), findsOneWidget);
      expect(find.byType(ChordDiagramWidget), findsOneWidget);

      // Switch instrument to Ukulele -> no favorites yet for Ukulele
      await tester.tap(find.text('Ukulele'));
      await tester.pumpAndSettle();
      expect(find.text('Tuning: G C E A'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('charts_empty_favorites')),
        findsOneWidget,
      );

      // Enable All instruments favorites -> Guitar G7#9 appears with Guitar badge
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_all_instruments_toggle')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Favorites • All instruments'), findsOneWidget);
      expect(find.text('All voicings'), findsOneWidget);

      // Tap "All voicings" -> exits favorites and jumps to Guitar G7#9 voicings
      await tester.tap(find.text('All voicings'));
      await tester.pumpAndSettle();
      expect(find.text('Tuning: E A D G B E'), findsOneWidget);

      // Alt+2 switches to Bass Guitar via keyboard shortcut
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
      expect(find.text('Tuning: E A D G'), findsOneWidget);
      expect(
        prefs.getString(SongChartsController.instrumentPrefKey),
        ChordInstrument.bass.id,
      );

      // Esc clears search query
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Popular chords • Bass Guitar'), findsOneWidget);

      // Invalid chord query shows guidance message
      await tester.enterText(
        find.byKey(const ValueKey<String>('charts_search_input')),
        'H#invalid',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_invalid_query')),
        findsOneWidget,
      );
    },
  );

  testWidgets('surfaces repository errors cleanly and supports narrow screens', (
    tester,
  ) async {
    final failingRepo = _FailingFavoritesRepository()..failLoad = true;
    await tester.binding.setSurfaceSize(const Size(420, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrapPanel(failingRepo));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('charts_error_banner')),
      findsOneWidget,
    );
    expect(find.text('Unable to load saved favorite charts.'), findsOneWidget);
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('charts_error_banner')),
      findsNothing,
    );

    // Save error banner
    failingRepo
      ..failLoad = false
      ..failSave = true;
    await tester.tap(find.byTooltip('Save to favorites').first);
    await tester.pumpAndSettle();
    expect(find.text('Unable to update favorite chart.'), findsOneWidget);
  });
}
