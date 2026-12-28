import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/song_chord_charts_dialog.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../helpers/test_app.dart';

class _MemoryStore implements ChordProSongStore {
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
    return sourceFile ?? SongFile(path: '$rootDirectory/$fileName.chopro');
  }
}

class _MemoryPrefs implements ChordProPreferencesRepository {
  @override
  Future<List<String>> loadGlobalCustomDirectives() async => const <String>[];
  @override
  Future<void> addGlobalCustomDirective(String name) async {}
  @override
  Future<void> removeGlobalCustomDirective(String name) async {}
  @override
  Future<List<String>> loadChordPalette() async => const <String>['G', 'C', 'D'];
  @override
  Future<void> addChordToPalette(String chord) async {}
  @override
  Future<void> removeChordFromPalette(String chord) async {}
  @override
  Future<bool> isHintDismissed() async => true;
  @override
  Future<void> setHintDismissed(bool value) async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('SongChordChartScanner', () {
    test('scans unique chords, marks already-defined chords, and ignores annotations', () {
      const text = '''
{title: Acoustic Tune}
{key: G}
{define: G frets 3 2 0 0 0 3}
[G]Line one [*whisper] [Em]line two [C]line three [G]again [NotAChordXYZ]
''';
      final doc = ChordProDocument(text);
      final search = ChordChartSearchService();
      final guitarStd = BuiltInInstrumentCatalog.findTuning(
        ChordInstrument.guitar,
        'standard',
      );
      final state = SongChartsState(
        instrument: ChordInstrument.guitar,
        activeTuning: guitarStd,
        query: '',
        aspect: ChordSearchAspect.all,
        searchResult: ChordChartSearchResult(
          query: '',
          instrument: ChordInstrument.guitar,
          tuning: guitarStd,
          parsedChord: null,
          charts: const <ChordChart>[],
        ),
        favorites: const <ChordChart>[],
      );

      final entries = SongChordChartScanner.scan(
        document: doc,
        chartsState: state,
        searchService: search,
      );
      expect(
        entries.map((e) => e.chordName).toList(),
        ['G', 'Em', 'C', 'NotAChordXYZ'],
      );
      expect(entries[0].alreadyDefined, isTrue);
      expect(entries[0].hasChart, isTrue);
      expect(entries[1].alreadyDefined, isFalse);
      expect(entries[1].hasChart, isTrue);
      expect(entries[2].alreadyDefined, isFalse);
      expect(entries[2].hasChart, isTrue);
      expect(entries[3].hasChart, isFalse);
    });

    test('insertDefinesIntoSong places defines cleanly after header metadata preserving line endings', () {
      const crlfSong =
          '{title: Demo}\r\n{key: G}\r\n\r\n{start_of_verse}\r\n[G]Hello [C]world\r\n{end_of_verse}\r\n';
      final inserted = SongChordChartScanner.insertDefinesIntoSong(
        text: crlfSong,
        defines: const [
          '{define: G base-fret 1 frets 3 2 0 0 0 3}',
          '{define: C base-fret 1 frets x 3 2 0 1 0}',
        ],
        lineEnding: '\r\n',
      );
      expect(
        inserted,
        '{title: Demo}\r\n{key: G}\r\n'
        '{define: G base-fret 1 frets 3 2 0 0 0 3}\r\n'
        '{define: C base-fret 1 frets x 3 2 0 1 0}\r\n'
        '\r\n{start_of_verse}\r\n[G]Hello [C]world\r\n{end_of_verse}\r\n',
      );

      // Empty defines is a no-op; empty document and header-only document work cleanly.
      expect(
        SongChordChartScanner.insertDefinesIntoSong(
          text: crlfSong,
          defines: const [],
          lineEnding: '\r\n',
        ),
        crlfSong,
      );
      expect(
        SongChordChartScanner.insertDefinesIntoSong(
          text: '',
          defines: const ['{define: G frets 3 2 0 0 0 3}'],
          lineEnding: '\n',
        ),
        '{define: G frets 3 2 0 0 0 3}\n',
      );
      expect(
        SongChordChartScanner.insertDefinesIntoSong(
          text: '{title: Only Header}',
          defines: const ['{define: G frets 3 2 0 0 0 3}'],
          lineEnding: '\n',
        ),
        '{title: Only Header}\n{define: G frets 3 2 0 0 0 3}\n',
      );
    });
  });

  group('SongChordChartsDialog & ChordProEditorView integration', () {
    testWidgets('scans song chords from editor Charts picker, cycles voicings, and inserts selected defines', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const songText =
          '{title: Wild Thing}\n'
          '{key: A}\n'
          '{define: A base-fret 1 frets x 0 2 2 2 0}\n'
          '[A]Wild thing [D]you make my [E]heart sing\n';

      await tester.pumpWidget(
        ProviderScope(
          child: buildLocalizedMaterialApp(
            home: ChordProEditorView(
              request: ChordProEditorRequest(
                rootDirectory: '/songs',
                song: Song(
                  file: SongFile(path: '/songs/wild_thing.chopro'),
                  text: songText,
                  isMalformed: false,
                ),
              ),
              store: _MemoryStore(),
              preferencesRepository: _MemoryPrefs(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Chord charts picker from the editor toolbar.
      await tester.tap(find.byKey(const ValueKey<String>('editor_open_charts')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('editor_scan_song_chords_button')),
        findsOneWidget,
      );

      // Tap "Scan song chords (3)" to open SongChordChartsDialog.
      await tester.tap(
        find.byKey(const ValueKey<String>('editor_scan_song_chords_button')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('song_chord_charts_dialog')),
        findsOneWidget,
      );
      expect(find.text('Already defined'), findsOneWidget);
      // A is already defined, so D and E (2 missing) are selected by default.
      expect(find.text('Add 2 chord charts'), findsOneWidget);

      // Cycle voicing on D, test Select all / Clear / Select missing / checkbox toggle.
      final nextD = find.byKey(const ValueKey<String>('scan_chord_next_D'));
      if (nextD.evaluate().isNotEmpty) {
        await tester.tap(nextD);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('scan_chord_prev_D')),
        );
        await tester.pumpAndSettle();
      }
      await tester.tap(
        find.byKey(const ValueKey<String>('scan_chords_select_all')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Add 3 chord charts'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('scan_chords_clear')));
      await tester.pumpAndSettle();
      expect(find.text('Add 0 chord charts'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('scan_chords_select_missing')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Add 2 chord charts'), findsOneWidget);

      // Uncheck E then re-check E.
      await tester.tap(
        find.byKey(const ValueKey<String>('scan_chord_checkbox_E')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Add 1 chord charts'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('scan_chord_checkbox_E')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Add 2 chord charts'), findsOneWidget);

      // Apply to insert D and E {define: ...} directives into the song.
      await tester.tap(
        find.byKey(const ValueKey<String>('scan_chords_apply_button')),
      );
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(
        find.byKey(const ValueKey<String>('chordpro_source')),
      );
      final updated = field.controller!.text;
      expect(updated, contains('{define: D '));
      expect(updated, contains('{define: E '));
      // Inserted in header before lyrics.
      expect(updated.indexOf('{define: D '), lessThan(updated.indexOf('[A]Wild')));
    });

    testWidgets('SongChordChartsDialog handles empty scanned chord list cleanly', (
      tester,
    ) async {
      final guitarStd = BuiltInInstrumentCatalog.findTuning(
        ChordInstrument.guitar,
        'standard',
      );
      await tester.pumpWidget(
        buildLocalizedMaterialApp(
          home: Scaffold(
            body: SongChordChartsDialog(
              entries: const [],
              chartsState: SongChartsState(
                instrument: ChordInstrument.guitar,
                activeTuning: guitarStd,
                query: '',
                aspect: ChordSearchAspect.all,
                searchResult: ChordChartSearchResult(
                  query: '',
                  instrument: ChordInstrument.guitar,
                  tuning: guitarStd,
                  parsedChord: null,
                  charts: const <ChordChart>[],
                ),
                favorites: const <ChordChart>[],
              ),
              l10n: EnglishAppLocalizations(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('No inline [Chord] tokens were found in this song yet.'),
        findsOneWidget,
      );
    });
  });
}
