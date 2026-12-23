import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';

/// Builds a [TransposedChordDefinitionResolver] backed by the user's saved
/// chord chart favorites and [ChordChartSearchService] so transposed `{define}`
/// and `{chord}` diagrams show musically playable voicings for the new key.
TransposedChordDefinitionResolver buildTransposedChordDefinitionResolver({
  required SongChartsState chartsState,
  required ChordChartSearchService searchService,
}) {
  return (String transposedChordName, SongChordDefinition original) {
    final isKeyboardDef = original.frets.isEmpty && original.keys.isNotEmpty;
    final ChordInstrument? targetInstrument;
    final InstrumentTuning? targetTuning;

    if (isKeyboardDef) {
      targetInstrument = ChordInstrument.piano;
      targetTuning = ChordInstrument.piano.defaultTuning;
    } else if (!chartsState.instrument.isKeyboard &&
        chartsState.activeTuning.stringCount == original.frets.length) {
      targetInstrument = chartsState.instrument;
      targetTuning = chartsState.activeTuning;
    } else {
      targetInstrument = switch (original.frets.length) {
        7 => ChordInstrument.guitar7,
        6 => ChordInstrument.guitar,
        5 =>
          chartsState.instrument == ChordInstrument.bass5
              ? ChordInstrument.bass5
              : ChordInstrument.banjo5,
        4 =>
          chartsState.instrument == ChordInstrument.bass
              ? ChordInstrument.bass
              : ChordInstrument.ukulele,
        _ => null,
      };
      targetTuning = targetInstrument?.defaultTuning;
    }
    if (targetInstrument == null) {
      return null;
    }

    final favorite = chartsState.favoriteForChord(
      transposedChordName,
      targetInstrument,
      tuningId: targetTuning?.id,
    );
    final chart =
        favorite ??
        searchService
            .search(
              query: transposedChordName,
              instrument: targetInstrument,
              tuning: targetTuning,
              maxResults: 1,
            )
            .charts
            .firstOrNull;
    if (chart == null) {
      return null;
    }

    if (chart.isKeyboard) {
      return SongChordDefinition(
        name: transposedChordName,
        baseFret: 1,
        frets: const <String>[],
        keys: chart.keys,
        diagramEnabled: original.diagramEnabled,
      );
    }

    final hasFingers = chart.fingers.any((finger) => finger > 0);
    final barres = chart.barres
        .map(
          (barre) => SongChordBarre(
            relativeFret: barre.fret - chart.baseFret + 1,
            startString: barre.startString,
            endString: barre.endString,
          ),
        )
        .toList(growable: false);
    return SongChordDefinition(
      name: transposedChordName,
      baseFret: chart.baseFret,
      frets: chart.relativeFretTokens,
      fingers: hasFingers
          ? chart.fingers
                .map((finger) => finger <= 0 ? '0' : '$finger')
                .toList(growable: false)
          : const <String>[],
      barres: barres,
      diagramEnabled: original.diagramEnabled,
    );
  };
}
