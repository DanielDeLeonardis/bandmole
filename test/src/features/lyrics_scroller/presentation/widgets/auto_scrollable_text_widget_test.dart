import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/song_text_renderer.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_diagram_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../helpers/test_app.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'AutoScrollableTextWidget scrolls lyrics, halts on user drag, handles end-of-song scroll, and resets on text update',
    (WidgetTester tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final longText = List.generate(
        200,
        (index) => '[C]Verse line $index',
      ).join('\n');
      final scrollableFinder = find.descendant(
        of: find.byType(AutoScrollableTextWidget),
        matching: find.byType(Scrollable),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: buildLocalizedMaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 160,
                child: AutoScrollableTextWidget(text: longText),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final renderer = tester.widget<SongTextRenderer>(
        find.byType(SongTextRenderer),
      );
      expect(renderer.allowMultiColumnLayout, isFalse);

      ScrollableState scrollableState() =>
          tester.state<ScrollableState>(scrollableFinder);

      expect(scrollableState().position.maxScrollExtent, greaterThan(0));

      final notifier = container.read(autoScrollableTextProvider.notifier);
      notifier.setIsScrolling(true);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(container.read(autoScrollableTextProvider).isScrolling, isTrue);
      expect(scrollableState().position.pixels, greaterThan(0));

      // Release 4 invariant: chord popovers stay disabled while actively scrolling.
      await tester.tap(find.text('C').first, warnIfMissed: false);
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('song_chord_popover')),
        findsNothing,
      );

      notifier.increaseScrollSpeed();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(container.read(autoScrollableTextProvider).scrollSpeed, 6);

      // User drag stops active auto-scrolling via UserScrollNotification.
      await tester.drag(scrollableFinder, const Offset(0, -40));
      await tester.pumpAndSettle();
      expect(container.read(autoScrollableTextProvider).isScrolling, isFalse);

      // Jumping to the end and attempting to start scrolling exits immediately (remaining <= 0).
      scrollableState().position.jumpTo(
        scrollableState().position.maxScrollExtent,
      );
      await tester.pump();
      expect(scrollableState().position.pixels, greaterThan(0));
      notifier.setIsScrolling(true);
      await tester.pump();
      expect(
        scrollableState().position.pixels,
        scrollableState().position.maxScrollExtent,
      );
      notifier.setIsScrolling(false);
      await tester.pump();

      // Updating song text resets scroll position to top.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: buildLocalizedMaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 160,
                child: AutoScrollableTextWidget(text: '$longText\nFinal line'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(scrollableState().position.pixels, 0);

      // Unmounting while auto-scrolling disposes cleanly without throwing.
      notifier.setIsScrolling(true);
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'AutoScrollableTextWidget opens chord diagram popover, persists favorites, and ignores unparseable chords',
    (WidgetTester tester) async {
      final favoritesRepo = SharedPreferencesChordChartFavoritesRepository();
      await tester.pumpWidget(
        buildTestApp(
          overrides: [
            chordChartFavoritesRepositoryProvider.overrideWithValue(
              favoritesRepo,
            ),
          ],
          home: const Scaffold(
            body: AutoScrollableTextWidget(
              text: '[G]Amazing [N.C.]Silence [C]Grace',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Unparseable chord token returns early without opening popover.
      await tester.tap(find.text('N.C.'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('song_chord_popover')),
        findsNothing,
      );

      await tester.tap(find.text('G'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('song_chord_popover')),
        findsOneWidget,
      );
      expect(find.byType(ChordDiagramWidget), findsOneWidget);

      final favButton = find.byKey(
        const ValueKey<String>('song_chord_popover_favorite'),
      );
      expect(
        find.descendant(of: favButton, matching: find.byIcon(Icons.star_border)),
        findsOneWidget,
      );

      await tester.tap(favButton);
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: favButton, matching: find.byIcon(Icons.star)),
        findsOneWidget,
      );
      final saved = await favoritesRepo.loadFavorites(
        instrument: ChordInstrument.guitar,
      );
      expect(saved.map((c) => c.chordName), contains('G'));

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('song_chord_popover')),
        findsNothing,
      );
    },
  );
}
