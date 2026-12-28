import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_key_transposer.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../helpers/test_app.dart';

class _RecordingSongStore implements ChordProSongStore {
  int saveCount = 0;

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
    saveCount++;
    return SongFile(path: '$rootDirectory/$fileName.chopro');
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ChordProKeySpec', () {
    test('parses major, minor, unicode accidentals, and computes shortest signed semitones', () {
      final bb = ChordProKeySpec.tryParse('Bb');
      final g = ChordProKeySpec.tryParse('G');
      final fSharpMin = ChordProKeySpec.tryParse('F♯ minor');
      final am = ChordProKeySpec.tryParse('A min');
      final bFlatUnicode = ChordProKeySpec.tryParse('B♭ major');

      expect(bb?.canonicalName, 'Bb');
      expect(bb?.preferFlats, isTrue);
      expect(g?.canonicalName, 'G');
      expect(g?.preferFlats, isFalse);
      expect(fSharpMin?.canonicalName, 'F#m');
      expect(fSharpMin?.isMinor, isTrue);
      expect(fSharpMin?.preferFlats, isFalse);
      expect(am?.canonicalName, 'Am');
      expect(bFlatUnicode?.canonicalName, 'Bb');

      expect(bb!.signedSemitonesTo(g!), -3);
      expect(g.signedSemitonesTo(bb), 3);
      expect(ChordProKeySpec.tryParse('C')!.signedSemitonesTo(bb), -2);
      expect(ChordProKeySpec.tryParse('C')!.signedSemitonesTo(ChordProKeySpec.tryParse('F#')!), 6);

      expect(ChordProKeySpec.tryParse(null), isNull);
      expect(ChordProKeySpec.tryParse(''), isNull);
      expect(ChordProKeySpec.tryParse('H#'), isNull);
      expect(ChordProKeySpec.tryParse('NotAKey'), isNull);
    });
  });

  group('ChordProDocument.transposeToKey', () {
    test('transposes Bb to G including slash, 6/9, polychords, {define}, and {chord}, preserving comments/tab/delegated/CRLF/BOM', () {
      const source = '\uFEFF# Keep [Bb] comment untouched\r\n'
          '{title: Key Shift Demo}\r\n'
          '{key: Bb}\r\n'
          '{x_custom: keep}\r\n'
          '{define: Bb base-fret 1 frets x 1 3 3 3 1 fingers 0 1 2 3 4 1}\r\n'
          '{define: Eb keys 3 7 10}\r\n'
          '{chord: F7}\r\n'
          '{start_of_verse}\r\n'
          '[*Intro] [Bb]Hello [Eb/G]world [F6/9]again [F|Eb]wow\r\n'
          '{end_of_verse}\r\n'
          '{start_of_tab}\r\n'
          'e|--[Bb]-1-3-|\r\n'
          '{end_of_tab}\r\n'
          '{start_of_abc}\r\n'
          '[Bb]ABC body untouched\r\n'
          '{end_of_abc}\r\n';

      final doc = ChordProDocument(source);
      final result = doc.transposeToKey(targetKey: 'G');

      expect(result.fromKey, 'Bb');
      expect(result.toKey, 'G');
      expect(result.semitones, -3);
      expect(result.transposedChordCount, 4);
      expect(result.transposedDefineCount, 3);

      final text = result.document.text;
      expect(text.startsWith('\uFEFF# Keep [Bb] comment untouched\r\n'), isTrue);
      expect(text, contains('{key: G}\r\n'));
      expect(text, contains('{x_custom: keep}\r\n'));
      expect(text, contains('{define: G base-fret 10 frets x 1 3 3 3 1'));
      expect(text, contains('{define: C keys 0 4 7}\r\n'));
      expect(text, contains('{chord: D7}\r\n'));
      expect(text, contains('[*Intro] [G]Hello [C/E]world [D6/9]again [D|C]wow\r\n'));
      // Tab & delegated ABC blocks untouched
      expect(text, contains('e|--[Bb]-1-3-|\r\n'));
      expect(text, contains('[Bb]ABC body untouched\r\n'));
      // CRLF preserved consistently
      expect(text.contains('\r\n'), isTrue);
    });

    test('transposes minor keys, enharmonic respelling (F# -> Gb), {meta: key}, and scopes to active {new_song} slice', () {
      const multiSong = '{title: Song One}\n'
          '{meta: key Am}\n'
          '[Am]First [F]song [E7]chords\n'
          '{new_song}\n'
          '{title: Song Two}\n'
          '{key: F#}\n'
          '[F#]Second [C#]song [B]chords\n';

      final doc = ChordProDocument(multiSong);
      // Transpose only Song One (cursor at offset 0): Am -> Dm (flat-key preference)
      final song1 = doc.transposeToKey(targetKey: 'Dm', cursorOffset: 0);
      expect(song1.fromKey, 'Am');
      expect(song1.toKey, 'Dm');
      expect(song1.semitones, 5);
      expect(song1.document.text, contains('{meta: key Dm}'));
      expect(song1.document.text, contains('[Dm]First [Bb]song [A7]chords'));
      // Song Two untouched!
      expect(song1.document.text, contains('{key: F#}'));
      expect(song1.document.text, contains('[F#]Second [C#]song [B]chords'));

      // Transpose only Song Two (cursor inside Song Two): F# -> Gb (0 semitones enharmonic respelling)
      final song2Offset = multiSong.indexOf('Song Two');
      final song2 = doc.transposeToKey(targetKey: 'Gb', cursorOffset: song2Offset);
      expect(song2.fromKey, 'F#');
      expect(song2.toKey, 'Gb');
      expect(song2.semitones, 0);
      expect(song2.document.text, contains('{key: Gb}'));
      expect(song2.document.text, contains('[Gb]Second [Db]song [B]chords'));
      // Song One untouched!
      expect(song2.document.text, contains('{meta: key Am}'));
      expect(song2.document.text, contains('[Am]First [F]song [E7]chords'));
    });

    test('rejects missing/invalid {key} directive and invalid targetKey', () {
      final noKeyDoc = ChordProDocument('{title: Untitled}\n[C]Hello\n');
      expect(noKeyDoc.parsedKeyForOffset(0), isNull);
      expect(
        () => noKeyDoc.transposeToKey(targetKey: 'G'),
        throwsStateError,
      );

      final validDoc = ChordProDocument('{key: C}\n[C]Hello\n');
      expect(
        () => validDoc.transposeToKey(targetKey: 'NotAKey'),
        throwsArgumentError,
      );
    });
  });

  group('ChordProEditorView Change Key UI', () {
    testWidgets('prompts when {key} is missing, inserts {key: }, and transposes Bb -> G in wide and narrow layouts without auto-saving', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final store = _RecordingSongStore();
      final noKeySong = Song(
        file: const SongFile(path: '/songs/demo.chopro'),
        text: '{title: Demo}\n[Bb]Hello [Eb]world [F7]now\n',
        isMalformed: false,
      );

      await tester.pumpWidget(
        buildTestApp(
          home: ChordProEditorView(
            request: ChordProEditorRequest(
              rootDirectory: '/songs',
              song: noKeySong,
            ),
            store: store,
            preferencesRepository:
                SharedPreferencesChordProPreferencesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Missing {key} shows Song Key Required dialog and offers Insert key directive
      await tester.tap(find.byKey(const ValueKey<String>('editor_change_key')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('editor_change_key_missing_dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(
          const ValueKey<String>('editor_change_key_insert_directive'),
        ),
      );
      await tester.pumpAndSettle();

      final controller = tester
          .widget<TextField>(find.byKey(const ValueKey<String>('chordpro_source')))
          .controller!;
      expect(controller.text, startsWith('{key: }\n'));

      // 2. Specify {key: Bb}, open Change Key, select G, and apply
      controller.text = '{title: Demo}\n{key: Bb}\n[Bb]Hello [Eb]world [F7]now\n';
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('editor_change_key')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('editor_change_key_dialog')),
        findsOneWidget,
      );
      expect(find.text('Current key: Bb'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('change_key_target_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('G').last);
      await tester.pumpAndSettle();
      expect(find.text('Transposition: -3 semitone(s)'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('change_key_apply_button')),
      );
      await tester.pumpAndSettle();

      expect(controller.text, contains('{key: G}'));
      expect(controller.text, contains('[G]Hello [C]world [D7]now'));
      expect(store.saveCount, 0); // Never auto-saves!

      // 3. Narrow layout exposes Change key in overflow menu
      tester.view.physicalSize = const Size(420, 800);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('editor_more_actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change key'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('editor_change_key_dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('change_key_cancel_button')),
      );
      await tester.pumpAndSettle();
    });
  });
}
