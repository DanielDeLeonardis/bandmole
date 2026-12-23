import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/src/core/widgets/keyboard_diagram_painter.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/chordpro_palettes.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_catalog.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_diagram_widget.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_shorthand_help_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../helpers/test_app.dart';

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

  Widget wrapPanel() {
    final repo = SharedPreferencesChordChartFavoritesRepository();
    return buildTestApp(
      overrides: [
        chordChartFavoritesRepositoryProvider.overrideWithValue(repo),
      ],
      home: Scaffold(
        body: ChartsPanelView(
          favoritesRepository: repo,
          searchDebounce: Duration.zero,
        ),
      ),
    );
  }

  testWidgets(
    'ChordSearchDropdown filters by full name, alias, and symbol with keyboard navigation and displays full chord names',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(wrapPanel());
      await tester.pumpAndSettle();

      // Open dropdown when empty via browse toggle, then close with Escape.
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_dropdown_toggle')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_chord_dropdown_list')),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_chord_dropdown_list')),
        findsNothing,
      );

      // Search by English full name ("sixth added ninth") and navigate with ArrowDown/ArrowUp/Enter.
      final searchInput = find.byKey(
        const ValueKey<String>('charts_search_input'),
      );
      await tester.enterText(searchInput, 'sixth added ninth');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_chord_dropdown_list')),
        findsOneWidget,
      );
      expect(find.textContaining('major sixth added ninth'), findsWidgets);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('charts_chord_dropdown_list')),
        findsNothing,
      );
      expect(find.textContaining('major sixth added ninth'), findsWidgets);

      // Search forgiving alias F6ad9 -> canonical F6add9 + full name on chart cards.
      await tester.enterText(searchInput, 'F6ad9');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('chord_dropdown_item_F6add9')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('chart(s) for F6add9'), findsOneWidget);
      expect(find.text('F major sixth added ninth'), findsWidgets);

      // Search alias Bø -> canonical Bm7b5.
      await tester.enterText(searchInput, 'Bø');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('chord_dropdown_item_Bm7b5')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('chart(s) for Bm7b5'), findsOneWidget);
      expect(find.text('B half-diminished seventh'), findsWidgets);
    },
  );

  testWidgets(
    'Inversion filter bar filters G7 across Root/1st/2nd/3rd and hides for slash chords and polychords',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(wrapPanel());
      await tester.pumpAndSettle();

      final searchInput = find.byKey(
        const ValueKey<String>('charts_search_input'),
      );
      await tester.enterText(searchInput, 'G7');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('charts_inversion_bar')),
        findsOneWidget,
      );
      for (final filter in ChordInversionFilter.values) {
        final chip = find.byKey(
          ValueKey<String>('charts_inversion_${filter.id}'),
        );
        expect(chip, findsOneWidget);
        await tester.tap(chip);
        await tester.pumpAndSettle();
      }

      // Triad C hides 3rd inversion chip.
      await tester.enterText(searchInput, 'C');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_inversion_second')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('charts_inversion_third')),
        findsNothing,
      );

      // Polychord D|C hides inversion filter bar and displays Upper/Lower layers.
      await tester.enterText(searchInput, 'D|C');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_inversion_bar')),
        findsNothing,
      );
      expect(find.text('D major over C major (polychord)'), findsWidgets);
      expect(find.textContaining('Upper:'), findsWidgets);
      expect(find.textContaining('Lower:'), findsWidgets);
    },
  );

  testWidgets(
    'ChordShorthandHelpDialog filters categories and text, copies to clipboard, and Try loads chord into Charts',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(wrapPanel());
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('charts_shorthand_help_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chord_shorthand_help_dialog')),
        findsOneWidget,
      );

      // Exercise every category chip including All.
      for (final category in ChordCategory.values) {
        final chip = find.byKey(
          ValueKey<String>('shorthand_category_${category.id}'),
        );
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();
      }
      final allChip = find.byKey(
        const ValueKey<String>('shorthand_category_all'),
      );
      await tester.ensureVisible(allChip);
      await tester.tap(allChip);
      await tester.pumpAndSettle();

      // Empty filter match message.
      final filterInput = find.byKey(
        const ValueKey<String>('shorthand_help_filter'),
      );
      await tester.enterText(filterInput, 'zzzz_nomatch');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('shorthand_no_matches')),
        findsOneWidget,
      );

      // Filter for diminished fifth (flat five), copy Cb5, then Try G7b5.
      await tester.enterText(filterInput, 'diminished fifth');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('shorthand_copy_Cb5')),
      );
      await tester.pumpAndSettle();
      expect(copiedClipboardText, 'Cb5');
      expect(
        find.byKey(const ValueKey<String>('shorthand_copied_banner')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('shorthand_try_G7b5')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chord_shorthand_help_dialog')),
        findsNothing,
      );
      expect(find.textContaining('chart(s) for G7b5'), findsOneWidget);
      expect(
        find.text('G dominant seventh diminished fifth'),
        findsWidgets,
      );
    },
  );

  testWidgets(
    'Performance chord popover displays full chord name and polychord layers, and Editor palette exposes Shorthand Help',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        buildTestApp(
          home: const Scaffold(
            body: AutoScrollableTextWidget(
              text: '{title: Phase 5 Popover}\n[D|C]Polychord line',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('D|C'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('song_chord_popover')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('song_chord_popover_full_name')),
        findsOneWidget,
      );
      expect(find.text('D major over C major (polychord)'), findsOneWidget);
      expect(find.textContaining('Upper:'), findsOneWidget);
      expect(find.textContaining('Lower:'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Editor palette dock shorthand help callback hook.
      var helpOpened = false;
      await tester.pumpWidget(
        buildTestApp(
          home: Scaffold(
            body: ChordProPaletteDock(
              chords: const ['C', 'G'],
              usedChords: const [],
              songKey: null,
              customDirectiveNames: const [],
              globalCustomNames: const {},
              recentDirectives: const [],
              enabled: true,
              l10n: EnglishAppLocalizations(),
              onInsertChord: (_) {},
              onInsertDirective: (_, _) {},
              onAddCustomChord: () {},
              onAddCustomDirective: () {},
              onRemoveGlobalDirective: (_) {},
              onOpenShorthandHelp: () => helpOpened = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('palette_shorthand_help_chip')),
      );
      expect(helpOpened, isTrue);
    },
  );

  testWidgets(
    'Phase 5 UI renders without overflow across compact phone (320px), landscape (640x360), and ultra-wide (2560px)',
    (tester) async {
      for (final size in const [
        Size(320, 640),
        Size(640, 360),
        Size(2560, 1440),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(wrapPanel());
        await tester.pumpAndSettle();

        final searchInput = find.byKey(
          const ValueKey<String>('charts_search_input'),
        );
        await tester.enterText(searchInput, 'G7');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Dropdown on $size');

        await tester.tap(
          find.byKey(const ValueKey<String>('charts_shorthand_help_button')),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Shorthand help on $size',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('shorthand_help_close')),
        );
        await tester.pumpAndSettle();
      }
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets('ChordShorthandHelpDialog supports custom Insert label', (
    tester,
  ) async {
    String? returned;
    await tester.pumpWidget(
      buildTestApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                returned = await showDialog<String>(
                  context: context,
                  builder: (_) => ChordShorthandHelpDialog(
                    l10n: EnglishAppLocalizations(),
                    tryActionLabel: 'Insert',
                  ),
                );
              },
              child: const Text('Open Help'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Help'));
    await tester.pumpAndSettle();
    expect(find.text('Insert'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey<String>('shorthand_try_C')));
    await tester.pumpAndSettle();
    expect(returned, 'C');
  });

  testWidgets(
    'TD-25/26/27/30: 3-octave keyboard polychord, sharp-key preferFlats, catalog prompt, dropdown auto-scroll, submit, and tap-outside dismiss',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // 3-octave keyboard polychord (B|A) and sharp-key altered chord (E7b9)
      final service = ChordChartSearchService();
      final polyChart = service
          .search(query: 'B|A', instrument: ChordInstrument.piano)
          .charts
          .first;
      final sharpAltChart = service
          .search(query: 'E7b9', instrument: ChordInstrument.piano)
          .charts
          .first;

      await tester.pumpWidget(
        buildTestApp(
          home: Scaffold(
            body: Column(
              children: [
                ChordDiagramWidget(chart: polyChart),
                ChordDiagramWidget(chart: sharpAltChart),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final keyboards = tester
          .widgetList<KeyboardDiagramWidget>(find.byType(KeyboardDiagramWidget))
          .toList();
      expect(keyboards, hasLength(2));
      expect(keyboards[0].keys.any((k) => k >= 24), isTrue);
      expect(keyboards[1].preferFlats, isFalse);

      // TD-27: full-name query shows neutral catalog suggestion prompt (not red invalid error),
      // arrow keys scroll highlighted row into view, Enter/onSubmitted selects top match,
      // and tapping outside closes the open dropdown.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(wrapPanel());
      await tester.pumpAndSettle();

      final searchInput = find.byKey(
        const ValueKey<String>('charts_search_input'),
      );
      await tester.enterText(searchInput, 'diminished fifth');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_catalog_suggestion_prompt')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('charts_invalid_query')),
        findsNothing,
      );

      // Navigate deep into the list with ArrowDown to exercise scroll-into-view,
      // then wrap back with ArrowUp.
      for (var i = 0; i < 8; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
      }
      for (var i = 0; i < 9; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pump();
      }

      // Tap outside dropdown closes it via TapRegion.
      await tester.tap(find.byKey(const ValueKey<String>('charts_tuning_label')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_chord_dropdown_list')),
        findsNothing,
      );

      // Re-open with ArrowDown when closed, then submit full-name query via IME done.
      await tester.tap(searchInput);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('charts_chord_dropdown_list')),
        findsOneWidget,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_chord_dropdown_list')),
        findsNothing,
      );
      expect(find.textContaining('diminished fifth'), findsWidgets);

      // Toggle dropdown open & closed via toggle icon button.
      final toggleBtn = find.byKey(
        const ValueKey<String>('charts_dropdown_toggle'),
      );
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_chord_dropdown_list')),
        findsOneWidget,
      );
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_chord_dropdown_list')),
        findsNothing,
      );
    },
  );
}
