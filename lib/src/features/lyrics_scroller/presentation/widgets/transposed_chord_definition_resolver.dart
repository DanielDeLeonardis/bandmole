import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';

/// Builds a [TransposedChordDefinitionResolver] backed by the user's saved
/// chord chart favorites and [ChordChartSearchService] so transposed `{define}`
/// and `{chord}` diagrams show musically playable voicings for the new key.
TransposedChordDefinitionResolver buildTransposedChordDefinitionResolver({
  required SongChartsState chartsState,
  required ChordChartSearchService searchService,
}) {
  return (String transposedChordName, SongChordDefinition original) {
    final targetInstrument = switch (original.frets.length) {
      6 => ChordInstrument.guitar,
      4 =>
        chartsState.instrument == ChordInstrument.bass
            ? ChordInstrument.bass
            : ChordInstrument.ukulele,
      _ => null,
    };
    if (targetInstrument == null) {
      return null;
    }

    final favorite = chartsState.favoriteForChord(
      transposedChordName,
      targetInstrument,
    );
    final chart =
        favorite ??
        searchService
            .search(
              query: transposedChordName,
              instrument: targetInstrument,
              maxResults: 1,
            )
            .charts
            .firstOrNull;
    if (chart == null) {
      return null;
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
