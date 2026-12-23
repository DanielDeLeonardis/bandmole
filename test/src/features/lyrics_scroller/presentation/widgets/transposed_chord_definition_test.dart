import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/views/song_view.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/transposed_chord_definition_resolver.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../helpers/test_app.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('buildTransposedChordDefinitionResolver resolves guitar, ukulele, bass, favorites, and falls back for unknown string counts', () {
    final searchService = ChordChartSearchService();
    final favA = searchService
        .search(query: 'A', instrument: ChordInstrument.guitar, maxResults: 2)
        .charts
        .last;

    SongChartsState stateFor(
      ChordInstrument instrument, {
      List<ChordChart> favorites = const <ChordChart>[],
    }) => SongChartsState(
      instrument: instrument,
      activeTuning: instrument.defaultTuning,
      query: '',
      aspect: ChordSearchAspect.all,
      searchResult: ChordChartSearchResult(
        query: '',
        instrument: instrument,
        tuning: instrument.defaultTuning,
        parsedChord: null,
        charts: const <ChordChart>[],
      ),
      favorites: favorites,
    );

    // 1. Guitar 6-string prefers user favorite when available.
    final guitarResolver = buildTransposedChordDefinitionResolver(
      chartsState: stateFor(ChordInstrument.guitar, favorites: [favA]),
      searchService: searchService,
    );
    final resolvedA = guitarResolver(
      'A',
      const SongChordDefinition(
        name: 'G',
        baseFret: 1,
        frets: ['3', '2', '0', '0', '0', '3'],
        diagramEnabled: true,
      ),
    );
    expect(resolvedA, isNotNull);
    expect(resolvedA!.name, 'A');
    expect(resolvedA.frets, favA.relativeFretTokens);

    // 1b. Barred chords (e.g. F on guitar) populate barres metadata.
    final resolvedF = guitarResolver(
      'F',
      const SongChordDefinition(
        name: 'E',
        baseFret: 1,
        frets: ['0', '2', '2', '1', '0', '0'],
        diagramEnabled: true,
      ),
    );
    expect(resolvedF, isNotNull);
    expect(resolvedF!.barres, isNotEmpty);

    // Chromatic shift preserves explicit barres when resolver returns null.
    final shiftedBarred = SongFormatter.transposeChordDefinition(
      const SongChordDefinition(
        name: 'F',
        baseFret: 1,
        frets: ['1', '3', '3', '2', '1', '1'],
        barres: [SongChordBarre(relativeFret: 1, startString: 1, endString: 6)],
        diagramEnabled: true,
      ),
      2,
    );
    expect(shiftedBarred.name, 'G');
    expect(shiftedBarred.barres, hasLength(1));
    expect(shiftedBarred.barres.single.startString, 1);
    expect(shiftedBarred.barres.single.endString, 6);

    // 2. 4-string defaults to ukulele unless bass is active.
    final ukeResolver = buildTransposedChordDefinitionResolver(
      chartsState: stateFor(ChordInstrument.ukulele),
      searchService: searchService,
    );
    final resolvedDmaj7Uke = ukeResolver(
      'Dmaj7',
      const SongChordDefinition(
        name: 'Cmaj7',
        baseFret: 1,
        frets: ['0', '0', '0', '2'],
        diagramEnabled: true,
      ),
    );
    expect(resolvedDmaj7Uke, isNotNull);
    expect(resolvedDmaj7Uke!.frets, hasLength(4));

    final bassResolver = buildTransposedChordDefinitionResolver(
      chartsState: stateFor(ChordInstrument.bass),
      searchService: searchService,
    );
    final resolvedABass = bassResolver(
      'A',
      const SongChordDefinition(
        name: 'G',
        baseFret: 1,
        frets: ['3', '2', '0', '0'],
        diagramEnabled: true,
      ),
    );
    expect(resolvedABass, isNotNull);
    expect(resolvedABass!.frets, hasLength(4));

    // 3. Unparseable chord or unsupported 8-string instrument returns null so chromatic shift handles it.
    expect(
      guitarResolver(
        'NotAChord!!!',
        const SongChordDefinition(
          name: 'G',
          baseFret: 1,
          frets: ['3', '2', '0', '0', '0', '3'],
          diagramEnabled: true,
        ),
      ),
      isNull,
    );
    expect(
      guitarResolver(
        'A',
        const SongChordDefinition(
          name: 'G',
          baseFret: 1,
          frets: ['0', '0', '0', '0', '0', '0', '0', '0'],
          diagramEnabled: true,
        ),
      ),
      isNull,
    );

    // 4. Keyboard and 5-string/7-string definitions resolve cleanly.
    final resolvedKeys = guitarResolver(
      'D',
      const SongChordDefinition(
        name: 'C',
        baseFret: 1,
        frets: <String>[],
        keys: <int>[0, 4, 7],
        diagramEnabled: true,
      ),
    );
    expect(resolvedKeys, isNotNull);
    expect(resolvedKeys!.keys, isNotEmpty);

    final resolvedBanjo = guitarResolver(
      'A',
      const SongChordDefinition(
        name: 'G',
        baseFret: 1,
        frets: ['0', '0', '0', '0', '0'],
        diagramEnabled: true,
      ),
    );
    expect(resolvedBanjo, isNotNull);
    expect(resolvedBanjo!.frets, hasLength(5));

    final resolvedGuitar7 = guitarResolver(
      'A',
      const SongChordDefinition(
        name: 'G',
        baseFret: 1,
        frets: ['x', '3', '2', '0', '0', '0', '3'],
        diagramEnabled: true,
      ),
    );
    expect(resolvedGuitar7, isNotNull);
    expect(resolvedGuitar7!.frets, hasLength(7));
  });

  testWidgets('SongView updates displayed chord diagram definitions when transposing key up and back to 0', (tester) async {
    const songText = '''
{title: Transpose Diagram Test}
{key: G}
{define: G base-fret 1 frets 3 2 0 0 0 3 fingers 2 1 0 0 0 3}

[G]Hello transposed [D]world
''';

    await tester.pumpWidget(
      buildTestApp(
        home: const SongView(text: songText, canTranspose: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('chord-diagram-G')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('chord-diagram-A')), findsNothing);

    // Transpose up +2 semitones: G -> A.
    final upButton = find.byIcon(Icons.add_circle_outline);
    await tester.tap(upButton);
    await tester.pumpAndSettle();
    await tester.tap(upButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('chord-diagram-G')), findsNothing);
    expect(find.byKey(const ValueKey<String>('chord-diagram-A')), findsOneWidget);

    // Reset transpose back to 0 -> original G diagram returns.
    await tester.tap(find.byIcon(Icons.restart_alt));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('chord-diagram-G')), findsOneWidget);
  });

  testWidgets('SongView deduplicates sibling diagram keys when enharmonic chords transpose to the same name and renders barres', (tester) async {
    const songText = '''
{title: Enharmonic & Barre Test}
{define: E base-fret 1 frets 0 2 2 1 0 0}
{define: C# base-fret 4 frets x 1 3 3 3 1}
{define: Db base-fret 4 frets x 1 3 3 3 1}

[E]Open [C#]Sharp [Db]Flat
''';

    await tester.pumpWidget(
      buildTestApp(
        home: const SongView(text: songText, canTranspose: true),
      ),
    );
    await tester.pumpAndSettle();

    // Transpose +1 semitone: E -> F (barred chord), C# -> D, Db -> D (duplicate key guard).
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('chord-diagram-F')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('chord-diagram-D')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('chord-diagram-D-2')), findsOneWidget);
  });
}
