import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../helpers/test_app.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Scales & Modes help dialog opens, filters by category and search query, and closes cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        buildTestApp(
          home: Scaffold(
            body: ChartsPanelView(
              favoritesRepository:
                  SharedPreferencesChordChartFavoritesRepository(),
              searchDebounce: Duration.zero,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_scales')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('scales_help_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scales_modes_help_dialog')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('scales_help_item_diatonic')),
        findsOneWidget,
      );

      // Filter by category (Relationships -> shows Parallel/Relative/Characteristic, hides Diatonic)
      await tester.tap(
        find.byKey(const ValueKey<String>('scales_help_category_relationships')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scales_help_item_relative')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('scales_help_item_diatonic')),
        findsNothing,
      );

      // Reset to All and search by keyword
      await tester.tap(
        find.byKey(const ValueKey<String>('scales_help_category_all')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('scales_help_filter')),
        'position box',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scales_help_item_position_boxes')),
        findsOneWidget,
      );

      // Non-matching filter shows empty state, then clear restores items
      await tester.enterText(
        find.byKey(const ValueKey<String>('scales_help_filter')),
        'zzzz_no_topic',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scales_help_no_matches')),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.clear).first);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scales_help_item_diatonic')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey<String>('scales_help_done')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scales_modes_help_dialog')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Circle of Fifths help dialog opens, filters by category and search query, and closes cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        buildTestApp(
          home: Scaffold(
            body: ChartsPanelView(
              activeSongKey: 'G',
              favoritesRepository:
                  SharedPreferencesChordChartFavoritesRepository(),
              searchDebounce: Duration.zero,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_circle')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('circle_help_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('circle_of_fifths_help_dialog')),
        findsOneWidget,
      );

      // Filter by Key Relationships category -> Dominant & Relative visible
      await tester.tap(
        find.byKey(const ValueKey<String>('circle_help_category_relationships')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('circle_help_item_dominant')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('circle_help_item_relative')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('circle_help_item_wheel')),
        findsNothing,
      );

      // Reset to All and search for enharmonic
      await tester.tap(
        find.byKey(const ValueKey<String>('circle_help_category_all')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('circle_help_filter')),
        'enharmonic',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('circle_help_item_enharmonic')),
        findsOneWidget,
      );

      // Non-matching query shows empty message, then clear restores items
      await tester.enterText(
        find.byKey(const ValueKey<String>('circle_help_filter')),
        'zzzz_no_topic',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('circle_help_no_matches')),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.clear).first);
      await tester.pumpAndSettle();

      // Close via top-right close button
      await tester.tap(find.byKey(const ValueKey<String>('circle_help_close')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('circle_of_fifths_help_dialog')),
        findsNothing,
      );
    },
  );
}
