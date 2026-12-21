import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_generator.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ChordChartSearchService service;

  setUp(() {
    service = ChordChartSearchService();
  });

  test('returns starter charts when query is empty for every instrument', () {
    for (final instrument in ChordInstrument.values) {
      final result = service.search(query: '', instrument: instrument);
      expect(result.isStarterSet, isTrue);
      expect(result.isInvalidQuery, isFalse);
      expect(result.charts, isNotEmpty);
      expect(
        result.charts.every((chart) => chart.instrument == instrument),
        isTrue,
      );
    }
  });

  test('returns built-in and generated results ranked by score for guitar, bass, and ukulele', () {
    for (final instrument in const [
      ChordInstrument.guitar,
      ChordInstrument.bass,
      ChordInstrument.ukulele,
    ]) {
      final result = service.search(query: 'C', instrument: instrument);
      expect(result.isInvalidQuery, isFalse);
      expect(result.parsedChord?.canonicalName, 'C');
      expect(result.charts, isNotEmpty);
      expect(
        result.charts.any((chart) => chart.source == ChordChartSource.builtIn),
        isTrue,
      );
      expect(
        result.charts.any(
          (chart) => chart.source == ChordChartSource.generated,
        ),
        isTrue,
      );

      // Verify descending overall ranking order
      for (var i = 1; i < result.charts.length; i++) {
        expect(
          result.charts[i - 1].ranking.overallScore,
          greaterThanOrEqualTo(result.charts[i].ranking.overallScore),
        );
      }

      // Every sounded string must be a valid C major pitch class (0, 4, 7)
      final chordPcs = ParsedChord.tryParse('C')!.pitchClasses;
      for (final chart in result.charts) {
        for (var s = 0; s < chart.frets.length; s++) {
          if (chart.frets[s] < 0) continue;
          final pc = (instrument.openStringMidi[s] + chart.frets[s]) % 12;
          expect(chordPcs.contains(pc), isTrue);
        }
      }
    }
  });

  test('dynamically generates charts for sharps, flats, slash, altered, and extended chords', () {
    const queries = <String>[
      'F#m7',
      'Bbmaj7',
      'D/F#',
      'C/G',
      'G7#9',
      'C7b9',
      'Ebdim7',
      'Am7b5',
      'Aadd9',
      'F5',
    ];

    for (final query in queries) {
      final guitar = service.search(query: query, instrument: ChordInstrument.guitar);
      expect(guitar.isInvalidQuery, isFalse, reason: 'guitar $query');
      expect(guitar.charts, isNotEmpty, reason: 'guitar $query');

      final ukulele = service.search(query: query, instrument: ChordInstrument.ukulele);
      expect(ukulele.charts, isNotEmpty, reason: 'ukulele $query');
    }

    // Bass guitar supports triads, 7ths, power, and slash chords
    for (final query in ['E', 'Am', 'G7', 'Cmaj7', 'Dm7', 'D5', 'C/G']) {
      final bass = service.search(query: query, instrument: ChordInstrument.bass);
      expect(bass.charts, isNotEmpty, reason: 'bass $query');
      final first = bass.charts.first;
      expect(first.frets.length, 4);
      expect(first.ranking.confidencePercent, inInclusiveRange(45, 100));
    }
  });

  test('marks invalid queries clearly and supports JSON and ChordPro define serialization', () {
    final invalid = service.search(
      query: 'not-a-chord',
      instrument: ChordInstrument.guitar,
    );
    expect(invalid.isInvalidQuery, isTrue);
    expect(invalid.charts, isEmpty);

    final cChart = service
        .search(query: 'C', instrument: ChordInstrument.guitar)
        .charts
        .first;
    expect(cChart.fretDisplayString, '-1 3 2 0 1 0'.replaceFirst('-1', 'x'));
    expect(cChart.fingerDisplayString, '- 3 2 - 1 -');
    expect(cChart.fretSpan, 2);
    expect(
      cChart.toChordProDefine(),
      '{define: C base-fret 1 frets x 3 2 0 1 0 fingers 0 3 2 0 1 0}',
    );

    final restored = ChordChart.fromJson(cChart.toJson());
    expect(restored.id, cChart.id);
    expect(restored.chordName, cChart.chordName);
    expect(restored.frets, cChart.frets);
    expect(restored.fingers, cChart.fingers);
    expect(restored.barres, cChart.barres);
    expect(restored.ranking.difficulty, cChart.ranking.difficulty);
    expect(
      restored.ranking.confidencePercent,
      cChart.ranking.confidencePercent,
    );

    // Barre equality and difficulty thresholds
    const barreA = ChordBarre(fret: 1, startString: 0, endString: 5);
    const barreB = ChordBarre(fret: 1, startString: 0, endString: 5);
    expect(barreA, barreB);
    expect(barreA.hashCode, barreB.hashCode);
    expect(ChordDifficulty.fromScore(0.2), ChordDifficulty.easy);
    expect(ChordDifficulty.fromScore(0.5), ChordDifficulty.intermediate);
    expect(ChordDifficulty.fromScore(0.8), ChordDifficulty.advanced);
    expect(ChordDifficulty.fromId('unknown'), ChordDifficulty.intermediate);
    expect(ChordChartSource.fromId('generated'), ChordChartSource.generated);
    expect(ChordVoicingType.fromId('open'), ChordVoicingType.open);
    expect(ChordVoicingType.fromId('unknown'), ChordVoicingType.custom);
    expect(ChordVoicingType.fromId(null), ChordVoicingType.custom);
  });

  test('supports re-entrant ukulele slash bass, bass inversion fallback, upper-finger barres, and caching', () {
    // Re-entrant ukulele slash chord C/G (G4 on string 0)
    final ukeSlash = service.search(
      query: 'C/G',
      instrument: ChordInstrument.ukulele,
    );
    expect(ukeSlash.charts, isNotEmpty);

    // Dense altered chord on 4-string bass triggers relaxed inversion fallback
    final bassDense = service.search(
      query: 'F#13b9',
      instrument: ChordInstrument.bass,
    );
    expect(bassDense.charts, isNotEmpty);

    // Upper-finger partial barre detection (e.g. A-shape B major x-2-4-4-4-2)
    final barreFingering = ChordChartGenerator.assignFingering([
      -1,
      2,
      4,
      4,
      4,
      2,
    ]);
    expect(barreFingering, isNotNull);
    expect(barreFingering!.barres.length, 2);
    expect(barreFingering.barres.any((b) => b.fret == 4), isTrue);

    // Cache hit, eviction, maxResults cap, and clearCache
    final smallCacheService = ChordChartSearchService(maxCacheEntries: 2);
    final first = smallCacheService.search(
      query: 'C',
      instrument: ChordInstrument.guitar,
      maxResults: 2,
    );
    expect(first.charts.length, 2);
    final cached = smallCacheService.search(
      query: 'C',
      instrument: ChordInstrument.guitar,
      maxResults: 2,
    );
    expect(cached.charts.map((c) => c.id), first.charts.map((c) => c.id));
    final gRes = smallCacheService.search(
      query: 'G',
      instrument: ChordInstrument.guitar,
    );
    final dRes = smallCacheService.search(
      query: 'D',
      instrument: ChordInstrument.guitar,
    );
    expect(gRes.charts, isNotEmpty);
    expect(dRes.charts, isNotEmpty);
    smallCacheService.clearCache();
    final afterClear = smallCacheService.search(
      query: 'C',
      instrument: ChordInstrument.guitar,
      maxResults: 2,
    );
    expect(identical(afterClear, first), isFalse);

    // Zero-capacity cache bypasses caching cleanly.
    final uncachedService = ChordChartSearchService(maxCacheEntries: 0);
    final r1 = uncachedService.search(
      query: 'C',
      instrument: ChordInstrument.guitar,
    );
    final r2 = uncachedService.search(
      query: 'C',
      instrument: ChordInstrument.guitar,
    );
    expect(identical(r1, r2), isFalse);
  });

  test('ChordChart JSON round-trips barres and voicingFret, computes zero fretSpan, and exercises built-in barre/special shapes', () {
    const withBarre = ChordChart(
      id: 'guitar:F:barre',
      chordName: 'F',
      normalizedChordName: 'F',
      instrument: ChordInstrument.guitar,
      voicingName: 'E-shape barre (fret 1)',
      frets: [1, 3, 3, 2, 1, 1],
      fingers: [1, 3, 4, 2, 1, 1],
      baseFret: 1,
      barres: [
        ChordBarre(fret: 1, startString: 0, endString: 5, finger: 1),
      ],
      notes: ['F2', 'C3', 'F3', 'A3', 'C4', 'F4'],
      intervals: ['R', '5', 'R', '3', '5', 'R'],
      voicingType: ChordVoicingType.eShapeBarre,
      voicingFret: 1,
      source: ChordChartSource.builtIn,
      ranking: ChordChartRanking(
        musicalPreference: 0.9,
        commonVoicing: 0.9,
        difficultyScore: 0.4,
        fretMovement: 0.9,
        overallScore: 0.9,
        confidence: 0.95,
        difficulty: ChordDifficulty.intermediate,
      ),
    );
    final decoded = ChordChart.fromJson(withBarre.toJson());
    expect(decoded.barres, hasLength(1));
    expect(decoded.barres.single.fret, 1);
    expect(decoded.voicingFret, 1);

    final openSingleFret = ChordChart.fromJson({
      ...withBarre.toJson(),
      'frets': const [-1, 0, 0, 0, 0, 1],
      'barres': const <Object?>[],
    });
    expect(openSingleFret.fretSpan, 0);

    final service = ChordChartSearchService();
    for (final (query, inst) in const [
      ('F#sus4', ChordInstrument.guitar),
      ('Bb', ChordInstrument.ukulele),
      ('Cdim7', ChordInstrument.guitar),
      ('C9', ChordInstrument.guitar),
      ('E7#9', ChordInstrument.guitar),
      ('C/E', ChordInstrument.guitar),
      ('F#maj13', ChordInstrument.guitar),
    ]) {
      final res = service.search(query: query, instrument: inst);
      expect(res.charts, isNotEmpty, reason: 'Expected charts for $query on $inst');
    }
  });
}
