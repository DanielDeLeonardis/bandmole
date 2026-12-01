import 'package:bandmole/src/core/widgets/fretboard_diagram_painter.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:flutter/material.dart';

class ChordDiagramWidget extends StatelessWidget {
  const ChordDiagramWidget({
    super.key,
    required this.chart,
    this.showFingers = true,
    this.leftHanded = false,
    this.width = 160,
    this.height = 186,
  });

  final ChordChart chart;
  final bool showFingers;
  final bool leftHanded;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final relativeFrets = chart.frets
        .map((fret) => fret <= 0 ? fret : fret - chart.baseFret + 1)
        .toList(growable: false);
    final barres = chart.barres
        .map(
          (barre) => FretboardBarreSpec(
            relativeFret: barre.fret - chart.baseFret + 1,
            startString: barre.startString,
            endString: barre.endString,
          ),
        )
        .toList(growable: false);
    final fingers = chart.fingers
        .map((finger) => finger > 0 ? '$finger' : '')
        .toList(growable: false);

    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: FretboardDiagramPainter(
          spec: FretboardDiagramSpec(
            relativeFrets: relativeFrets,
            baseFret: chart.baseFret,
            fingers: fingers,
            barres: barres,
            stringNames: chart.instrument.openStringNames,
            leftHanded: leftHanded,
          ),
          showFingers: showFingers,
          lineColor: theme.colorScheme.outline,
          noteColor: theme.colorScheme.primary,
          onNoteColor: theme.colorScheme.onPrimary,
          mutedTextColor: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
