import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/song_text_renderer.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_diagram_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('AutoScrollableTextWidget handles scrolling commands and text updates', (
    WidgetTester tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final longText = List.generate(200, (index) => 'Verse line $index').join('\n');
    final scrollableFinder = find.descendant(
      of: find.byType(AutoScrollableTextWidget),
      matching: find.byType(Scrollable),
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 160,
              child: AutoScrollableTextWidget(text: longText),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final renderer = tester.widget<SongTextRenderer>(find.byType(SongTextRenderer));
    expect(renderer.allowMultiColumnLayout, isFalse);

    ScrollableState scrollableState() =>
        tester.state<ScrollableState>(scrollableFinder);

    expect(
      scrollableState().position.maxScrollExtent,
      greaterThan(0),
    );

    final notifier = container.read(autoScrollableTextProvider.notifier);
    notifier.setIsScrolling(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(container.read(autoScrollableTextProvider).isScrolling, isTrue);

    notifier.increaseScrollSpeed();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(container.read(autoScrollableTextProvider).scrollSpeed, 6);

    scrollableState().position.jumpTo(scrollableState().position.maxScrollExtent);
    await tester.pump();
    expect(scrollableState().position.pixels, greaterThan(0));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 160,
              child: AutoScrollableTextWidget(text: '$longText\nFinal line'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(scrollableState().position.pixels, 0);
  });

  testWidgets('AutoScrollableTextWidget opens chord diagram popover when tapping a chord', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chordChartFavoritesRepositoryProvider.overrideWithValue(
            SharedPreferencesChordChartFavoritesRepository(),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AutoScrollableTextWidget(text: '[G]Amazing [C]Grace'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('G'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('song_chord_popover')),
      findsOneWidget,
    );
    expect(find.byType(ChordDiagramWidget), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('song_chord_popover_favorite')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('song_chord_popover')),
      findsNothing,
    );
  });
}
