import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/src/core/widgets/fretboard_diagram_painter.dart';
import 'package:bandmole/src/core/widgets/keyboard_diagram_painter.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_instrument_tuning_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/instrument_tuning_repository_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/custom_tuning_dialog.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/instrument_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../helpers/test_app.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('localizedInstrumentName and localizedInstrumentGroupName cover all 12 instruments and 5 groups', () {
    final l10n = EnglishAppLocalizations();
    for (final instrument in ChordInstrument.values) {
      expect(localizedInstrumentName(l10n, instrument), isNotEmpty);
    }
    for (final group in InstrumentGroup.values) {
      expect(localizedInstrumentGroupName(l10n, group), isNotEmpty);
    }
  });

  testWidgets('ChartsPanelView supports grouped 12-instrument picker, tuning dropdown, Piano keyboard, and CustomTuningDialog CRUD', (tester) async {
    final favRepo = SharedPreferencesChordChartFavoritesRepository();
    final tuningRepo = SharedPreferencesInstrumentTuningRepository();
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          chordChartFavoritesRepositoryProvider.overrideWithValue(favRepo),
          instrumentTuningRepositoryProvider.overrideWithValue(tuningRepo),
        ],
        home: Scaffold(
          body: ChartsPanelView(
            favoritesRepository: favRepo,
            tuningRepository: tuningRepo,
            searchDebounce: Duration.zero,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Switch Guitar tuning to Drop D via dropdown
    await tester.tap(
      find.byKey(const ValueKey<String>('charts_tuning_selector')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drop D').last);
    await tester.pumpAndSettle();
    expect(find.text('Tuning: D A D G B E'), findsOneWidget);

    // 2. Open CustomTuningDialog -> validation error -> create, edit, delete custom tuning
    await tester.tap(
      find.byKey(const ValueKey<String>('charts_manage_tunings_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('custom_tuning_dialog')),
      findsOneWidget,
    );

    // Empty name triggers validation error
    await tester.tap(
      find.byKey(const ValueKey<String>('custom_tuning_save_button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Enter a tuning name.'), findsOneWidget);

    // Built-in duplicate name triggers validation error (TD-20)
    await tester.enterText(
      find.byKey(const ValueKey<String>('custom_tuning_name_input')),
      'drop d',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('custom_tuning_save_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('A tuning with this name already exists.'),
      findsOneWidget,
    );

    // Change string count to 7 then back to 6, adjust string 0 note & octave, save
    await tester.tap(
      find.byKey(const ValueKey<String>('custom_tuning_string_count')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('7').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('custom_tuning_string_count')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('6').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('custom_tuning_note_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('C').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('custom_tuning_octave_0')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('2').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('custom_tuning_name_input')),
      'My Drop C',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('custom_tuning_save_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('custom_tuning_dialog')),
        matching: find.text('My Drop C'),
      ),
      findsOneWidget,
    );

    // Edit the saved custom tuning, test Cancel edit (TD-20), then edit & save
    await tester.tap(find.byTooltip('Edit Custom Tuning').first);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('custom_tuning_cancel_edit')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('custom_tuning_cancel_edit')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('custom_tuning_cancel_edit')),
      findsNothing,
    );

    // Duplicate custom name rejected
    await tester.enterText(
      find.byKey(const ValueKey<String>('custom_tuning_name_input')),
      'MY DROP C',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('custom_tuning_save_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('A tuning with this name already exists.'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Edit Custom Tuning').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('custom_tuning_name_input')),
      'My Drop C Updated',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('custom_tuning_save_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('custom_tuning_dialog')),
        matching: find.text('My Drop C Updated'),
      ),
      findsOneWidget,
    );

    // Close dialog -> verify custom tuning is active in ChartsPanelView, star a favorite,
    // and confirm Favorites view displays the non-standard tuning badge (TD-23).
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Tuning: C A D G B E'), findsOneWidget);

    await tester.tap(find.byTooltip('Save to favorites').first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('charts_favorites_toggle')),
    );
    await tester.pumpAndSettle();
    expect(find.text('My Drop C Updated'), findsWidgets);
    await tester.tap(
      find.byKey(const ValueKey<String>('charts_favorites_toggle')),
    );
    await tester.pumpAndSettle();

    // Reopen dialog and delete custom tuning -> falls back to Standard
    await tester.tap(
      find.byKey(const ValueKey<String>('charts_manage_tunings_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Tuning: E A D G B E'), findsOneWidget);

    // 3. Open InstrumentPickerDialog, filter for Piano, select Piano / Keyboard
    await tester.tap(
      find.byKey(const ValueKey<String>('charts_instrument_selector')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('charts_instrument_picker_dialog')),
      findsOneWidget,
    );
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
    expect(find.textContaining('Keys:'), findsWidgets);
    expect(
      find.byKey(const ValueKey<String>('charts_left_handed_toggle')),
      findsNothing,
    );

    // 4. Switch to 5-string Banjo and verify shortStringCapo fretboard rendering
    await tester.tap(
      find.byKey(const ValueKey<String>('charts_instrument_selector')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('charts_instrument_filter_input')),
      'banjo',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('instrument_option_banjo5')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tuning: g D G B D'), findsOneWidget);
  });

  testWidgets('FretboardDiagramPainter (5-string banjo + 7-string + left-handed) and KeyboardDiagramPainter render and compare cleanly', (tester) async {
    const banjoSpec = FretboardDiagramSpec(
      relativeFrets: [0, 0, 0, 0, 0],
      baseFret: 1,
      stringNames: ['g', 'D', 'G', 'B', 'D'],
      shortStringCapo: 5,
    );
    const banjoSpecLeft = FretboardDiagramSpec(
      relativeFrets: [-1, 2, 2, 1, 2],
      baseFret: 1,
      fingers: ['', '2', '3', '1', '4'],
      stringNames: ['g', 'D', 'G', 'B', 'D'],
      leftHanded: true,
      shortStringCapo: 5,
    );
    const guitar7Spec = FretboardDiagramSpec(
      relativeFrets: [0, 2, 2, 1, 0, 0, 0],
      baseFret: 1,
      fingers: ['', '2', '3', '1', '', '', ''],
      stringNames: ['B', 'E', 'A', 'D', 'G', 'B', 'E'],
    );
    expect(banjoSpec, equals(const FretboardDiagramSpec(
      relativeFrets: [0, 0, 0, 0, 0],
      baseFret: 1,
      stringNames: ['g', 'D', 'G', 'B', 'D'],
      shortStringCapo: 5,
    )));
    expect(banjoSpec.hashCode, isNonZero);
    expect(banjoSpec == banjoSpecLeft, isFalse);

    const kPainter1 = KeyboardDiagramPainter(
      keys: [0, 4, 7, 13],
      rootPitchClass: 0,
      lineColor: Colors.grey,
      activeColor: Colors.blue,
      rootColor: Colors.indigo,
      onRootColor: Colors.white,
      preferFlats: true,
    );
    final kPainter1Copy = KeyboardDiagramPainter(
      keys: List<int>.of([0, 4, 7, 13]),
      rootPitchClass: 0,
      lineColor: Colors.grey,
      activeColor: Colors.blue,
      rootColor: Colors.indigo,
      onRootColor: Colors.white,
      preferFlats: true,
    );
    const kPainter2 = KeyboardDiagramPainter(
      keys: [2, 6, 9],
      rootPitchClass: 2,
      lineColor: Colors.grey,
      activeColor: Colors.blue,
    );
    expect(kPainter1.shouldRepaint(kPainter1Copy), isFalse);
    expect(kPainter1.shouldRepaint(kPainter2), isTrue);

    const banjoBaseFret3 = FretboardDiagramSpec(
      relativeFrets: [0, 1, 2, 3, 2],
      baseFret: 3,
      stringNames: ['g', 'D', 'G', 'B', 'D'],
      shortStringCapo: 5,
    );
    const banjoBaseFret3Left = FretboardDiagramSpec(
      relativeFrets: [0, 1, 2, 3, 2],
      baseFret: 3,
      stringNames: ['g', 'D', 'G', 'B', 'D'],
      leftHanded: true,
      shortStringCapo: 5,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Wrap(
            children: const [
              SizedBox(
                width: 160,
                height: 186,
                child: CustomPaint(
                  painter: FretboardDiagramPainter(
                    spec: banjoSpec,
                    showFingers: true,
                    lineColor: Colors.grey,
                    noteColor: Colors.blue,
                    onNoteColor: Colors.white,
                    mutedTextColor: Colors.black54,
                  ),
                ),
              ),
              SizedBox(
                width: 160,
                height: 186,
                child: CustomPaint(
                  painter: FretboardDiagramPainter(
                    spec: banjoSpecLeft,
                    showFingers: true,
                    lineColor: Colors.grey,
                    noteColor: Colors.blue,
                    onNoteColor: Colors.white,
                    mutedTextColor: Colors.black54,
                  ),
                ),
              ),
              SizedBox(
                width: 160,
                height: 186,
                child: CustomPaint(
                  painter: FretboardDiagramPainter(
                    spec: guitar7Spec,
                    showFingers: true,
                    lineColor: Colors.grey,
                    noteColor: Colors.blue,
                    onNoteColor: Colors.white,
                    mutedTextColor: Colors.black54,
                  ),
                ),
              ),
              SizedBox(
                width: 160,
                height: 186,
                child: CustomPaint(
                  painter: FretboardDiagramPainter(
                    spec: banjoBaseFret3,
                    showFingers: true,
                    lineColor: Colors.grey,
                    noteColor: Colors.blue,
                    onNoteColor: Colors.white,
                    mutedTextColor: Colors.black54,
                  ),
                ),
              ),
              SizedBox(
                width: 160,
                height: 186,
                child: CustomPaint(
                  painter: FretboardDiagramPainter(
                    spec: banjoBaseFret3Left,
                    showFingers: true,
                    lineColor: Colors.grey,
                    noteColor: Colors.blue,
                    onNoteColor: Colors.white,
                    mutedTextColor: Colors.black54,
                  ),
                ),
              ),
              KeyboardDiagramWidget(
                keys: [1, 4, 7, 13],
                rootPitchClass: 1,
                preferFlats: true,
                width: 180,
                height: 100,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('CustomTuningDialog surfaces save and delete errors cleanly (TD-20)', (tester) async {
    final l10n = EnglishAppLocalizations();
    const existing = InstrumentTuning(
      id: 'custom_err_1',
      instrumentId: 'guitar',
      name: 'Existing Custom',
      openStringMidi: <int>[38, 45, 50, 55, 59, 64],
      openStringNames: <String>['D', 'A', 'D', 'G', 'B', 'E'],
      isCustom: true,
    );

    await tester.pumpWidget(
      buildTestApp(
        home: Scaffold(
          body: CustomTuningDialog(
            instrument: ChordInstrument.guitar,
            existingCustomTunings: const [existing],
            l10n: l10n,
            onSave: (_) async => throw StateError('save failed'),
            onDelete: (_) async => throw StateError('delete failed'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('custom_tuning_name_input')),
      'New Tuning',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('custom_tuning_save_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('custom_tuning_error_card')),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('custom_tuning_error_card')),
      findsOneWidget,
    );
  });
}
