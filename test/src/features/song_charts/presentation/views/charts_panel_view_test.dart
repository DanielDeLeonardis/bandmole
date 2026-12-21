import 'dart:async';

import 'package:bandmole/src/core/domain/app_settings_repository.dart';
import 'package:bandmole/src/core/providers/app_settings_provider.dart';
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

import '../../../../../helpers/test_app.dart';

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
    Duration searchDebounce = const Duration(milliseconds: 120),
  }) {
    return buildTestApp(
      overrides: [
        chordChartFavoritesRepositoryProvider.overrideWithValue(repo),
      ],
      home: Scaffold(
        body: ChartsPanelView(
          favoritesRepository: repo,
          onInsertChordProDefine: onInsertChordProDefine,
          searchDebounce: searchDebounce,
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
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_instrument_selector')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('instrument_option_ukulele')),
      );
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

  test('SongChartsController handles persisted instrument, settings errors, race discard, favorites filtering, and unfavoriting', () async {
    SharedPreferences.setMockInitialValues({
      SongChartsController.instrumentPrefKey: 'ukulele',
      SongChartsController.leftHandedPrefKey: true,
    });
    final favRepo = SharedPreferencesChordChartFavoritesRepository();
    final container = ProviderContainer(
      overrides: [
        chordChartFavoritesRepositoryProvider.overrideWithValue(favRepo),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(songChartsControllerProvider.notifier);
    await notifier.initialize();
    expect(container.read(songChartsControllerProvider).instrument, ChordInstrument.ukulele);
    expect(container.read(songChartsControllerProvider).leftHanded, isTrue);

    // Save favorite, look up via favoriteForChord, filter favorites with query, toggle all-instruments off, and unfavorite.
    notifier.setQuery('C');
    final cChart = container.read(songChartsControllerProvider).visibleCharts.first;
    await notifier.toggleFavorite(cChart);
    expect(
      container
          .read(songChartsControllerProvider)
          .favoriteForChord('C', ChordInstrument.ukulele)
          ?.id,
      cChart.id,
    );
    notifier.setShowFavoritesOnly(true);
    notifier.setQuery('C');
    expect(container.read(songChartsControllerProvider).visibleCharts, hasLength(1));
    notifier.setQuery('F#dim7');
    expect(container.read(songChartsControllerProvider).visibleCharts, isEmpty);
    await notifier.setShowAllInstrumentsFavorites(true);
    notifier.setShowFavoritesOnly(false);
    expect(container.read(songChartsControllerProvider).showAllInstrumentsFavorites, isFalse);
    await notifier.toggleFavorite(cChart);
    expect(container.read(songChartsControllerProvider).favorites, isEmpty);

    // Mid-flight instrument switch discards stale loadFavorites response.
    final completer = Completer<List<ChordChart>>();
    final slowRepo = _CompleterFavoritesRepository(completer);
    final raceContainer = ProviderContainer(
      overrides: [
        chordChartFavoritesRepositoryProvider.overrideWithValue(slowRepo),
        appSettingsRepositoryProvider.overrideWithValue(_ThrowingSettingsRepo()),
      ],
    );
    addTearDown(raceContainer.dispose);
    final raceNotifier = raceContainer.read(songChartsControllerProvider.notifier);
    await raceNotifier.initialize(); // tolerates throwing settings repo
    final staleLoad = raceNotifier.loadFavorites();
    await raceNotifier.setInstrument(ChordInstrument.bass); // tolerates throwing settings repo
    await raceNotifier.setLeftHanded(true); // tolerates throwing settings repo
    completer.complete([cChart]);
    await staleLoad;
    expect(raceContainer.read(songChartsControllerProvider).instrument, ChordInstrument.bass);
    expect(raceContainer.read(songChartsControllerProvider).favorites, isEmpty);
  });

  testWidgets('ChartsPanelView exercises debounce timer, voicing labels, Ctrl+F/Alt+1/Alt+3 shortcuts, favorites no-results, and unmount safety', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repo = SharedPreferencesChordChartFavoritesRepository();
    await tester.pumpWidget(
      wrapPanel(repo, searchDebounce: const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    // Debounced search executes after timer expires.
    final searchField = find.byKey(const ValueKey<String>('charts_search_input'));
    await tester.enterText(searchField, 'D/F#');
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pumpAndSettle();
    expect(find.textContaining('chart(s) for D/F#'), findsOneWidget);

    // Exercise additional voicing labels (openRock, compactOpen, inversion/slashVoicing).
    for (final q in const ['G', 'F', 'C/G']) {
      await tester.enterText(searchField, q);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining('chart(s) for $q'), findsOneWidget);
    }

    // Save a favorite, enable Favorites-only with non-matching query -> charts_empty_favorites.
    await tester.tap(find.byTooltip('Save to favorites').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('charts_favorites_toggle')));
    await tester.pumpAndSettle();
    await tester.enterText(searchField, 'Bbmaj13');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('charts_empty_favorites')),
      findsOneWidget,
    );

    // Keyboard shortcuts: Ctrl+F focuses search, Alt+3 (Ukulele), Alt+1 (Guitar).
    await tester.tap(searchField);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(find.text('Tuning: G C E A'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(find.text('Tuning: E A D G B E'), findsOneWidget);

    // Unmount with pending debounce timer disposes cleanly.
    await tester.enterText(searchField, 'Am');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });

  test(
    'SongChartsController exits cleanly if container is disposed mid-async',
    () async {
      final getStringCompleter = Completer<String?>();
      final setStringCompleter = Completer<void>();
      final loadCompleter = Completer<List<ChordChart>>();
      final saveCompleter = Completer<void>();

      final settings = _DeferredSettingsRepo(
        getStringCompleter: getStringCompleter,
        setStringCompleter: setStringCompleter,
      );
      final favRepo = _DeferredFavoritesRepo(
        loadCompleter: loadCompleter,
        saveCompleter: saveCompleter,
      );

      final initContainer = ProviderContainer(
        overrides: [
          appSettingsRepositoryProvider.overrideWithValue(settings),
          chordChartFavoritesRepositoryProvider.overrideWithValue(favRepo),
        ],
      );
      final initFuture = initContainer
          .read(songChartsControllerProvider.notifier)
          .initialize();
      initContainer.dispose();
      getStringCompleter.complete('guitar');
      await initFuture;

      final switchContainer = ProviderContainer(
        overrides: [
          appSettingsRepositoryProvider.overrideWithValue(settings),
          chordChartFavoritesRepositoryProvider.overrideWithValue(favRepo),
        ],
      );
      final switchFuture = switchContainer
          .read(songChartsControllerProvider.notifier)
          .setInstrument(ChordInstrument.ukulele);
      switchContainer.dispose();
      setStringCompleter.complete();
      await switchFuture;

      final loadContainer = ProviderContainer(
        overrides: [
          chordChartFavoritesRepositoryProvider.overrideWithValue(favRepo),
        ],
      );
      final loadFuture = loadContainer
          .read(songChartsControllerProvider.notifier)
          .loadFavorites();
      loadContainer.dispose();
      loadCompleter.complete(const <ChordChart>[]);
      await loadFuture;

      final loadErrCompleter = Completer<List<ChordChart>>();
      final loadErrContainer = ProviderContainer(
        overrides: [
          chordChartFavoritesRepositoryProvider.overrideWithValue(
            _DeferredFavoritesRepo(
              loadCompleter: loadErrCompleter,
              saveCompleter: Completer<void>()..complete(),
            ),
          ),
        ],
      );
      final loadErrFuture = loadErrContainer
          .read(songChartsControllerProvider.notifier)
          .loadFavorites();
      loadErrContainer.dispose();
      loadErrCompleter.completeError(StateError('db closed'));
      await loadErrFuture;

      final toggleContainer = ProviderContainer(
        overrides: [
          chordChartFavoritesRepositoryProvider.overrideWithValue(favRepo),
        ],
      );
      final sampleChart = toggleContainer
          .read(songChartsControllerProvider)
          .searchResult
          .charts
          .first;
      final toggleFuture = toggleContainer
          .read(songChartsControllerProvider.notifier)
          .toggleFavorite(sampleChart);
      toggleContainer.dispose();
      saveCompleter.complete();
      await toggleFuture;
    },
  );
}

class _DeferredSettingsRepo implements AppSettingsRepository {
  _DeferredSettingsRepo({
    required this.getStringCompleter,
    required this.setStringCompleter,
  });

  final Completer<String?> getStringCompleter;
  final Completer<void> setStringCompleter;

  @override
  Future<bool?> getBool(String key) async => false;
  @override
  Future<double?> getDouble(String key) async => null;
  @override
  Future<int?> getInt(String key) async => null;
  @override
  Future<String?> getString(String key) => getStringCompleter.future;
  @override
  Future<List<String>?> getStringList(String key) async => null;
  @override
  Future<void> remove(String key) async {}
  @override
  Future<void> setBool(String key, bool value) async {}
  @override
  Future<void> setDouble(String key, double value) async {}
  @override
  Future<void> setInt(String key, int value) async {}
  @override
  Future<void> setString(String key, String value) => setStringCompleter.future;
  @override
  Future<void> setStringList(String key, List<String> value) async {}
}

class _DeferredFavoritesRepo implements ChordChartFavoritesRepository {
  _DeferredFavoritesRepo({
    required this.loadCompleter,
    required this.saveCompleter,
  });

  final Completer<List<ChordChart>> loadCompleter;
  final Completer<void> saveCompleter;

  @override
  Future<bool> isFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async => false;

  @override
  Future<List<ChordChart>> loadFavorites({ChordInstrument? instrument}) =>
      loadCompleter.future;

  @override
  Future<void> removeFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async {}

  @override
  Future<void> saveFavorite(ChordChart chart) => saveCompleter.future;
}

class _CompleterFavoritesRepository implements ChordChartFavoritesRepository {
  _CompleterFavoritesRepository(this.completer);
  final Completer<List<ChordChart>> completer;
  var _calls = 0;

  @override
  Future<bool> isFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async => false;

  @override
  Future<List<ChordChart>> loadFavorites({ChordInstrument? instrument}) async {
    _calls++;
    if (_calls == 2) return completer.future;
    return const <ChordChart>[];
  }

  @override
  Future<void> removeFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async {}

  @override
  Future<void> saveFavorite(ChordChart chart) async {}
}

class _ThrowingSettingsRepo implements AppSettingsRepository {
  @override
  Future<bool?> getBool(String key) async => throw StateError('settings error');
  @override
  Future<double?> getDouble(String key) async => throw StateError('settings error');
  @override
  Future<int?> getInt(String key) async => throw StateError('settings error');
  @override
  Future<String?> getString(String key) async => throw StateError('settings error');
  @override
  Future<List<String>?> getStringList(String key) async => throw StateError('settings error');
  @override
  Future<void> remove(String key) async => throw StateError('settings error');
  @override
  Future<void> setBool(String key, bool value) async => throw StateError('settings error');
  @override
  Future<void> setDouble(String key, double value) async => throw StateError('settings error');
  @override
  Future<void> setInt(String key, int value) async => throw StateError('settings error');
  @override
  Future<void> setString(String key, String value) async => throw StateError('settings error');
  @override
  Future<void> setStringList(String key, List<String> value) async => throw StateError('settings error');
}
