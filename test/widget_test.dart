import 'package:bandmole/main.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_preferences_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart';
import 'package:bandmole/src/features/data_transfer/presentation/views/data_transfer_view.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/navigation/app_router.dart';
import 'package:bandmole/src/features/preferences/presentation/views/preferences_view.dart';
import 'package:bandmole/src/features/preferences/domain/app_themes.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/views/song_view.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_app.dart';

Future<void> _pumpScrollAnimation(WidgetTester tester) async {
  await tester.pump();
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('MyApp builds initial route successfully', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    await tester.pumpAndSettle();

    expect(find.text('Song Search'), findsNothing);
    expect(find.text('Songs'), findsOneWidget);
  });

  testWidgets(
    'MyApp excludes semantics at root on Windows to avoid AXTree errors',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      await tester.pumpAndSettle();

      expect(
        find.ancestor(
          of: find.byType(MaterialApp),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('Lyrics route redirects to home when song payload is missing', (
    WidgetTester tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        chordProPreferencesRepositoryProvider.overrideWithValue(
          SharedPreferencesChordProPreferencesRepository(),
        ),
        chordChartFavoritesRepositoryProvider.overrideWithValue(
          SharedPreferencesChordChartFavoritesRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MyApp()),
    );
    await tester.pumpAndSettle();

    router.go('/lyrics');
    await tester.pumpAndSettle();

    expect(find.text('Song Search'), findsNothing);
    expect(find.text('Songs'), findsOneWidget);
    expect(find.byType(SongView), findsNothing);

    router.go('/editor');
    await tester.pumpAndSettle();
    expect(find.text('Songs'), findsOneWidget);

    // Valid /lyrics payload applies ChordPro scroll_speed and defaults to 5 for plain text
    router.push(
      '/lyrics',
      extra: Song(
        file: const SongFile(path: 'demo.chopro'),
        text: '{scroll_speed: 14}\n[C]Hello',
        isMalformed: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SongView), findsOneWidget);
    expect(find.text('14', skipOffstage: false), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();

    router.push(
      '/lyrics',
      extra: Song(
        file: const SongFile(path: 'plain.txt'),
        text: '{scroll_speed: 19}\nPlain text',
        isMalformed: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('5', skipOffstage: false), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();

    // Valid /editor payload opens ChordProEditorView
    router.push(
      '/editor',
      extra: const ChordProEditorRequest(rootDirectory: 'test-library'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ChordProEditorView), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();

    // /charts opens ChartsPanelView
    router.push('/charts');
    await tester.pumpAndSettle();
    expect(find.byType(ChartsPanelView), findsOneWidget);
  });

  testWidgets('SongView renders lyrics and control buttons', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: buildLocalizedMaterialApp(
          home: const SongView(text: 'Sample song lyrics text line 1\nLine 2'),
        ),
      ),
    );

    expect(find.text('Song panel'), findsNothing);
    expect(find.text('Sample song lyrics text line 1\nLine 2'), findsOneWidget);
    expect(find.byIcon(Icons.text_increase), findsOneWidget);
    expect(find.byIcon(Icons.text_decrease), findsOneWidget);
    expect(find.byIcon(Icons.add_circle_outline), findsOneWidget);
    expect(find.byIcon(Icons.remove_circle_outline), findsOneWidget);
    expect(find.byIcon(Icons.restart_alt), findsOneWidget);
  });

  testWidgets(
    'SongView keeps the full control rail reachable without scrolling',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(400, 500));
      final longLyrics = List.generate(
        25,
        (index) => 'Song Line $index',
      ).join('\n');

      await tester.pumpWidget(
        ProviderScope(
          child: buildLocalizedMaterialApp(home: SongView(text: longLyrics)),
        ),
      );
      await tester.pumpAndSettle();

      final decreaseSpeedButton = find.byIcon(Icons.fast_rewind);
      expect(
        tester.getRect(decreaseSpeedButton).bottom,
        lessThanOrEqualTo(500),
      );
      await tester.tap(decreaseSpeedButton);
      await tester.pump();
      expect(find.text('4'), findsOneWidget);
    },
  );

  testWidgets('SongView control buttons use the selected primary theme color', (
    WidgetTester tester,
  ) async {
    final theme = appThemeData[AppTheme.light]!;
    await tester.pumpWidget(
      ProviderScope(
        child: buildLocalizedMaterialApp(
          theme: theme,
          home: const SongView(text: 'Lyrics'),
        ),
      ),
    );

    final playButton = tester.widget<FilledButton>(
      find.widgetWithIcon(FilledButton, Icons.play_arrow),
    );
    expect(
      playButton.style?.backgroundColor?.resolve(<WidgetState>{}),
      theme.colorScheme.primary,
    );
  });

  testWidgets('SongView adapts to narrow and wide viewports cleanly', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(420, 700));
    await tester.pumpWidget(
      ProviderScope(
        child: buildLocalizedMaterialApp(
          home: const SongView(text: 'Line 1\nLine 2'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('song_controls_bottom_bar')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('song_controls_rail')),
      findsNothing,
    );

    await tester.binding.setSurfaceSize(const Size(800, 700));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('song_controls_rail')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('song_controls_bottom_bar')),
      findsNothing,
    );
  });

  testWidgets('SongView disables transpose controls when unsupported', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: buildLocalizedMaterialApp(
          home: const SongView(
            text: 'Sample song lyrics text line 1\nLine 2',
            canTranspose: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final transposeDownButton = find.widgetWithIcon(
      FilledButton,
      Icons.remove_circle_outline,
    );
    final transposeResetButton = find.widgetWithIcon(
      FilledButton,
      Icons.restart_alt,
    );
    final transposeUpButton = find.widgetWithIcon(
      FilledButton,
      Icons.add_circle_outline,
    );

    expect(
      tester.widget<FilledButton>(transposeDownButton).onPressed,
      isNull,
    );
    expect(
      tester.widget<FilledButton>(transposeResetButton).onPressed,
      isNull,
    );
    expect(tester.widget<FilledButton>(transposeUpButton).onPressed, isNull);
  });

  testWidgets(
    'SongView allows consecutive font size and scroll speed adjustments',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(400, 500));

      final longLyrics = List.generate(25, (i) => 'Song Line $i').join('\n');

      await tester.pumpWidget(
        ProviderScope(
          child: buildLocalizedMaterialApp(home: SongView(text: longLyrics)),
        ),
      );
      await tester.pumpAndSettle();

      // Initial values: font size 18, scroll speed 5
      expect(find.text('18', skipOffstage: false), findsOneWidget);
      expect(find.text('5', skipOffstage: false), findsOneWidget);

      // Tap increase font size multiple times
      await tester.tap(find.byIcon(Icons.text_increase));
      await tester.pumpAndSettle();
      expect(find.text('19', skipOffstage: false), findsOneWidget);

      await tester.tap(find.byIcon(Icons.text_increase));
      await tester.pumpAndSettle();
      expect(find.text('20', skipOffstage: false), findsOneWidget);

      await tester.tap(find.byIcon(Icons.text_increase));
      await tester.pumpAndSettle();
      expect(find.text('21', skipOffstage: false), findsOneWidget);

      // Tap decrease font size multiple times
      await tester.tap(find.byIcon(Icons.text_decrease));
      await tester.pumpAndSettle();
      expect(find.text('20', skipOffstage: false), findsOneWidget);

      await tester.tap(find.byIcon(Icons.text_decrease));
      await tester.pumpAndSettle();
      expect(find.text('19', skipOffstage: false), findsOneWidget);

      // Tap increase scroll speed multiple times
      await tester.ensureVisible(find.byIcon(Icons.fast_forward));
      await tester.tap(find.byIcon(Icons.fast_forward));
      await tester.pump();
      expect(find.text('6', skipOffstage: false), findsOneWidget);

      await tester.tap(find.byIcon(Icons.fast_forward));
      await tester.pump();
      expect(find.text('7', skipOffstage: false), findsOneWidget);

      // Tap decrease scroll speed multiple times
      await tester.ensureVisible(find.byIcon(Icons.fast_rewind));
      await tester.tap(find.byIcon(Icons.fast_rewind));
      await tester.pump();
      expect(find.text('6', skipOffstage: false), findsOneWidget);

      await tester.tap(find.byIcon(Icons.fast_rewind));
      await tester.pump();
      expect(find.text('5', skipOffstage: false), findsOneWidget);
    },
  );

  testWidgets(
    'SongView disables scroll speed buttons when text fits on screen',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(400, 2200));

      await tester.pumpWidget(
        ProviderScope(
          child: buildLocalizedMaterialApp(
            home: const SongView(text: 'Short lyric line'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final increaseScrollSpeedButton = find.widgetWithIcon(
        FilledButton,
        Icons.fast_forward,
      );
      final decreaseScrollSpeedButton = find.widgetWithIcon(
        FilledButton,
        Icons.fast_rewind,
      );

      expect(
        tester.widget<FilledButton>(increaseScrollSpeedButton).onPressed,
        isNull,
      );
      expect(
        tester.widget<FilledButton>(decreaseScrollSpeedButton).onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'SongView updates scroll speed buttons after resizing the screen',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final longLyrics = List.generate(25, (i) => 'Song Line $i').join('\n');

      await tester.binding.setSurfaceSize(const Size(400, 700));
      await tester.pumpWidget(
        ProviderScope(
          child: buildLocalizedMaterialApp(home: SongView(text: longLyrics)),
        ),
      );
      await tester.pumpAndSettle();

      final increaseScrollSpeedButton = find.widgetWithIcon(
        FilledButton,
        Icons.fast_forward,
      );
      final decreaseScrollSpeedButton = find.widgetWithIcon(
        FilledButton,
        Icons.fast_rewind,
      );

      expect(
        tester.widget<FilledButton>(increaseScrollSpeedButton).onPressed,
        isNotNull,
      );
      expect(
        tester.widget<FilledButton>(decreaseScrollSpeedButton).onPressed,
        isNotNull,
      );

      await tester.binding.setSurfaceSize(const Size(400, 2200));
      await tester.pumpAndSettle();

      expect(
        tester.widget<FilledButton>(increaseScrollSpeedButton).onPressed,
        isNull,
      );
      expect(
        tester.widget<FilledButton>(decreaseScrollSpeedButton).onPressed,
        isNull,
      );

      await tester.binding.setSurfaceSize(const Size(400, 700));
      await tester.pumpAndSettle();

      expect(
        tester.widget<FilledButton>(increaseScrollSpeedButton).onPressed,
        isNotNull,
      );
      expect(
        tester.widget<FilledButton>(decreaseScrollSpeedButton).onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('SongView start and stop scrolling toggle', (
    WidgetTester tester,
  ) async {
    final longLyrics = List.generate(25, (i) => 'Song Line $i').join('\n');
    await tester.pumpWidget(
      ProviderScope(
        child: buildLocalizedMaterialApp(home: SongView(text: longLyrics)),
      ),
    );
    await tester.pumpAndSettle();

    // Initially play_arrow icon is visible
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);

    // Tap start scrolling
    await tester.ensureVisible(find.byIcon(Icons.play_arrow));
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pump();
    expect(find.byIcon(Icons.stop), findsOneWidget);

    // Tap stop scrolling
    await tester.ensureVisible(find.byIcon(Icons.stop));
    await tester.tap(find.byIcon(Icons.stop));
    await tester.pump();
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
  });

  testWidgets('SongView default scroll speed moves lyrics at a moderate rate', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(400, 500));
    final longLyrics = List.generate(
      100,
      (index) => 'Song Line $index',
    ).join('\n');

    await tester.pumpWidget(
      ProviderScope(
        child: buildLocalizedMaterialApp(home: SongView(text: longLyrics)),
      ),
    );
    await tester.pumpAndSettle();

    final lyricsScrollable = find.descendant(
      of: find.byType(AutoScrollableTextWidget),
      matching: find.byType(Scrollable),
    );
    final scrollPosition = tester.state<ScrollableState>(lyricsScrollable);
    expect(find.text('5', skipOffstage: false), findsOneWidget);

    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(scrollPosition.position.pixels, greaterThan(0));
    expect(scrollPosition.position.pixels, lessThanOrEqualTo(30));
  });

  testWidgets('SongView go to end and go to start buttons work correctly', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(400, 500));

    final longLyrics = List.generate(25, (i) => 'Song Line $i').join('\n');
    await tester.pumpWidget(
      ProviderScope(
        child: buildLocalizedMaterialApp(home: SongView(text: longLyrics)),
      ),
    );
    await tester.pumpAndSettle();

    final goToEndFinder = find.widgetWithIcon(FilledButton, Icons.skip_next);
    final goToStartFinder = find.widgetWithIcon(
      FilledButton,
      Icons.skip_previous,
    );

    // Initially at start: "Go to start" should be disabled, "Go to end" enabled
    expect(tester.widget<FilledButton>(goToStartFinder).onPressed, isNull);
    expect(tester.widget<FilledButton>(goToEndFinder).onPressed, isNotNull);

    // Tap "Go to end"
    await tester.ensureVisible(goToEndFinder);
    await tester.tap(goToEndFinder);
    await _pumpScrollAnimation(tester);

    // Now at end: "Go to end" should be disabled, "Go to start" enabled
    expect(tester.widget<FilledButton>(goToEndFinder).onPressed, isNull);
    expect(tester.widget<FilledButton>(goToStartFinder).onPressed, isNotNull);

    // Tap "Go to start"
    await tester.ensureVisible(goToStartFinder);
    await tester.tap(goToStartFinder);
    await _pumpScrollAnimation(tester);

    // Back at start: "Go to start" disabled, "Go to end" enabled
    expect(tester.widget<FilledButton>(goToStartFinder).onPressed, isNull);
    expect(tester.widget<FilledButton>(goToEndFinder).onPressed, isNotNull);
  });

  testWidgets('SongView go to start stops active scrolling', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(400, 500));

    final longLyrics = List.generate(25, (i) => 'Song Line $i').join('\n');
    await tester.pumpWidget(
      ProviderScope(
        child: buildLocalizedMaterialApp(home: SongView(text: longLyrics)),
      ),
    );
    await tester.pumpAndSettle();

    // Start scrolling
    await tester.ensureVisible(find.byIcon(Icons.play_arrow));
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pump();
    expect(find.byIcon(Icons.stop), findsOneWidget);

    // Advance time slightly so it has scrolled down
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();

    final goToStartFinder = find.widgetWithIcon(
      FilledButton,
      Icons.skip_previous,
    );
    expect(tester.widget<FilledButton>(goToStartFinder).onPressed, isNotNull);

    // Tap "Go to start"
    await tester.ensureVisible(goToStartFinder);
    await tester.tap(goToStartFinder);
    await _pumpScrollAnimation(tester);

    // Scrolling should be stopped (play_arrow icon) and at start
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    expect(tester.widget<FilledButton>(goToStartFinder).onPressed, isNull);
  });

  testWidgets('SongView transposes up, down, resets, and scrolls side rail on short viewports', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(900, 300));
    const chordSong = '''
{title: Transpose Example}
{start_of_verse}
[Bb]Hello [F]world
''';

    await tester.pumpWidget(
      buildTestApp(home: const SongView(text: chordSong)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Transpose Example'), findsOneWidget);
    expect(find.text('Bb'), findsOneWidget);
    expect(find.text('B'), findsNothing);

    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
    expect(find.text('Bb'), findsNothing);

    await tester.tap(find.byIcon(Icons.restart_alt));
    await tester.pumpAndSettle();
    expect(find.text('Bb'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.remove_circle_outline));
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('PreferenceView displays simplified dark mode toggle and opens Backup & Restore via Navigator fallback', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildTestApp(home: const PreferenceView()));
    await tester.pumpAndSettle();

    expect(find.text('Preferences'), findsOneWidget);
    final darkSwitch = find.byKey(
      const ValueKey<String>('pref_dark_mode_switch'),
    );
    expect(darkSwitch, findsOneWidget);
    expect(tester.widget<SwitchListTile>(darkSwitch).value, isTrue);

    await tester.tap(darkSwitch);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(darkSwitch).value, isFalse);

    // Without GoRouter in the tree, tapping Backup & Restore falls back to Navigator.push.
    await tester.tap(
      find.byKey(const ValueKey<String>('pref_open_data_transfer')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DataTransferView), findsOneWidget);
  });
}
