import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/song_text_renderer.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../helpers/test_app.dart';

Widget _wrapEditor(Widget child) => buildTestApp(
  overrides: [
    chordChartFavoritesRepositoryProvider.overrideWithValue(
      SharedPreferencesChordChartFavoritesRepository(),
    ),
  ],
  home: child,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'creates a song, inserts chords and directives, and previews ChordPro markup',
    (tester) async {
      final store = _RecordingSongStore();
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrapEditor(
          ChordProEditorView(
            request: const ChordProEditorRequest(rootDirectory: 'test-library'),
            store: store,
            preferencesRepository:
                SharedPreferencesChordProPreferencesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('chordpro_chords')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey<String>('chordpro_filename')),
        'New Song',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('chordpro_source')),
        '{title: New Song}\nHello',
      );
      await tester.pump();

      // Tap a chord chip to insert [C]
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('chordpro_chords')),
          matching: find.text('C'),
        ),
      );
      await tester.pump();

      final preview = tester.widget<SongTextRenderer>(
        find.byType(SongTextRenderer),
      );
      expect(preview.song.title, 'New Song');
      expect(preview.song.sections.single.lines.single.hasChords, isTrue);

      await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
      await tester.pump();
      expect(store.savedText, '{title: New Song}\nHello[C]');
      expect(store.savedFileName, 'New Song');
      expect(store.savedSourceFile, isNull);
    },
  );

  testWidgets(
    'plain-text source is read-only until convert, surfaces ambiguity notice, and cancel keeps edits and focus',
    (tester) async {
      final store = _RecordingSongStore();
      final source = SongFile(path: 'test-library/song.txt');
      const originalText = 'C     G\nHello world\nA beautiful day';
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrapEditor(
          ChordProEditorView(
            request: ChordProEditorRequest(
              rootDirectory: 'test-library',
              song: Song(file: source, text: originalText, isMalformed: false),
            ),
            store: store,
            preferencesRepository:
                SharedPreferencesChordProPreferencesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sourceField = tester.widget<TextField>(
        find.byKey(const ValueKey<String>('chordpro_source')),
      );
      expect(sourceField.readOnly, isTrue);
      expect(
        find.byKey(const ValueKey<String>('chordpro_readonly_notice')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_filename')),
            )
            .enabled,
        isFalse,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey<String>('chordpro_save')),
            )
            .onPressed,
        isNull,
      );

      await tester.tap(find.text('Convert to ChordPro'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('conversion_preview_dialog')),
        findsOneWidget,
      );
      // Cancel keeps plain-text source read-only.
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_cancel_button')),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .readOnly,
        isTrue,
      );

      await tester.tap(find.text('Convert to ChordPro'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_apply_button')),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Converted with 1 line(s) left unchanged for review.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .readOnly,
        isFalse,
      );

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.text('Unsaved changes'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chordpro_source')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .focusNode!
            .hasFocus,
        isTrue,
      );

      await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
      await tester.pump();
      expect(store.savedText, '[C]Hello [G]world\nA beautiful day');
      expect(store.savedSourceFile, same(source));
    },
  );

  testWidgets(
    'prompts explicit overwrite confirmation when file already exists',
    (tester) async {
      final store = _RecordingSongStore()..failFirstWithExists = true;
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrapEditor(
          ChordProEditorView(
            request: const ChordProEditorRequest(rootDirectory: 'test-library'),
            store: store,
            preferencesRepository:
                SharedPreferencesChordProPreferencesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('chordpro_filename')),
        'Existing',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('chordpro_source')),
        '[G]Updated',
      );
      await tester.pump();

      // First attempt: cancel overwrite
      await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
      await tester.pumpAndSettle();
      expect(find.text('Overwrite existing file?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(store.savedOverwrite, isNull);

      // Second attempt: confirm overwrite
      await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('chordpro_confirm_overwrite')),
      );
      await tester.pumpAndSettle();
      expect(store.savedOverwrite, isTrue);
      expect(store.savedText, '[G]Updated');
    },
  );

  testWidgets(
    'supports custom chords, global and per-song custom directives, and hint dismissal',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrapEditor(
          ChordProEditorView(
            request: const ChordProEditorRequest(rootDirectory: 'test-library'),
            store: _RecordingSongStore(),
            preferencesRepository:
                SharedPreferencesChordProPreferencesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Dismiss hint and verify persistence
      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.text('Dismiss'), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('chordpro_editor_hint_dismissed'), isTrue);

      // Reject empty custom chord
      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_chord_chip')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a chord name.'), findsOneWidget);

      // Add custom chord
      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_chord_chip')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_chord_input')),
        'Cadd9',
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .controller!
            .text,
        contains('[Cadd9]'),
      );

      // Add global custom directive (switch to Directives tab first)
      await tester.tap(
        find.byKey(const ValueKey<String>('palette_tab_directives')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_directive_chip')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_directive_input')),
        '  Stage_Cue  ',
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(prefs.getStringList('chordpro_custom_directives'), ['stage_cue']);

      // Add per-song custom directive (not saved globally)
      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_directive_chip')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_directive_input')),
        'solo_note',
      );
      await tester.tap(find.text('This song only'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(prefs.getStringList('chordpro_custom_directives'), ['stage_cue']);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .controller!
            .text,
        contains('{solo_note: }'),
      );

      // Reject duplicate custom directive
      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_directive_chip')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_directive_input')),
        'STAGE_CUE',
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(
        find.text('A directive with this name already exists.'),
        findsOneWidget,
      );

      // Reject invalid custom directive name
      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_directive_chip')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_directive_input')),
        'bad name!',
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Use a new lowercase directive name.'), findsOneWidget);
    },
  );

  testWidgets(
    'outline reorders sections via keyboard buttons and displays original extension',
    (tester) async {
      const songText =
          '{start_of_verse}\nOne\n{end_of_verse}\n\n{start_of_chorus}\nTwo\n{end_of_chorus}';
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrapEditor(
          ChordProEditorView(
            request: ChordProEditorRequest(
              rootDirectory: 'test-library',
              song: Song(
                file: const SongFile(path: 'test-library/demo.cho'),
                text: songText,
                isMalformed: false,
              ),
            ),
            store: _RecordingSongStore(),
            preferencesRepository:
                SharedPreferencesChordProPreferencesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_filename')),
            )
            .decoration!
            .suffixText,
        '.cho',
      );

      await tester.tap(find.byKey(const ValueKey<String>('section_down_0')));
      await tester.pump();
      final updated = tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('chordpro_source')),
          )
          .controller!
          .text;
      expect(updated.startsWith('{start_of_chorus}'), isTrue);
    },
  );

  testWidgets(
    'supports drag-and-drop, Ctrl+S shortcut, and localized save errors',
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
    (tester) async {
      final store = _RecordingSongStore()
        ..errorToThrow = const ChordProSaveException(
          ChordProSaveErrorCode.writePermissionDenied,
        );
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrapEditor(
          ChordProEditorView(
            request: const ChordProEditorRequest(rootDirectory: 'test-library'),
            store: store,
            preferencesRepository:
                SharedPreferencesChordProPreferencesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('chordpro_source')),
        'Hello world',
      );
      await tester.pump();

      // Drag chord chip onto editor
      final chordFinder = find.descendant(
        of: find.byKey(const ValueKey<String>('chordpro_chords')),
        matching: find.text('G'),
      );
      final editorFinder = find.byKey(
        const ValueKey<String>('chordpro_source'),
      );
      final gesture = await tester.startGesture(tester.getCenter(chordFinder));
      await tester.pump();
      await gesture.moveTo(tester.getCenter(editorFinder));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(
        tester.widget<TextField>(editorFinder).controller!.text,
        contains('[G]'),
      );

      // Trigger Ctrl+S -> shows localized write-permission error
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Write permission is required. Choose the song library folder again.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('palettes wrap on wide screens and scroll on narrow screens', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _wrapEditor(
        ChordProEditorView(
          request: const ChordProEditorRequest(rootDirectory: 'test-library'),
          store: _RecordingSongStore(),
          preferencesRepository:
              SharedPreferencesChordProPreferencesRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('chordpro_chords')),
        matching: find.byType(Wrap),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('palette_tab_directives')),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('chordpro_directives')),
        matching: find.byType(Wrap),
      ),
      findsWidgets,
    );

    await tester.binding.setSurfaceSize(const Size(360, 800));
    await tester.pumpWidget(
      _wrapEditor(
        ChordProEditorView(
          key: const ValueKey<String>('narrow_editor'),
          request: const ChordProEditorRequest(rootDirectory: 'test-library'),
          store: _RecordingSongStore(),
          preferencesRepository:
              SharedPreferencesChordProPreferencesRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(
      find.byKey(const ValueKey<String>('palette_tab_directives')),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('chordpro_directives')),
        matching: find.byType(ListView),
      ),
      findsWidgets,
    );
  });

  testWidgets(
    'handles narrow outline jumps, deleting global directives, discard/save on close, and save error codes',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'chordpro_custom_directives': ['aaa_tag'],
        'chordpro_editor_hint_dismissed': true,
      });
      await tester.binding.setSurfaceSize(const Size(480, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = _RecordingSongStore();
      final prefsRepo = SharedPreferencesChordProPreferencesRepository();
      SongFile? returnedFile;
      await tester.pumpWidget(
        ProviderScope(
          child: buildLocalizedMaterialApp(
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  returnedFile = await Navigator.of(context).push<SongFile>(
                    MaterialPageRoute<SongFile>(
                      builder: (_) => ChordProEditorView(
                        request: const ChordProEditorRequest(
                          rootDirectory: 'test-library',
                        ),
                        store: store,
                        preferencesRepository: prefsRepo,
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Remove global custom directive (switch to Directives -> filter for aaa_tag on narrow layout)
      await tester.tap(
        find.byKey(const ValueKey<String>('palette_tab_directives')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('directive_filter_input')),
        'aaa_tag',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Remove custom directive'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('chordpro_custom_directives'), isEmpty);

      // Enter text with section and directive, switch to Outline tab, tap directive -> switches back to Editor tab
      await tester.enterText(
        find.byKey(const ValueKey<String>('chordpro_source')),
        '{title: Jump}\n{start_of_verse}\n[C]Hello\n{end_of_verse}',
      );
      await tester.pump();
      await tester.tap(find.text('Outline'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verse'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chordpro_source')),
        findsOneWidget,
      );

      await tester.tap(find.text('Outline'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('title'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chordpro_source')),
        findsOneWidget,
      );

      // Verify localized save errors
      for (final entry in <(Object, String)>[
        (
          const ChordProSaveException(ChordProSaveErrorCode.invalidFilename),
          'Enter a valid song filename.',
        ),
        (
          const ChordProSaveException(ChordProSaveErrorCode.outsideLibrary),
          'Song must be inside the selected library.',
        ),
        (
          const ChordProSaveException(ChordProSaveErrorCode.folderUnavailable),
          'The destination song folder is unavailable.',
        ),
        (
          const ChordProSaveException(
            ChordProSaveErrorCode.writeFailed,
            detail: 'disk full',
          ),
          'Unable to save song: disk full',
        ),
        (StateError('boom'), 'Unable to save song: Bad state: boom'),
      ]) {
        store.errorToThrow = entry.$1;
        await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
        await tester.pumpAndSettle();
        expect(find.text(entry.$2), findsOneWidget);
      }

      // Close via Discard
      store.errorToThrow = null;
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Unsaved changes'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
      expect(returnedFile, isNull);

      // Re-open, edit, and close via Save in unsaved-changes dialog
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('chordpro_filename')),
        'SavedOnClose',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('chordpro_source')),
        '[G]Goodbye',
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Save'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
      expect(returnedFile?.path, 'test-library/SavedOnClose.chopro');
    },
  );

  testWidgets(
    'inserts ChordPro {define} directive from integrated Chord Charts picker',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapEditor(
          ChordProEditorView(
            request: const ChordProEditorRequest(rootDirectory: 'test-library'),
            store: _RecordingSongStore(),
            preferencesRepository:
                SharedPreferencesChordProPreferencesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('editor_open_charts')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('editor_charts_picker_dialog')),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Insert ChordPro define').first);
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .controller!
            .text,
        contains('{define: C '),
      );
    },
  );

  testWidgets(
    'handles dialog submit/cancel, duplicate song-local directive, Meta+S save, overwrite error, charts picker close, and PopScope dirty guard',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = _RecordingSongStore();
      await tester.pumpWidget(
        _wrapEditor(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ChordProEditorView(
                        request: const ChordProEditorRequest(
                          rootDirectory: 'test-library',
                        ),
                        store: store,
                        preferencesRepository:
                            SharedPreferencesChordProPreferencesRepository(),
                      ),
                    ),
                  );
                },
                child: const Text('Launch'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Launch'));
      await tester.pumpAndSettle();

      // Custom chord dialog: Cancel, then keyboard TextInputAction.done submit.
      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_chord_chip')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_chord_chip')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_chord_input')),
        'Gmaj9',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Gmaj9'), findsWidgets);

      // Custom directive dialog: Cancel, keyboard done submit, and duplicate song-local directive.
      await tester.tap(
        find.byKey(const ValueKey<String>('palette_tab_directives')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_directive_chip')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_directive_chip')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_directive_input')),
        'x_local_note',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .controller!
            .text,
        contains('{x_local_note: }'),
      );

      // Trying to add an already-used song-local directive shows validation SnackBar.
      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_directive_chip')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('This song only'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_directive_input')),
        'x_local_note',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_directive_add')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);

      // Open Charts picker dialog and dismiss with Close button.
      await tester.tap(
        find.byKey(const ValueKey<String>('editor_open_charts')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('editor_charts_picker_dialog')),
        findsNothing,
      );

      // Store throwing fileAlreadyExists even on overwrite hits localized error path.
      store.errorToThrow = const ChordProSaveException(
        ChordProSaveErrorCode.fileAlreadyExists,
        targetPath: 'dup.chopro',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('chordpro_filename')),
        'dup',
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(find.text('Overwrite existing file?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('chordpro_confirm_overwrite')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('already exists'), findsOneWidget);
      store.errorToThrow = null;

      // System back (maybePop) while dirty triggers PopScope UnsavedChangesDialog.
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      nav.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('Unsaved changes'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Launch'), findsOneWidget);
    },
  );

  testWidgets(
    'Palette dock organizes In This Song, Key Chords, filterable directive categories, recent history, collapse toggle, and multi-song outline',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const multiSong = '''
{title: Song One}
{key: G}
[G]Hello [Em]world
{new_song}
{title: Song Two}
[C]Second song
''';

      await tester.pumpWidget(
        _wrapEditor(
          ChordProEditorView(
            request: ChordProEditorRequest(
              rootDirectory: 'test-library',
              song: Song(
                file: const SongFile(path: 'test-library/set.chopro'),
                text: multiSong,
                isMalformed: false,
              ),
            ),
            store: _RecordingSongStore(),
            preferencesRepository:
                SharedPreferencesChordProPreferencesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Chords tab shows In This Song + Key of G strips + Search chord button.
      expect(
        find.byKey(const ValueKey<String>('chords_in_song_strip')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('chords_key_strip')),
        findsOneWidget,
      );
      expect(find.text('Key of G'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('key_chord_chip_F#dim')),
        findsOneWidget,
      );

      // Multi-song outline displays jump chips for Song One and Song Two.
      expect(
        find.byKey(const ValueKey<String>('outline_song_slices')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('outline_song_1')));
      await tester.pumpAndSettle();

      // Switch to Directives tab, filter for "box" -> finds comment_box and inserts it.
      await tester.tap(
        find.byKey(const ValueKey<String>('palette_tab_directives')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('directive_filter_input')),
        'box',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('directive_chip_comment_box')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('directive_chip_comment_box')),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .controller!
            .text,
        contains('{comment_box: }'),
      );

      // Clear filter, verify Recent directives persisted with comment_box first, and browse categories.
      await tester.tap(
        find.byKey(const ValueKey<String>('directive_filter_clear')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('recent_directive_chip_comment_box')),
        findsOneWidget,
      );
      for (final cat in const [
        'all',
        'sections',
        'formatting',
        'chordsAndDiagrams',
        'stylingAndLayout',
        'delegated',
      ]) {
        await tester.tap(
          find.byKey(ValueKey<String>('directive_category_$cat')),
        );
        await tester.pumpAndSettle();
      }

      // Collapse and re-expand palette dock.
      await tester.tap(
        find.byKey(const ValueKey<String>('editor_toggle_palette')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chordpro_directives')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('editor_toggle_palette')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chordpro_directives')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Palette dock preserves directive filter across tab switches, persists collapse, shows favorites, and charts picker inserts inline or CRLF define',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'chordpro_editor_hint_dismissed': true,
      });
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final fakeFavRepo = _InMemoryChartFavoritesRepo(<ChordChart>[
        const ChordChart(
          id: 'fav_g',
          instrument: ChordInstrument.guitar,
          chordName: 'Gmaj7',
          normalizedChordName: 'Gmaj7',
          voicingName: 'Open',
          baseFret: 1,
          frets: <int>[3, 2, 0, 0, 0, 2],
          fingers: <int>[3, 2, 0, 0, 0, 1],
          barres: <ChordBarre>[],
          notes: <String>['G', 'B', 'D', 'F#'],
          intervals: <String>['1', '3', '5', '7'],
          source: ChordChartSource.builtIn,
          ranking: ChordChartRanking(
            musicalPreference: 1.0,
            commonVoicing: 1.0,
            difficultyScore: 0.1,
            fretMovement: 1.0,
            overallScore: 1.0,
            confidence: 1.0,
            difficulty: ChordDifficulty.easy,
          ),
        ),
      ]);
      final container = ProviderContainer(
        overrides: [
          chordChartFavoritesRepositoryProvider.overrideWithValue(fakeFavRepo),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(songChartsControllerProvider.notifier)
          .initialize(repository: fakeFavRepo);

      final store = _RecordingSongStore();
      final prefsRepo = SharedPreferencesChordProPreferencesRepository();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: buildLocalizedMaterialApp(
            home: ChordProEditorView(
              request: ChordProEditorRequest(
                rootDirectory: 'test-library',
                song: Song(
                  file: SongFile(path: 'test-library/crlf.chopro'),
                  text: '{title: CRLF Song}\r\n{key: G}\r\n[G]Line\r\n',
                  isMalformed: false,
                ),
              ),
              store: store,
              preferencesRepository: prefsRepo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Starred Song Charts favorite appears in Chords palette.
      expect(
        find.byKey(const ValueKey<String>('chords_favorites_strip')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('favorite_chord_chip_Gmaj7')),
        findsOneWidget,
      );

      // Search chord picker supports inline [Chord] insertion AND CRLF {define} insertion.
      final searchChip = find.byKey(const ValueKey<String>('search_chord_chip'));
      await tester.ensureVisible(searchChip);
      await tester.pumpAndSettle();
      await tester.tap(searchChip);
      await tester.pumpAndSettle();
      final inlineBtn = find.byTooltip('Insert [chord]').first;
      await tester.tap(inlineBtn);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .controller!
            .text,
        contains('[C]'),
      );

      await tester.ensureVisible(searchChip);
      await tester.pumpAndSettle();
      await tester.tap(searchChip);
      await tester.pumpAndSettle();
      final defineBtn = find.byTooltip('Insert ChordPro define').first;
      await tester.tap(defineBtn);
      await tester.pumpAndSettle();
      final afterDefineText = tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('chordpro_source')),
          )
          .controller!
          .text;
      expect(afterDefineText, contains('{define: C '));
      expect(afterDefineText, contains('\r\n'));

      // Filter directives, switch to Chords tab, switch back -> filter is preserved!
      await tester.tap(
        find.byKey(const ValueKey<String>('palette_tab_directives')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('directive_filter_input')),
        'highlight',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('palette_tab_chords')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('palette_tab_directives')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('directive_chip_highlight')),
        findsOneWidget,
      );

      // Collapse palette -> persisted in SharedPreferences/AppSettings.
      await tester.tap(
        find.byKey(const ValueKey<String>('editor_toggle_palette')),
      );
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('chordpro_palette_collapsed'), isTrue);
    },
  );
}

class _InMemoryChartFavoritesRepo implements ChordChartFavoritesRepository {
  _InMemoryChartFavoritesRepo(this._items);

  final List<ChordChart> _items;

  @override
  Future<List<ChordChart>> loadFavorites({ChordInstrument? instrument}) async {
    if (instrument == null) return List<ChordChart>.unmodifiable(_items);
    return _items
        .where((c) => c.instrument == instrument)
        .toList(growable: false);
  }

  @override
  Future<void> removeFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async {
    _items.removeWhere(
      (c) =>
          c.instrument == instrument &&
          c.normalizedChordName == normalizedChordName &&
          c.id == chartId,
    );
  }

  @override
  Future<bool> isFavorite({
    required ChordInstrument instrument,
    required String normalizedChordName,
    required String chartId,
  }) async {
    return _items.any(
      (c) =>
          c.instrument == instrument &&
          c.normalizedChordName == normalizedChordName &&
          c.id == chartId,
    );
  }

  @override
  Future<void> saveFavorite(ChordChart chart) async {
    _items.add(chart);
  }
}

class _RecordingSongStore implements ChordProSongStore {
  String? savedText;
  String? savedFileName;
  SongFile? savedSourceFile;
  bool? savedOverwrite;
  bool failFirstWithExists = false;
  Object? errorToThrow;

  @override
  Future<SongFile> save({
    required String rootDirectory,
    required String fileName,
    required String text,
    SongFile? sourceFile,
    String? relativeDirectory,
    bool createSubfolders = false,
    bool overwrite = false,
    bool preservePlainText = false,
  }) async {
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    if (failFirstWithExists && !overwrite) {
      throw ChordProSaveException(
        ChordProSaveErrorCode.fileAlreadyExists,
        targetPath: '$fileName.chopro',
      );
    }
    savedText = text;
    savedFileName = fileName;
    savedSourceFile = sourceFile;
    savedOverwrite = overwrite;
    return SongFile(path: '$rootDirectory/$fileName.chopro');
  }
}
