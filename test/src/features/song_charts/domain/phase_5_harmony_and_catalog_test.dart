import 'package:bandmole/src/features/chordpro_editor/domain/text_to_chordpro_converter.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_catalog.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_name_formatter.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Phase 5 ParsedChord harmony engine', () {
    test('parses diminished fifth / flat-5 and diminished families', () {
      final flat5Cases = <String, ({String canonical, Set<int> intervals})>{
        'Cb5': (canonical: 'Cb5', intervals: {0, 4, 6}),
        'C-5': (canonical: 'Cb5', intervals: {0, 4, 6}),
        'Cdim5': (canonical: 'Cb5', intervals: {0, 4, 6}),
        'C(b5)': (canonical: 'Cb5', intervals: {0, 4, 6}),
        'G7b5': (canonical: 'G7b5', intervals: {0, 4, 6, 10}),
        'G7-5': (canonical: 'G7b5', intervals: {0, 4, 6, 10}),
        'G7dim5': (canonical: 'G7b5', intervals: {0, 4, 6, 10}),
        'D9b5': (canonical: 'D9b5', intervals: {0, 4, 6, 10, 2}),
        'D9-5': (canonical: 'D9b5', intervals: {0, 4, 6, 10, 2}),
        'Cmaj7b5': (canonical: 'Cmaj7b5', intervals: {0, 4, 6, 11}),
        'Cmaj7-5': (canonical: 'Cmaj7b5', intervals: {0, 4, 6, 11}),
        'Bm7b5': (canonical: 'Bm7b5', intervals: {0, 3, 6, 10}),
        'Bm7-5': (canonical: 'Bm7b5', intervals: {0, 3, 6, 10}),
        'Bø': (canonical: 'Bm7b5', intervals: {0, 3, 6, 10}),
        'Bø7': (canonical: 'Bm7b5', intervals: {0, 3, 6, 10}),
        'Bmin7b5': (canonical: 'Bm7b5', intervals: {0, 3, 6, 10}),
        'Cdim': (canonical: 'Cdim', intervals: {0, 3, 6}),
        'C°': (canonical: 'Cdim', intervals: {0, 3, 6}),
        'Co': (canonical: 'Cdim', intervals: {0, 3, 6}),
        'Cdim7': (canonical: 'Cdim7', intervals: {0, 3, 6, 9}),
        'C°7': (canonical: 'Cdim7', intervals: {0, 3, 6, 9}),
        'Co7': (canonical: 'Cdim7', intervals: {0, 3, 6, 9}),
        'Cdim(maj7)': (canonical: 'Cdim(maj7)', intervals: {0, 3, 6, 11}),
        'C°maj7': (canonical: 'Cdim(maj7)', intervals: {0, 3, 6, 11}),
        'Co(maj7)': (canonical: 'Cdim(maj7)', intervals: {0, 3, 6, 11}),
      };

      for (final entry in flat5Cases.entries) {
        final parsed = ParsedChord.tryParse(entry.key);
        expect(parsed, isNotNull, reason: 'Failed to parse ${entry.key}');
        expect(parsed!.canonicalName, entry.value.canonical, reason: entry.key);
        expect(parsed.intervals, entry.value.intervals, reason: entry.key);
      }

      // Disambiguate flat/sharp-root power chords vs altered 5ths on natural roots.
      expect(ParsedChord.tryParse('Db5')!.canonicalName, 'Db5');
      expect(ParsedChord.tryParse('Db5')!.intervals, {0, 7});
      expect(ParsedChord.tryParse('Bb5')!.canonicalName, 'Bb5');
      expect(ParsedChord.tryParse('Bb5')!.intervals, {0, 7});
      expect(ParsedChord.tryParse('C#5')!.canonicalName, 'C#5');
      expect(ParsedChord.tryParse('C#5')!.intervals, {0, 7});
      expect(ParsedChord.tryParse('D(b5)')!.canonicalName, 'D(b5)');
      expect(ParsedChord.tryParse('D(b5)')!.intervals, {0, 4, 6});
      expect(ParsedChord.tryParse('D-5')!.canonicalName, 'D(b5)');
      expect(ParsedChord.tryParse('C+5')!.canonicalName, 'C(#5)');
      expect(ParsedChord.tryParse('Fb5')!.canonicalName, 'Fb5');
      expect(ParsedChord.tryParse('Fb5')!.intervals, {0, 4, 6});
    });

    test('parses augmented / sharp-5 and altered dominant families', () {
      final augCases = <String, Set<int>>{
        'Gaug': {0, 4, 8},
        'G+': {0, 4, 8},
        'Caug5': {0, 4, 8},
        'C+5': {0, 4, 8},
        'C7#5': {0, 4, 8, 10},
        'C7+5': {0, 4, 8, 10},
        'Caug7': {0, 4, 8, 10},
        'C+7': {0, 4, 8, 10},
        'Cmaj7#5': {0, 4, 8, 11},
        'Cmaj7+5': {0, 4, 8, 11},
        'C9#5': {0, 4, 8, 10, 2},
        'C9+5': {0, 4, 8, 10, 2},
        'E7#5#9': {0, 4, 8, 10, 3},
        'E7+5+9': {0, 4, 8, 10, 3},
        'G7#5b9': {0, 4, 8, 10, 1},
        'G7+5-9': {0, 4, 8, 10, 1},
      };

      for (final entry in augCases.entries) {
        final parsed = ParsedChord.tryParse(entry.key);
        expect(parsed, isNotNull, reason: 'Failed to parse ${entry.key}');
        expect(parsed!.intervals, entry.value, reason: entry.key);
      }
    });

    test('parses extensions, additions, forgiving aliases, and omissions', () {
      final f6ad9 = ParsedChord.tryParse('F6ad9')!;
      expect(f6ad9.canonicalName, 'F6add9');
      expect(f6ad9.intervals, {0, 4, 7, 9, 2});

      final f6add9 = ParsedChord.tryParse('F6add9')!;
      expect(f6add9.canonicalName, 'F6add9');
      expect(f6add9.intervals, {0, 4, 7, 9, 2});

      final dm69 = ParsedChord.tryParse('Dm6/9')!;
      expect(dm69.canonicalName, 'Dm6/9');
      expect(dm69.intervals, {0, 3, 7, 9, 2});

      final extCases = <String, Set<int>>{
        'C6': {0, 4, 7, 9},
        'Am6': {0, 3, 7, 9},
        'Cadd2': {0, 4, 7, 2},
        'Cad2': {0, 4, 7, 2},
        'Cadd4': {0, 4, 7, 5},
        'Cad4': {0, 4, 7, 5},
        'Cadd9': {0, 4, 7, 2},
        'Cad9': {0, 4, 7, 2},
        'Cadd11': {0, 4, 7, 5},
        'Cad11': {0, 4, 7, 5},
        'Cadd13': {0, 4, 7, 9},
        'Cad13': {0, 4, 7, 9},
        'G7sus4': {0, 5, 7, 10},
        'G9sus4': {0, 5, 7, 10, 2},
        'G13sus4': {0, 5, 7, 10, 2, 9},
        'C9': {0, 4, 7, 10, 2},
        'Cm9': {0, 3, 7, 10, 2},
        'Cmaj9': {0, 4, 7, 11, 2},
        'C11': {0, 4, 7, 10, 2, 5},
        'Cm11': {0, 3, 7, 10, 2, 5},
        'Cmaj11': {0, 4, 7, 11, 2, 5},
        'C13': {0, 4, 7, 10, 2, 5, 9},
        'Cm13': {0, 3, 7, 10, 2, 5, 9},
        'Cmaj13': {0, 4, 7, 11, 2, 5, 9},
        'C7alt': {0, 4, 10, 1, 3, 6, 8},
        'C7b9': {0, 4, 7, 10, 1},
        'C7#9': {0, 4, 7, 10, 3},
        'C7#11': {0, 4, 7, 10, 6},
        'Cmaj7#11': {0, 4, 7, 11, 6},
        'C7b13': {0, 4, 7, 10, 8},
        'C5': {0, 7},
        'C(no3)': {0, 7},
        'C(no5)': {0, 4},
      };

      for (final entry in extCases.entries) {
        final parsed = ParsedChord.tryParse(entry.key);
        expect(parsed, isNotNull, reason: 'Failed to parse ${entry.key}');
        expect(parsed!.intervals, entry.value, reason: entry.key);
      }
    });

    test('computes inversions, available filters, and interval formulas', () {
      expect(ParsedChord.tryParse('C')!.inversion, ChordInversion.rootPosition);
      expect(
        ParsedChord.tryParse('C/C')!.inversion,
        ChordInversion.rootPosition,
      );
      expect(
        ParsedChord.tryParse('C/E')!.inversion,
        ChordInversion.firstInversion,
      );
      expect(
        ParsedChord.tryParse('C/G')!.inversion,
        ChordInversion.secondInversion,
      );
      expect(
        ParsedChord.tryParse('G7/B')!.inversion,
        ChordInversion.firstInversion,
      );
      expect(
        ParsedChord.tryParse('G7/D')!.inversion,
        ChordInversion.secondInversion,
      );
      expect(
        ParsedChord.tryParse('G7/F')!.inversion,
        ChordInversion.thirdInversion,
      );
      expect(
        ParsedChord.tryParse('C6/A')!.inversion,
        ChordInversion.thirdInversion,
      );
      expect(
        ParsedChord.tryParse('Csus4/F')!.inversion,
        ChordInversion.firstInversion,
      );
      expect(
        ParsedChord.tryParse('C/D')!.inversion,
        ChordInversion.slashNonChordTone,
      );

      final c = ParsedChord.tryParse('C')!;
      expect(c.availableInversionFilters, [
        ChordInversionFilter.all,
        ChordInversionFilter.root,
        ChordInversionFilter.first,
        ChordInversionFilter.second,
      ]);
      expect(c.bassPitchClassForInversion(ChordInversionFilter.all), isNull);
      expect(c.bassPitchClassForInversion(ChordInversionFilter.root), 0);
      expect(c.bassPitchClassForInversion(ChordInversionFilter.first), 4);
      expect(c.bassPitchClassForInversion(ChordInversionFilter.second), 7);
      expect(c.bassPitchClassForInversion(ChordInversionFilter.third), isNull);

      final g7 = ParsedChord.tryParse('G7')!;
      expect(g7.availableInversionFilters, ChordInversionFilter.values);
      expect(g7.bassPitchClassForInversion(ChordInversionFilter.third), 5);

      expect(ParsedChord.tryParse('F6ad9')!.intervalFormula, '1 3 5 6 9');
      expect(ParsedChord.tryParse('G7b5')!.intervalFormula, '1 3 b5 b7');
      expect(ParsedChord.tryParse('Cdim7')!.intervalFormula, '1 b3 b5 bb7');
      expect(ParsedChord.tryParse('C/E')!.intervalFormula, '1 3 5 (E bass)');
      expect(ParsedChord.tryParse('Dsus2')!.intervalFormula, '1 2 5');
      expect(ParsedChord.tryParse('Asus4')!.intervalFormula, '1 4 5');
      expect(ParsedChord.tryParse('D|C')!.intervalFormula, '1 3 5 | 1 3 5');
    });

    test('parses pipe-delimited polychords and rejects malformed pipes', () {
      final dOverC = ParsedChord.tryParse('D|C')!;
      expect(dOverC.isPolychord, isTrue);
      expect(dOverC.isSlashChord, isFalse);
      expect(dOverC.canonicalName, 'D|C');
      expect(dOverC.upperChord!.canonicalName, 'D');
      expect(dOverC.lowerChord!.canonicalName, 'C');
      expect(dOverC.rootPitchClass, 0);
      expect(dOverC.bassPitchClass, 0);
      expect(dOverC.pitchClasses, {0, 4, 7, 2, 6, 9});
      expect(dOverC.availableInversionFilters, [ChordInversionFilter.all]);

      final fSharpMinOverG = ParsedChord.tryParse('F#m|G')!;
      expect(fSharpMinOverG.isPolychord, isTrue);
      expect(fSharpMinOverG.upperChord!.canonicalName, 'F#m');
      expect(fSharpMinOverG.lowerChord!.canonicalName, 'G');

      final ebOverC7 = ParsedChord.tryParse('Eb|C7')!;
      expect(ebOverC7.isPolychord, isTrue);
      expect(ebOverC7.preferFlats, isTrue);
      expect(ebOverC7.upperChord!.canonicalName, 'Eb');
      expect(ebOverC7.lowerChord!.canonicalName, 'C7');

      expect(ParsedChord.tryParse('|C'), isNull);
      expect(ParsedChord.tryParse('D|'), isNull);
      expect(ParsedChord.tryParse('D|C|G'), isNull);
      expect(ParsedChord.tryParse('D|H7'), isNull);
    });
  });

  group('Phase 5 ChordNameFormatter', () {
    test('formats full musical names accurately across all chord families', () {
      final expectedNames = <String, String>{
        'C': 'C major',
        'Am': 'A minor',
        'E5': 'E power chord (fifth)',
        'C(no3)': 'C major (no third)',
        'C(no5)': 'C major (no fifth)',
        'F6add9': 'F major sixth added ninth',
        'F6ad9': 'F major sixth added ninth',
        'F6/9': 'F major six-nine',
        'Dm6/9': 'D minor six-nine',
        'Cb5': 'C major diminished fifth (flat five)',
        'C-5': 'C major diminished fifth (flat five)',
        'Cdim5': 'C major diminished fifth (flat five)',
        'C+5': 'C major augmented fifth (sharp five)',
        'G7b5': 'G dominant seventh diminished fifth',
        'D9b5': 'D dominant ninth diminished fifth',
        'Cmaj7b5': 'C major seventh diminished fifth',
        'Bm7b5': 'B half-diminished seventh',
        'Bø': 'B half-diminished seventh',
        'Bø7': 'B half-diminished seventh',
        'Bmin7b5': 'B half-diminished seventh',
        'Cdim': 'C diminished',
        'C°': 'C diminished',
        'Cdim7': 'C diminished seventh',
        'Cdim(maj7)': 'C diminished major seventh',
        'Gaug': 'G augmented',
        'Caug7': 'C augmented seventh',
        'C7#5': 'C dominant seventh augmented fifth',
        'Cmaj7#5': 'C major seventh augmented fifth',
        'C9#5': 'C dominant ninth augmented fifth',
        'E7#5#9': 'E dominant seventh augmented fifth sharp ninth',
        'G7#5b9': 'G dominant seventh augmented fifth flat ninth',
        'Cmaj7': 'C major seventh',
        'CmMaj7': 'C minor major seventh',
        'Cm(maj9)': 'C minor major ninth',
        'Cm7': 'C minor seventh',
        'G6': 'G major sixth',
        'Am6': 'A minor sixth',
        'C7alt': 'C altered dominant seventh',
        'G7sus4': 'G dominant seventh suspended fourth',
        'Dsus2': 'D suspended second',
        'Asus4': 'A suspended fourth',
        'Cadd2': 'C major added second',
        'Cadd4': 'C major added fourth',
        'Cadd9': 'C major added ninth',
        'Cadd11': 'C major added eleventh',
        'Cadd13': 'C major added thirteenth',
        'Cmaj7#11': 'C major seventh sharp eleventh',
        'G7b13': 'G dominant seventh flat thirteenth',
        'C/E': 'C major — 1st inversion (E bass)',
        'C/G': 'C major — 2nd inversion (G bass)',
        'G7/B': 'G dominant seventh — 1st inversion (B bass)',
        'G7/D': 'G dominant seventh — 2nd inversion (D bass)',
        'G7/F': 'G dominant seventh — 3rd inversion (F bass)',
        'C/D': 'C major over D bass',
        'D|C': 'D major over C major (polychord)',
        'F#m|G': 'F# minor over G major (polychord)',
        'Eb|C7': 'Eb major over C dominant seventh (polychord)',
        'invalid': '',
      };

      for (final entry in expectedNames.entries) {
        expect(
          ChordNameFormatter.fullNameForSymbol(entry.key),
          entry.value,
          reason: 'Mismatch for ${entry.key}',
        );
      }
    });
  });

  group('Phase 5 ChordCatalog', () {
    test('exposes >700 structured entries and searches by symbol, alias, and full name', () {
      expect(ChordCatalog.entries.length, greaterThan(700));

      final defaults = ChordCatalog.search('');
      expect(defaults, isNotEmpty);
      expect(defaults.map((e) => e.symbol), containsAll(['C', 'F6add9', 'D|C']));

      final typoAlias = ChordCatalog.search('F6ad9');
      expect(typoAlias.first.symbol, 'F6add9');
      expect(typoAlias.first.fullName, 'F major sixth added ninth');
      expect(typoAlias.first.intervalFormula, '1 3 5 6 9');

      final dimAlias = ChordCatalog.search('C°');
      expect(dimAlias.first.symbol, 'Cdim');

      final halfDimAlias = ChordCatalog.search('Bø');
      expect(halfDimAlias.first.symbol, 'Bm7b5');

      final byNameFlat5 = ChordCatalog.search('diminished fifth');
      expect(byNameFlat5, isNotEmpty);
      expect(
        byNameFlat5.any((e) => e.symbol.endsWith('b5')),
        isTrue,
      );

      final byNameSixAddNine = ChordCatalog.search('sixth added ninth');
      expect(byNameSixAddNine, isNotEmpty);
      expect(
        byNameSixAddNine.any((e) => e.symbol.endsWith('6add9')),
        isTrue,
      );

      final byNameHalfDim = ChordCatalog.search('half-diminished');
      expect(byNameHalfDim, isNotEmpty);
      expect(
        byNameHalfDim.every((e) => e.symbol.endsWith('m7b5')),
        isTrue,
      );

      final multiWordName = ChordCatalog.search('dominant flat ninth');
      expect(multiWordName, isNotEmpty);

      final dynamicPoly = ChordCatalog.search('Em|D');
      expect(dynamicPoly.first.symbol, 'Em|D');
      expect(dynamicPoly.first.category, ChordCategory.polychords);

      final dynamicSlash = ChordCatalog.search('Amaj7/C#');
      expect(dynamicSlash.first.symbol, 'Amaj7/C#');
      expect(dynamicSlash.first.category, ChordCategory.inversionsAndSlash);

      // Every shorthand reference entry parses cleanly and covers all categories.
      final coveredCategories = ChordCatalog.shorthandReference
          .map((e) => e.category)
          .toSet();
      expect(coveredCategories, ChordCategory.values.toSet());
      for (final ref in ChordCatalog.shorthandReference) {
        expect(
          ParsedChord.tryParse(ref.example),
          isNotNull,
          reason: 'Shorthand example ${ref.example} should parse cleanly',
        );
      }
    });
  });

  group('Phase 5 polychord and inversion chart generation', () {
    test('generates polychords on Piano, Guitar, and Ukulele with upper/lower labels and JSON round-trip', () {
      final service = ChordChartSearchService();

      for (final poly in const ['D|C', 'F#m|G', 'Eb|C7']) {
        final pianoRes = service.search(
          query: poly,
          instrument: ChordInstrument.piano,
        );
        expect(pianoRes.parsedChord?.isPolychord, isTrue);
        expect(pianoRes.charts, isNotEmpty, reason: 'Piano $poly');
        final topPiano = pianoRes.charts.first;
        expect(topPiano.isPolychord, isTrue);
        expect(topPiano.voicingType, ChordVoicingType.polychord);
        expect(topPiano.polychordLowerLabel, isNotNull);
        expect(topPiano.polychordUpperLabel, isNotNull);
        expect(topPiano.intervals.any((i) => i.startsWith('L:')), isTrue);
        expect(topPiano.intervals.any((i) => i.startsWith('U:')), isTrue);

        // JSON round-trip preserves polychord fields & lowestPitchClass.
        final restored = ChordChart.fromJson(topPiano.toJson());
        expect(restored.polychordLowerLabel, topPiano.polychordLowerLabel);
        expect(restored.polychordUpperLabel, topPiano.polychordUpperLabel);
        expect(restored.lowestPitchClass, topPiano.lowestPitchClass);
        expect(restored.voicingType, ChordVoicingType.polychord);

        final guitarRes = service.search(
          query: poly,
          instrument: ChordInstrument.guitar,
        );
        expect(guitarRes.charts, isNotEmpty, reason: 'Guitar $poly');
        expect(guitarRes.charts.first.isPolychord, isTrue);
        expect(guitarRes.charts.first.polychordLowerLabel, isNotNull);
        expect(guitarRes.charts.first.polychordUpperLabel, isNotNull);

        final ukeRes = service.search(
          query: poly,
          instrument: ChordInstrument.ukulele,
        );
        expect(ukeRes.charts, isNotEmpty, reason: 'Ukulele $poly');
      }
    });

    test('filters voicings by inversion on Guitar and Piano with matching bass pitch class', () {
      final service = ChordChartSearchService();

      // G7 inversions: Root=G(7), 1st=B(11), 2nd=D(2), 3rd=F(5)
      final expectedBass = <ChordInversionFilter, int>{
        ChordInversionFilter.root: 7,
        ChordInversionFilter.first: 11,
        ChordInversionFilter.second: 2,
        ChordInversionFilter.third: 5,
      };

      for (final instrument in const [
        ChordInstrument.guitar,
        ChordInstrument.piano,
      ]) {
        for (final entry in expectedBass.entries) {
          final result = service.search(
            query: 'G7',
            instrument: instrument,
            inversionFilter: entry.key,
          );
          expect(result.inversionFilter, entry.key);
          expect(
            result.charts,
            isNotEmpty,
            reason: '${instrument.id} G7 ${entry.key.id}',
          );
          for (final chart in result.charts) {
            expect(
              chart.lowestPitchClass,
              entry.value,
              reason:
                  '${instrument.id} G7 ${entry.key.id} chart ${chart.id} had bass ${chart.lowestPitchClass}',
            );
          }
        }
      }

      // Requesting 3rd inversion on a 3-note triad (C) falls back safely to All.
      final cThird = service.search(
        query: 'C',
        instrument: ChordInstrument.guitar,
        inversionFilter: ChordInversionFilter.third,
      );
      expect(cThird.inversionFilter, ChordInversionFilter.all);
      expect(cThird.charts, isNotEmpty);

      // Re-entrant High-G Ukulele inversion filtering and LRU cache hit path.
      final ukeFirst1 = service.search(
        query: 'C',
        instrument: ChordInstrument.ukulele,
        inversionFilter: ChordInversionFilter.first,
      );
      final ukeFirst2 = service.search(
        query: 'C',
        instrument: ChordInstrument.ukulele,
        inversionFilter: ChordInversionFilter.first,
      );
      expect(ukeFirst1.charts, isNotEmpty);
      expect(ukeFirst2.charts.length, ukeFirst1.charts.length);
    });
  });

  group('Phase 5 tech debt regressions (TD-24 to TD-30)', () {
    test('TD-24: SongFormatter.transposeChord handles polychords, 6/9, and Cb5/Fb5 cleanly', () {
      expect(SongFormatter.transposeChord('D|C', 2), 'E|D');
      expect(SongFormatter.transposeChord('F#m|G', 1), 'Gm|G#');
      expect(SongFormatter.transposeChord('Eb|C7', -2), 'Db|A#7');
      expect(SongFormatter.transposeChord('D|C|G', 2), 'D|C|G');

      expect(SongFormatter.transposeChord('C6/9', 2), 'D6/9');
      expect(SongFormatter.transposeChord('Dm6/9', 3), 'Fm6/9');
      expect(SongFormatter.transposeChord('C6/9/G', 2), 'D6/9/A');

      expect(SongFormatter.transposeChord('Cb5', 2), 'D(b5)');
      expect(SongFormatter.transposeChord('Cb5', 5), 'Fb5');
      expect(SongFormatter.transposeChord('Fb5', 2), 'G(b5)');
      expect(SongFormatter.transposeChord('Cbmaj7', 1), 'Cmaj7');
      expect(SongFormatter.transposeChord('E#m', 1), 'F#m');
      expect(SongFormatter.transposeChord('B#', 1), 'C#');
    });

    test('TD-25: high-root keyboard polychords keep all upper and lower tones across 3 octaves', () {
      final service = ChordChartSearchService();
      for (final symbol in const ['F#m|G', 'A|G', 'B|A', 'D|Bb']) {
        final res = service.search(
          query: symbol,
          instrument: ChordInstrument.piano,
        );
        expect(res.charts, isNotEmpty, reason: 'Piano $symbol');
        final top = res.charts.first;
        final lowerCount = res.parsedChord!.lowerChord!.intervals.length;
        final upperCount = res.parsedChord!.upperChord!.intervals.length;
        expect(
          top.keys.length,
          lowerCount + upperCount,
          reason: '$symbol dropped upper tones: ${top.keys}',
        );
        expect(top.keys.every((k) => k >= 0 && k < 36), isTrue);
      }
    });

    test('TD-26: sharp-key altered chords preserve sharp note spellings on Piano', () {
      final service = ChordChartSearchService();
      for (final symbol in const ['E7b9', 'A7b5', 'D9b5', 'Bm7b5', 'G7b13']) {
        final parsed = ParsedChord.tryParse(symbol)!;
        expect(parsed.preferFlats, isFalse, reason: symbol);
        final res = service.search(
          query: symbol,
          instrument: ChordInstrument.piano,
        );
        expect(res.charts, isNotEmpty, reason: symbol);
        expect(
          res.charts.first.notes.any((n) => n.contains('b')),
          isFalse,
          reason: '$symbol should use sharps: ${res.charts.first.notes}',
        );
      }
    });

    test('TD-28: favoriteForChord and Favorites-only search match aliases, enharmonics, and full names', () async {
      SharedPreferences.setMockInitialValues({});
      final favRepo = SharedPreferencesChordChartFavoritesRepository();
      final container = ProviderContainer(
        overrides: [
          chordChartFavoritesRepositoryProvider.overrideWithValue(favRepo),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(songChartsControllerProvider.notifier);
      for (final sym in const ['Bm7b5', 'Cdim', 'F6add9', 'Bbmaj7']) {
        notifier.setQuery(sym);
        final top = container.read(songChartsControllerProvider).visibleCharts.first;
        await notifier.toggleFavorite(top);
      }

      final state = container.read(songChartsControllerProvider);
      expect(state.favoriteForChord('Bø', ChordInstrument.guitar)?.chordName, 'Bm7b5');
      expect(state.favoriteForChord('Bø7', ChordInstrument.guitar)?.chordName, 'Bm7b5');
      expect(state.favoriteForChord('C°', ChordInstrument.guitar)?.chordName, 'Cdim');
      expect(state.favoriteForChord('F6ad9', ChordInstrument.guitar)?.chordName, 'F6add9');
      expect(state.favoriteForChord('A#maj7', ChordInstrument.guitar)?.chordName, 'Bbmaj7');

      await notifier.setShowFavoritesOnly(true);
      notifier.setQuery('Bø');
      expect(
        container.read(songChartsControllerProvider).visibleCharts.map((c) => c.chordName),
        contains('Bm7b5'),
      );
      notifier.setQuery('sixth added ninth');
      expect(
        container.read(songChartsControllerProvider).visibleCharts.map((c) => c.chordName),
        contains('F6add9'),
      );
    });

    test('TD-29 & TD-30: ChordNameFormatter vocabulary/modifiers, ChordCatalog scoring, and converter chord parity', () {
      // Custom vocabulary localization support
      const frVocab = ChordNameVocabulary(
        major: 'majeur',
        overWord: 'sur',
        polychordWord: 'polyaccord',
      );
      expect(
        ChordNameFormatter.fullNameForSymbol('D|C', vocabulary: frVocab),
        'D majeur sur C majeur (polyaccord)',
      );

      // Extended formatter modifiers for branch coverage
      expect(ChordNameFormatter.fullNameForSymbol('CmMaj9'), 'C minor major ninth');
      expect(ChordNameFormatter.fullNameForSymbol('CmMaj11'), 'C minor major eleventh');
      expect(ChordNameFormatter.fullNameForSymbol('CmMaj13'), 'C minor major thirteenth');
      expect(ChordNameFormatter.fullNameForSymbol('Cm(maj11)'), 'C minor major eleventh');
      expect(ChordNameFormatter.fullNameForSymbol('Cm(maj13)'), 'C minor major thirteenth');
      expect(ChordNameFormatter.fullNameForSymbol('Caug9'), 'C augmented ninth');
      expect(ChordNameFormatter.fullNameForSymbol('Caug11'), 'C augmented eleventh');
      expect(ChordNameFormatter.fullNameForSymbol('Caug13'), 'C augmented thirteenth');
      expect(ChordNameFormatter.fullNameForSymbol('Cmaj11'), 'C major eleventh');
      expect(ChordNameFormatter.fullNameForSymbol('Cmaj13'), 'C major thirteenth');
      expect(ChordNameFormatter.fullNameForSymbol('C7b11'), 'C dominant seventh flat eleventh');
      expect(ChordNameFormatter.fullNameForSymbol('C7#13'), 'C dominant seventh sharp thirteenth');
      expect(ChordNameFormatter.fullNameForSymbol('C7sus2'), 'C dominant seventh suspended second');
      expect(ChordNameFormatter.fullNameForSymbol('C9alt'), 'C dominant ninth altered');
      expect(ChordNameFormatter.fullNameForSymbol('C/C'), 'C major');
      expect(ChordNameFormatter.fullNameForSymbol('Cmaj'), 'C major');
      expect(ChordNameFormatter.fullNameForSymbol('Cmaj#11'), 'C major seventh sharp eleventh');
      expect(ChordNameFormatter.fullNameForSymbol('Cmmaj'), 'C minor major seventh');

      // Catalog scoring branches: exact full name, startsWith full name, alias prefix, symbol substring
      expect(ChordCatalog.search('C major').first.symbol, 'C');
      expect(ChordCatalog.search('C major seventh').first.symbol, 'Cmaj7');
      expect(ChordCatalog.search('CΔ'), isNotEmpty);
      expect(ChordCatalog.search('maj7#11'), isNotEmpty);
      expect(ChordCatalog.search('F#m9').first.category, ChordCategory.extended);
      expect(ChordCatalog.search('F#sus4').first.category, ChordCategory.suspendedAndAdded);
      expect(ChordCatalog.search('F#7').first.category, ChordCategory.seventhsAndSixths);
      expect(ChordCatalog.search('F#dim').first.category, ChordCategory.diminished);
      expect(ChordCatalog.search('F#aug').first.category, ChordCategory.augmentedAndAlteredFifths);

      // TextToChordProConverter parity with Phase 5 tokens (while rejecting "Do"/"Go")
      for (final token in const [
        'C6/9',
        'Dm6/9',
        'F6ad9',
        'G7alt',
        'Cadd11',
        'Cadd13',
        'Co7',
        'Cdim5',
        'C-5',
        'Cb5',
        'Cdim(maj7)',
        'D|C',
        'F#m|G',
      ]) {
        expect(
          TextToChordProConverter.isChordToken(token),
          isTrue,
          reason: 'Expected chord token: $token',
        );
      }
      expect(TextToChordProConverter.isChordToken('Do'), isFalse);
      expect(TextToChordProConverter.isChordToken('Go'), isFalse);
      expect(TextToChordProConverter.isChordToken('D|C|G'), isFalse);
    });
  });
}
