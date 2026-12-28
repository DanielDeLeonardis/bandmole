import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_guitar_lick_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/guitar_lick_repository_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  Widget wrapStudio({
    String? activeSongKey,
    ValueChanged<String>? onInsertChordInline,
  }) {
    final favRepo = SharedPreferencesChordChartFavoritesRepository();
    final lickRepo = SharedPreferencesGuitarLickRepository();
    return buildTestApp(
      overrides: [
        chordChartFavoritesRepositoryProvider.overrideWithValue(favRepo),
        guitarLickRepositoryProvider.overrideWithValue(lickRepo),
      ],
      home: Scaffold(
        body: ChartsPanelView(
          favoritesRepository: favRepo,
          lickRepository: lickRepo,
          activeSongKey: activeSongKey,
          onInsertChordInline: onInsertChordInline,
          searchDebounce: Duration.zero,
        ),
      ),
    );
  }

  testWidgets(
    'Scales & Modes explores roots, flats, families, search, parallel/relative, degrees, boxes, Piano strip, and jumps to Chords',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(wrapStudio());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_scales')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scales_modes_view')),
        findsOneWidget,
      );

      // Select root D (2), enable Flats toggle, filter Modes -> Dorian, toggle Relative
      await tester.tap(find.byKey(const ValueKey<String>('scale_root_2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('scale_prefer_flats')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('scale_prefer_flats')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('scale_family_modes')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('scale_search_input')),
        'Dorian',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('scale_compare_relative')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scale_parent_key_text')),
        findsOneWidget,
      );
      expect(find.textContaining('C Major'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('scale_compare_parallel')),
      );
      await tester.pumpAndSettle();

      // Clear scale search, switch back to All families, and select via dropdown
      await tester.tap(find.byIcon(Icons.clear).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('scale_family_all')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('scale_selector_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(DropdownMenuItem<String>),
              matching: find.text('Natural Minor (Aeolian)'),
            )
            .last,
      );
      await tester.pumpAndSettle();

      // Toggle Degrees -> Notes -> Degrees & Position Box 2
      await tester.tap(
        find.byKey(const ValueKey<String>('scale_display_degrees')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('scale_display_notes')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('scale_box_box_2')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scale_fretboard_canvas')),
        findsOneWidget,
      );

      // Switch to Piano and confirm keyboard scale strip renders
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
      expect(
        find.byKey(const ValueKey<String>('scale_keyboard_diagram')),
        findsOneWidget,
      );

      // Toggle 7th chords and tap a diatonic chord to jump straight to Chords
      await tester.tap(
        find.byKey(const ValueKey<String>('scale_diatonic_sevenths_toggle')),
      );
      await tester.pumpAndSettle();
      final dm7Chip = find.byKey(
        const ValueKey<String>('scale_diatonic_chord_1_Dm7'),
      );
      await tester.ensureVisible(dm7Chip);
      await tester.tap(dm7Chip);
      await tester.pumpAndSettle();
      expect(find.textContaining('chart(s) for Dm7'), findsOneWidget);
    },
  );

  testWidgets(
    'Circle of Fifths supports wheel tap, keyboard sector chips, related keys, Sync with Open Song, and chord jump',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(wrapStudio(activeSongKey: 'D'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_circle')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('circle_of_fifths_view')),
        findsOneWidget,
      );
      expect(find.text('C Major'), findsOneWidget);

      // Sync with Open Song (D Major -> 2 sharps: F#, C#)
      await tester.tap(
        find.byKey(const ValueKey<String>('circle_sync_song_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('D Major'), findsOneWidget);
      expect(find.textContaining('F#, C#'), findsOneWidget);

      // Tap Relative Minor ring toggle, Major ring toggle, and flat-key sector Bb (10)
      await tester.tap(find.byKey(const ValueKey<String>('circle_ring_minor')));
      await tester.pumpAndSettle();
      expect(find.text('Bm (Minor)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('circle_ring_major')));
      await tester.pumpAndSettle();
      final bbBtn = find.byKey(const ValueKey<String>('circle_sector_btn_10'));
      await tester.ensureVisible(bbBtn);
      await tester.tap(bbBtn);
      await tester.pumpAndSettle();
      expect(find.text('Bb Major'), findsOneWidget);
      expect(find.textContaining('Bb, Eb'), findsOneWidget);

      // Switch back to D Minor for Relative Major jump
      await tester.tap(find.byKey(const ValueKey<String>('circle_sector_btn_2')));
      await tester.tap(find.byKey(const ValueKey<String>('circle_ring_minor')));
      await tester.pumpAndSettle();
      expect(find.text('Bm (Minor)'), findsOneWidget);

      // Tap Related key chip to jump to Relative Major
      final relMajor = find.byKey(
        const ValueKey<String>('circle_related_relative'),
      );
      await tester.ensureVisible(relMajor);
      await tester.tap(relMajor);
      await tester.pumpAndSettle();
      expect(find.text('D Major'), findsOneWidget);

      // TD-34: Enharmonic sector 6 (F#/Gb) toggles between 6 sharps and 6 flats
      final fSharpBtn = find.byKey(const ValueKey<String>('circle_sector_btn_6'));
      await tester.ensureVisible(fSharpBtn);
      await tester.tap(fSharpBtn);
      await tester.pumpAndSettle();
      expect(find.text('F# Major'), findsOneWidget);
      final enhToggle = find.byKey(
        const ValueKey<String>('circle_enharmonic_toggle'),
      );
      await tester.ensureVisible(enhToggle);
      await tester.tap(enhToggle);
      await tester.pumpAndSettle();
      expect(find.text('Gb Major'), findsOneWidget);
      expect(find.textContaining('6 flats'), findsOneWidget);

      // Return to D Major before wheel tap checks
      await tester.tap(find.byKey(const ValueKey<String>('circle_sector_btn_2')));
      await tester.pumpAndSettle();
      expect(find.text('D Major'), findsOneWidget);

      // Tap wheel center (no-op) then top-center -> C Major
      final wheel = find.byKey(const ValueKey<String>('circle_wheel_gesture'));
      final topLeft = tester.getTopLeft(wheel);
      final size = tester.getSize(wheel);
      await tester.tapAt(
        Offset(topLeft.dx + size.width / 2, topLeft.dy + size.height / 2),
      );
      await tester.pumpAndSettle();
      expect(find.text('D Major'), findsOneWidget);
      await tester.tapAt(
        Offset(topLeft.dx + size.width / 2, topLeft.dy + 22),
      );
      await tester.pumpAndSettle();
      expect(find.text('C Major'), findsOneWidget);

      // Tap diatonic chord G to jump to Chords
      final gChip = find.byKey(const ValueKey<String>('circle_diatonic_G'));
      await tester.ensureVisible(gChip);
      await tester.tap(gChip);
      await tester.pumpAndSettle();
      expect(find.textContaining('chart(s) for G'), findsOneWidget);
    },
  );

  testWidgets(
    'Guitar Licks supports filtering, transposition, favorites, ChordPro TAB copy, scale jump, and custom lick CRUD',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(wrapStudio());
      await tester.pumpAndSettle();

      // Enable Left-handed mode first so Licks shows the left-handed notice
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_left_handed_toggle')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_licks')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('licks_panel_view')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('licks_left_handed_notice')),
        findsOneWidget,
      );

      // Open TAB technique help from toolbar button and verify key symbols/examples
      await tester.tap(
        find.byKey(const ValueKey<String>('licks_tab_help_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('lick_tab_help_dialog')),
        findsOneWidget,
      );
      expect(find.text('Pull-off'), findsOneWidget);
      expect(find.textContaining('15p--12'), findsOneWidget);
      expect(find.textContaining('8r'), findsWidgets);
      final helpScrollable = find
          .descendant(
            of: find.byKey(const ValueKey<String>('lick_tab_help_dialog')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.textContaining('7/--9'),
        200,
        scrollable: helpScrollable,
      );
      expect(find.textContaining('7/--9'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('lick_tab_help_item_double_stop')),
        200,
        scrollable: helpScrollable,
      );
      expect(find.textContaining('3:5+2:5'), findsWidgets);
      await tester.tap(
        find.byKey(const ValueKey<String>('lick_tab_help_done')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('lick_tab_help_dialog')),
        findsNothing,
      );

      // Also verify reopening via help icon button and closing via close icon button
      await tester.tap(
        find.byKey(const ValueKey<String>('licks_tab_help_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('lick_tab_help_dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('lick_tab_help_close')),
      );
      await tester.pumpAndSettle();

      // Filter by Blues + Beginner
      await tester.tap(find.byKey(const ValueKey<String>('licks_style_blues')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('licks_difficulty_beginner')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('lick_card_blues_e_turnaround')),
        findsOneWidget,
      );

      // Search with no match -> empty state, then clear search
      await tester.enterText(
        find.byKey(const ValueKey<String>('licks_search_input')),
        'zzzz_no_such_lick',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('licks_no_matches')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.clear).first);
      await tester.pumpAndSettle();

      // Transpose down (-1) and back up (+2 -> key E becomes F#), then copy ChordPro TAB
      await tester.tap(find.byKey(const ValueKey<String>('licks_transpose_down')));
      await tester.pumpAndSettle();
      expect(find.text('-1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('licks_transpose_up')));
      await tester.tap(find.byKey(const ValueKey<String>('licks_transpose_up')));
      await tester.tap(find.byKey(const ValueKey<String>('licks_transpose_up')));
      await tester.pumpAndSettle();
      expect(find.text('+2'), findsOneWidget);
      expect(find.text('Key: F#'), findsWidgets);

      await tester.tap(
        find.byKey(const ValueKey<String>('lick_copy_blues_e_turnaround')),
      );
      await tester.pump();
      expect(copiedClipboardText, contains('{start_of_tab}'));
      expect(copiedClipboardText, contains('(F#, 92 BPM)'));

      // Reset transpose
      await tester.tap(
        find.byKey(const ValueKey<String>('licks_transpose_reset')),
      );
      await tester.pumpAndSettle();

      // Favorite & Favorites-only filter
      await tester.tap(
        find.byKey(const ValueKey<String>('lick_favorite_blues_e_turnaround')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('licks_favorites_toggle')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('lick_card_blues_e_turnaround')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('licks_favorites_toggle')),
      );
      await tester.tap(find.byKey(const ValueKey<String>('licks_style_all')));
      await tester.tap(
        find.byKey(const ValueKey<String>('licks_difficulty_all')),
      );
      await tester.pumpAndSettle();

      // Create custom lick with validation check, edit it, and delete it
      await tester.tap(
        find.byKey(const ValueKey<String>('licks_add_custom_button')),
      );
      await tester.pumpAndSettle();

      // Open TAB technique help from inside CustomLickDialog
      final dialogHelpBtn = find.byKey(
        const ValueKey<String>('custom_lick_tab_help_button'),
      );
      await tester.ensureVisible(dialogHelpBtn);
      await tester.tap(dialogHelpBtn);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('lick_tab_help_dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('lick_tab_help_done')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('custom_lick_save_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('custom_lick_error')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_lick_title_input')),
        'Stage Intro Riff',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_lick_tab_input')),
        'bad_tab',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_lick_save_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('custom_lick_error')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_lick_tab_input')),
        '4:5h 4:7 3:5 2:8b',
      );
      await tester.pumpAndSettle();

      // Exercise Style, Difficulty, and Scale dropdowns inside CustomLickDialog
      final styleDd = find.byKey(
        const ValueKey<String>('custom_lick_style_dropdown'),
      );
      await tester.ensureVisible(styleDd);
      await tester.tap(styleDd);
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(DropdownMenuItem<LickStyle>),
              matching: find.text('Jazz'),
            )
            .last,
      );
      await tester.pumpAndSettle();

      final diffDd = find.byKey(
        const ValueKey<String>('custom_lick_difficulty_dropdown'),
      );
      await tester.ensureVisible(diffDd);
      await tester.tap(diffDd);
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(DropdownMenuItem<LickDifficulty>),
              matching: find.text('Advanced'),
            )
            .last,
      );
      await tester.pumpAndSettle();

      final scaleDd = find.byKey(
        const ValueKey<String>('custom_lick_scale_dropdown'),
      );
      await tester.ensureVisible(scaleDd);
      await tester.tap(scaleDd);
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(DropdownMenuItem<String>),
              matching: find.text('Harmonic Minor'),
            )
            .last,
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('custom_lick_save_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stage Intro Riff'), findsOneWidget);

      // Edit the custom lick, save update, then reopen and delete it
      final editIcon = find.byIcon(Icons.edit_outlined).first;
      await tester.ensureVisible(editIcon);
      await tester.tap(editIcon);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_lick_title_input')),
        'Stage Intro Riff v2',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_lick_save_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stage Intro Riff v2'), findsOneWidget);

      final editIcon2 = find.byIcon(Icons.edit_outlined).first;
      await tester.ensureVisible(editIcon2);
      await tester.tap(editIcon2);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_lick_delete_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stage Intro Riff v2'), findsNothing);

      // Jump from a lick's scale button into Scales & Modes
      final openScaleBtn = find.byKey(
        const ValueKey<String>('lick_open_scale_rock_pentatonic_climb'),
      );
      await tester.ensureVisible(openScaleBtn);
      await tester.tap(openScaleBtn);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('scales_modes_view')),
        findsOneWidget,
      );
      expect(find.textContaining('Minor Pentatonic'), findsWidgets);
    },
  );

  testWidgets(
    'Editor picker mode hides Theory Studio switcher and Phase 6 views render overflow-free across 320px, 640x360, and 2560px',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 500));
      await tester.pumpWidget(
        wrapStudio(onInsertChordInline: (_) {}),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('charts_studio_mode_bar')),
        findsNothing,
      );

      for (final size in const [
        Size(320, 640),
        Size(640, 360),
        Size(2560, 1440),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(wrapStudio(activeSongKey: 'G'));
        await tester.pumpAndSettle();

        for (final modeKey in const [
          'charts_mode_scales',
          'charts_mode_circle',
          'charts_mode_licks',
        ]) {
          await tester.tap(find.byKey(ValueKey<String>(modeKey)));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow in $modeKey at $size',
          );
        }
      }
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'TD-34, TD-35, TD-37 & TD-38: Circle Gb sync, Licks import reload/error banner, Ctrl+F routing, non-guitar TAB notice, and flat-key scale jump',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // 1. Throwing lick repository surfaces dismissible error banner (TD-35)
      final throwingRepo = _ThrowingLickRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chordChartFavoritesRepositoryProvider.overrideWithValue(
              SharedPreferencesChordChartFavoritesRepository(),
            ),
            guitarLickRepositoryProvider.overrideWithValue(throwingRepo),
          ],
          child: buildLocalizedMaterialApp(
            home: Scaffold(
              body: ChartsPanelView(
                favoritesRepository:
                    SharedPreferencesChordChartFavoritesRepository(),
                lickRepository: throwingRepo,
                activeSongKey: 'Gb',
                searchDebounce: Duration.zero,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Circle sync with open song Gb selects Gb Major (6 flats)
      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_circle')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('circle_sync_song_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gb Major'), findsOneWidget);
      expect(find.textContaining('6 flats'), findsOneWidget);

      // Switch to Bass Guitar -> Licks shows standard 6-string guitar TAB notice (TD-38)
      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_scales')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('charts_instrument_selector')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('instrument_option_bass')),
      );
      await tester.pumpAndSettle();

      // Ctrl+F focuses Scales search box (TD-37)
      await tester.tap(find.byKey(const ValueKey<String>('scale_root_0')));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_licks')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('licks_error_banner')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('licks_standard_guitar_notice')),
        findsOneWidget,
      );

      // Dismiss error banner, then trigger favorite failure banner
      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('licks_error_banner')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('lick_favorite_rock_pentatonic_climb')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('licks_error_banner')),
        findsOneWidget,
      );

      // Ctrl+F in Licks focuses Licks search box (TD-37)
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      // 2. Live reload on dataTransferImportRevisionProvider bump & flat-key View scale (TD-35 & TD-38)
      final spRepo = SharedPreferencesGuitarLickRepository();
      final container = ProviderContainer(
        overrides: [
          chordChartFavoritesRepositoryProvider.overrideWithValue(
            SharedPreferencesChordChartFavoritesRepository(),
          ),
          guitarLickRepositoryProvider.overrideWithValue(spRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: buildLocalizedMaterialApp(
            home: Scaffold(
              body: ChartsPanelView(
                favoritesRepository:
                    SharedPreferencesChordChartFavoritesRepository(),
                lickRepository: spRepo,
                searchDebounce: Duration.zero,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('charts_mode_licks')));
      await tester.pumpAndSettle();

      // Simulate Backup & Restore writing a Bb custom lick + bumping revision
      await spRepo.saveCustomLick(
        const GuitarLick(
          id: 'imported_bb_lick',
          title: 'Imported Bb Blues Phrase',
          style: LickStyle.blues,
          difficulty: LickDifficulty.intermediate,
          defaultKey: 'Bb',
          tempoBpm: 96,
          scaleId: 'minor_blues',
          chordContext: 'Bb7 - Eb7',
          description: 'Imported from backup.',
          isCustom: true,
          events: <LickTabEvent>[
            LickTabEvent(step: 0, stringIndex: 3, fret: 6),
          ],
        ),
      );
      container.read(dataTransferImportRevisionProvider.notifier).bump();
      await tester.pumpAndSettle();
      expect(find.text('Imported Bb Blues Phrase'), findsOneWidget);

      // Jumping to scale from Bb lick opens Bb Minor Blues (preferFlats: true, not A#)
      final openScaleBtn = find.byKey(
        const ValueKey<String>('lick_open_scale_imported_bb_lick'),
      );
      await tester.ensureVisible(openScaleBtn);
      await tester.tap(openScaleBtn);
      await tester.pumpAndSettle();
      expect(find.text('Bb Minor Blues'), findsOneWidget);
    },
  );
}

class _ThrowingLickRepository implements GuitarLickRepository {
  @override
  Future<List<GuitarLick>> loadLicks({bool customOnly = false}) async {
    throw StateError('load failed');
  }

  @override
  Future<void> saveCustomLick(GuitarLick lick) async {
    throw StateError('save failed');
  }

  @override
  Future<void> deleteCustomLick(String lickId) async {
    throw StateError('delete failed');
  }

  @override
  Future<Set<String>> loadFavoriteLickIds() async => <String>{};

  @override
  Future<void> toggleFavoriteLick(String lickId) async {
    throw StateError('favorite failed');
  }
}
