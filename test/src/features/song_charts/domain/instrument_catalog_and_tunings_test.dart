import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BuiltInInstrumentCatalog & InstrumentTuning', () {
    test('covers all 12 instruments and generates valid voicings for every built-in tuning', () {
      final service = ChordChartSearchService();
      final chordsToCheck = const <String>['G', 'C', 'D', 'Am'];

      expect(ChordInstrument.values.length, 12);
      expect(BuiltInInstrumentCatalog.allBuiltInTunings.length, greaterThanOrEqualTo(33));

      for (final instrument in ChordInstrument.values) {
        final profile = instrument.profile;
        expect(profile.id, instrument.id);
        expect(profile.selectorAliases, isNotEmpty);

        final tunings = BuiltInInstrumentCatalog.builtInTuningsFor(instrument);
        expect(tunings, isNotEmpty);
        expect(tunings.first.id, InstrumentTuning.standardId);

        for (final tuning in tunings) {
          for (final chordName in chordsToCheck) {
            final parsed = ParsedChord.tryParse(chordName)!;
            final result = service.search(
              query: chordName,
              instrument: instrument,
              tuning: tuning,
              maxResults: 4,
            );
            expect(
              result.charts,
              isNotEmpty,
              reason:
                  'Expected charts for $chordName on ${instrument.id}/${tuning.id}',
            );
            for (final chart in result.charts) {
              expect(chart.instrument, instrument);
              expect(chart.tuningId, tuning.id);
              if (instrument.isKeyboard) {
                expect(chart.isKeyboard, isTrue);
                expect(chart.keys, isNotEmpty);
                for (final key in chart.keys) {
                  expect(
                    parsed.pitchClasses.contains(key % 12),
                    isTrue,
                    reason:
                        'Invalid keyboard key $key for $chordName (${chart.keys})',
                  );
                }
              } else {
                expect(chart.frets.length, tuning.stringCount);
                for (var s = 0; s < chart.frets.length; s++) {
                  if (chart.frets[s] < 0) continue;
                  final midi = tuning.midiForStringFret(s, chart.frets[s]);
                  expect(
                    midi,
                    isNotNull,
                    reason:
                        'Invalid fret ${chart.frets[s]} on string $s of ${instrument.id}/${tuning.id}',
                  );
                  expect(
                    parsed.pitchClasses.contains(midi! % 12),
                    isTrue,
                    reason:
                        'Wrong note midi=$midi on string $s of ${instrument.id}/${tuning.id} for $chordName',
                  );
                }
              }
            }
          }
        }
      }
    });

    test('curated open shapes exist for Drop D, DADGAD, Open G, Mandolin, Baritone Uke, Banjo 5, and Piano', () {
      final service = ChordChartSearchService();

      ChordChart firstFor(
        String chord,
        ChordInstrument instrument, [
        String tuningId = InstrumentTuning.standardId,
      ]) {
        final tuning = BuiltInInstrumentCatalog.findTuning(instrument, tuningId);
        final result = service.search(
          query: chord,
          instrument: instrument,
          tuning: tuning,
        );
        expect(result.charts, isNotEmpty);
        return result.charts.first;
      }

      final dropDD = firstFor('D', ChordInstrument.guitar, 'drop_d');
      expect(dropDD.source, ChordChartSource.builtIn);
      expect(dropDD.frets, [0, 0, 0, 2, 3, 2]);
      expect(dropDD.id, 'guitar@drop_d:0-0-0-2-3-2');

      final dadgadDsus4 = firstFor('Dsus4', ChordInstrument.guitar, 'dadgad');
      expect(dadgadDsus4.source, ChordChartSource.builtIn);
      expect(dadgadDsus4.frets, [0, 0, 0, 0, 0, 0]);

      final openGG = firstFor('G', ChordInstrument.guitar, 'open_g');
      expect(openGG.source, ChordChartSource.builtIn);
      expect(openGG.frets, [-1, 0, 0, 0, 0, 0]);

      final mandolinG = firstFor('G', ChordInstrument.mandolin);
      expect(mandolinG.source, ChordChartSource.builtIn);
      expect(mandolinG.frets, [0, 0, 2, 3]);

      final baritoneG = firstFor('G', ChordInstrument.baritoneUkulele);
      expect(baritoneG.source, ChordChartSource.builtIn);
      expect(baritoneG.frets, [0, 0, 0, 3]);

      final banjoG = firstFor('G', ChordInstrument.banjo5);
      expect(banjoG.source, ChordChartSource.builtIn);
      expect(banjoG.frets, [0, 0, 0, 0, 0]);
      expect(banjoG.shortStringCapo, 5);

      final pianoC = service.search(
        query: 'C',
        instrument: ChordInstrument.piano,
      );
      expect(pianoC.charts.first.source, ChordChartSource.builtIn);
      expect(pianoC.charts.first.keys, [0, 4, 7]);
      expect(pianoC.charts.first.toChordProDefine(), '{define: C keys 0 4 7}');
      expect(pianoC.charts.length, greaterThanOrEqualTo(3));

      final pianoSlash = service.search(
        query: 'C/E',
        instrument: ChordInstrument.piano,
      );
      expect(pianoSlash.charts, isNotEmpty);
      expect(pianoSlash.charts.first.keys.first % 12, 4);
    });

    test('handles 5-string banjo short drone capo, note parsing, hint resolution, and JSON round-trip', () {
      final openGBanjo = BuiltInInstrumentCatalog.defaultTuningFor(
        ChordInstrument.banjo5,
      );
      expect(openGBanjo.isReentrant, isTrue);
      expect(openGBanjo.shortStringCapo, 5);
      expect(openGBanjo.midiForStringFret(0, 0), 67);
      expect(openGBanjo.midiForStringFret(0, 2), isNull);
      expect(openGBanjo.midiForStringFret(0, 5), isNull);
      expect(openGBanjo.midiForStringFret(0, 6), 68);
      expect(openGBanjo.midiForStringFret(0, 7), 69);
      expect(openGBanjo.midiForStringFret(-1, 0), isNull);
      expect(openGBanjo.midiForStringFret(0, -1), isNull);
      expect(openGBanjo.displayNotesWithOctaves, 'g4 D3 G3 B3 D4');

      // Generated 5-string banjo shapes never fret string 0 on frets 1..5 (TD-18).
      final banjoService = ChordChartSearchService();
      for (final chordName in const ['A', 'B', 'C', 'D', 'E', 'F', 'G']) {
        final res = banjoService.search(
          query: chordName,
          instrument: ChordInstrument.banjo5,
        );
        for (final chart in res.charts) {
          expect(
            chart.frets.first <= 0 || chart.frets.first > 5,
            isTrue,
            reason:
                'Banjo 5th string should not fret at 1..5 in ${chart.frets} for $chordName',
          );
        }
      }

      expect(InstrumentFamily.fromId('keyboard'), InstrumentFamily.keyboard);
      expect(InstrumentFamily.fromId('fretted'), InstrumentFamily.fretted);

      final parsedNote = InstrumentTuning.parseNoteWithOctave('F#3');
      expect(parsedNote, isNotNull);
      expect(parsedNote!.midi, 54);
      expect(parsedNote.noteName, 'F#');
      expect(InstrumentTuning.parseNoteWithOctave('Bb2')?.midi, 46);
      expect(InstrumentTuning.parseNoteWithOctave('invalid'), isNull);
      expect(InstrumentTuning.parseNoteWithOctave('C9'), isNull);

      final custom = InstrumentTuning(
        id: 'custom_open_b',
        instrumentId: 'guitar',
        name: 'Open B',
        openStringMidi: const [35, 42, 47, 54, 59, 63],
        openStringNames: const ['B', 'F#', 'B', 'F#', 'B', 'D#'],
        isCustom: true,
      );
      final roundTripped = InstrumentTuning.fromJson(custom.toJson());
      expect(roundTripped, custom);
      expect(roundTripped.hashCode, custom.hashCode);
      expect(roundTripped.storageId, 'custom_open_b');

      // Tuning hint resolution
      final dropDHint = BuiltInInstrumentCatalog.resolveTuningHint(
        'Drop D',
        preferredInstrument: ChordInstrument.guitar,
      );
      expect(dropDHint?.instrument, ChordInstrument.guitar);
      expect(dropDHint?.tuning.id, 'drop_d');

      final noteHint = BuiltInInstrumentCatalog.resolveTuningHint('D A D G A D');
      expect(noteHint?.instrument, ChordInstrument.guitar);
      expect(noteHint?.tuning.id, 'dadgad');

      // Octave-qualified notes distinguish Low-G from High-G Ukulele (TD-22).
      final lowGUkeHint = BuiltInInstrumentCatalog.resolveTuningHint(
        'G3 C4 E4 A4',
      );
      expect(lowGUkeHint?.instrument, ChordInstrument.ukulele);
      expect(lowGUkeHint?.tuning.id, 'low_g');

      final highGUkeHint = BuiltInInstrumentCatalog.resolveTuningHint(
        'G4 C4 E4 A4',
      );
      expect(highGUkeHint?.instrument, ChordInstrument.ukulele);
      expect(highGUkeHint?.tuning.id, InstrumentTuning.standardId);

      // Movable templates exist for Baritone Ukulele, 7-string Guitar, and 5-string Bass (TD-23).
      final movableService = ChordChartSearchService();
      expect(
        movableService
            .search(query: 'F#m7', instrument: ChordInstrument.baritoneUkulele)
            .charts
            .any((c) => c.source == ChordChartSource.builtIn),
        isTrue,
      );
      expect(
        movableService
            .search(query: 'F#m', instrument: ChordInstrument.guitar7)
            .charts
            .any((c) => c.source == ChordChartSource.builtIn),
        isTrue,
      );
      expect(
        movableService
            .search(query: 'Cm7', instrument: ChordInstrument.bass5)
            .charts
            .any((c) => c.source == ChordChartSource.builtIn),
        isTrue,
      );

      final customHint = BuiltInInstrumentCatalog.resolveTuningHint(
        'Open B',
        customTunings: [custom],
      );
      expect(customHint?.tuning.id, 'custom_open_b');

      expect(BuiltInInstrumentCatalog.resolveTuningHint(''), isNull);
      expect(
        BuiltInInstrumentCatalog.resolveTuningHint('Nonexistent Tuning'),
        isNull,
      );

      // Legacy ChordChart JSON without tuningId defaults to 'standard'
      final service = ChordChartSearchService();
      final pianoChart = service
          .search(query: 'G7', instrument: ChordInstrument.piano)
          .charts
          .first;
      final pianoRestored = ChordChart.fromJson(pianoChart.toJson());
      expect(pianoRestored.keys, pianoChart.keys);
      expect(pianoRestored.rootPitchClass, pianoChart.rootPitchClass);
      expect(pianoRestored.isKeyboard, isTrue);
      expect(pianoRestored.fretDisplayString, pianoChart.keys.join(' '));

      final guitarChart = service
          .search(query: 'C', instrument: ChordInstrument.guitar)
          .charts
          .first;
      final legacyJson = Map<String, Object?>.from(guitarChart.toJson())
        ..remove('tuningId')
        ..remove('stringNames');
      final legacyRestored = ChordChart.fromJson(legacyJson);
      expect(legacyRestored.tuningId, InstrumentTuning.standardId);
      expect(legacyRestored.resolvedStringNames, ['E', 'A', 'D', 'G', 'B', 'E']);

      // Editing a custom tuning invalidates search cache via cacheSignature
      final custom1 = custom;
      final custom2 = custom.copyWith(
        openStringMidi: const [36, 43, 48, 55, 60, 64],
        openStringNames: const ['C', 'G', 'C', 'G', 'C', 'E'],
      );
      expect(custom1.cacheSignature, isNot(custom2.cacheSignature));
      final r1 = service.search(
        query: 'C',
        instrument: ChordInstrument.guitar,
        tuning: custom1,
      );
      final r2 = service.search(
        query: 'C',
        instrument: ChordInstrument.guitar,
        tuning: custom2,
      );
      expect(r1.charts.first.frets, isNot(r2.charts.first.frets));
    });
  });
}
