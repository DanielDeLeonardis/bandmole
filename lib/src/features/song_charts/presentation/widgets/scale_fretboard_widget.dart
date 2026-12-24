import 'package:bandmole/src/core/widgets/keyboard_diagram_painter.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/scale_library.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Horizontal full-neck scale visualization (`0..15` frets) synchronized with
/// the active instrument, alternate tuning, position box, and left-handed mode.
class ScaleFretboardWidget extends StatelessWidget {
  const ScaleFretboardWidget({
    super.key,
    required this.instance,
    required this.instrument,
    required this.tuning,
    this.positionBox = ScalePositionBox.fullNeck,
    this.showDegrees = false,
    this.leftHanded = false,
  });

  final ScaleInstance instance;
  final ChordInstrument instrument;
  final InstrumentTuning tuning;
  final ScalePositionBox positionBox;
  final bool showDegrees;
  final bool leftHanded;

  @override
  Widget build(BuildContext context) {
    if (instrument.isKeyboard) {
      return Center(
        child: KeyboardDiagramWidget(
          key: const ValueKey<String>('scale_keyboard_diagram'),
          keys: instance.keyboardKeys,
          rootPitchClass: instance.rootPitchClass,
          preferFlats: instance.preferFlats,
          width: 300,
          height: 112,
        ),
      );
    }

    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final notes = ScaleLibrary.fretboardNotes(
      instance: instance,
      tuning: tuning,
      box: positionBox,
      maxFret: 15,
    );
    final height = (tuning.stringCount * 28.0 + 44.0).clamp(150.0, 260.0);

    return SingleChildScrollView(
      key: const ValueKey<String>('scale_fretboard_scroll'),
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: 720,
        height: height,
        child: CustomPaint(
          key: const ValueKey<String>('scale_fretboard_canvas'),
          painter: ScaleFretboardPainter(
            tuning: tuning,
            notes: notes,
            positionBox: positionBox,
            showDegrees: showDegrees,
            leftHanded: leftHanded,
            lineColor: cs.outline,
            rootColor: cs.primary,
            onRootColor: cs.onPrimary,
            characteristicColor: cs.secondary,
            onCharacteristicColor: cs.onSecondary,
            noteColor: cs.primaryContainer,
            onNoteColor: cs.onPrimaryContainer,
            labelColor: cs.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class ScaleFretboardPainter extends CustomPainter {
  const ScaleFretboardPainter({
    required this.tuning,
    required this.notes,
    required this.positionBox,
    required this.showDegrees,
    required this.leftHanded,
    required this.lineColor,
    required this.rootColor,
    required this.onRootColor,
    required this.characteristicColor,
    required this.onCharacteristicColor,
    required this.noteColor,
    required this.onNoteColor,
    required this.labelColor,
  });

  final InstrumentTuning tuning;
  final List<ScaleFretNote> notes;
  final ScalePositionBox positionBox;
  final bool showDegrees;
  final bool leftHanded;
  final Color lineColor;
  final Color rootColor;
  final Color onRootColor;
  final Color characteristicColor;
  final Color onCharacteristicColor;
  final Color noteColor;
  final Color onNoteColor;
  final Color labelColor;

  static const int _maxFret = 15;
  static const Set<int> _inlayFrets = <int>{3, 5, 7, 9, 12, 15};

  @override
  void paint(Canvas canvas, Size size) {
    final stringCount = tuning.stringCount;
    if (stringCount <= 0) return;

    const padTop = 18.0;
    const padBottom = 24.0;
    const labelMargin = 34.0;
    const openColWidth = 28.0;
    final boardWidth = size.width - labelMargin - openColWidth - 12.0;
    final fretWidth = boardWidth / _maxFret;
    final boardTop = padTop;
    final boardHeight = size.height - padTop - padBottom;
    final stringGap = stringCount > 1 ? boardHeight / (stringCount - 1) : 0.0;

    double fretBoundaryX(int fret) {
      if (!leftHanded) {
        return labelMargin + openColWidth + fret * fretWidth;
      }
      return size.width - labelMargin - openColWidth - fret * fretWidth;
    }

    double noteCenterX(int fret) {
      if (fret == 0) {
        return leftHanded
            ? size.width - labelMargin - openColWidth * 0.5
            : labelMargin + openColWidth * 0.5;
      }
      final left = fretBoundaryX(fret - 1);
      final right = fretBoundaryX(fret);
      return (left + right) / 2;
    }

    double stringY(int stringIndex) {
      // Highest-pitched string at the top (row 0), lowest string at the bottom.
      final row = stringCount - 1 - stringIndex;
      return boardTop + row * stringGap;
    }

    final fretPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.65)
      ..strokeWidth = 1.0;
    final nutPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 3.0;
    final stringPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.85)
      ..strokeWidth = 1.3;
    final inlayPaint = Paint()..color = lineColor.withValues(alpha: 0.22);

    // Highlight active position box window if filtered.
    if (positionBox != ScalePositionBox.fullNeck) {
      final startX = fretBoundaryX(
        positionBox.minFret == 0 ? 0 : positionBox.minFret - 1,
      );
      final endX = fretBoundaryX(positionBox.maxFret);
      final rect = Rect.fromLTRB(
        startX < endX ? startX : endX,
        boardTop - 8,
        startX < endX ? endX : startX,
        boardTop + boardHeight + 8,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        Paint()..color = rootColor.withValues(alpha: 0.08),
      );
    }

    // Draw inlay markers.
    for (final fret in _inlayFrets) {
      final cx = noteCenterX(fret);
      if (fret == 12) {
        canvas.drawCircle(
          Offset(cx, boardTop + boardHeight * 0.32),
          4.0,
          inlayPaint,
        );
        canvas.drawCircle(
          Offset(cx, boardTop + boardHeight * 0.68),
          4.0,
          inlayPaint,
        );
      } else {
        canvas.drawCircle(
          Offset(cx, boardTop + boardHeight * 0.5),
          4.0,
          inlayPaint,
        );
      }
    }

    // Draw fret wires and fret numbers.
    for (var f = 0; f <= _maxFret; f++) {
      final x = fretBoundaryX(f);
      canvas.drawLine(
        Offset(x, boardTop),
        Offset(x, boardTop + boardHeight),
        f == 0 ? nutPaint : fretPaint,
      );
      if (f > 0) {
        _drawText(
          canvas,
          '$f',
          Offset(noteCenterX(f), boardTop + boardHeight + 13),
          labelColor,
          10.0,
          FontWeight.w500,
        );
      }
    }

    // Draw strings & tuning labels.
    for (var s = 0; s < stringCount; s++) {
      final y = stringY(s);
      final isShortDrone = s == 0 && tuning.shortStringCapo != null;
      final startFret = isShortDrone ? tuning.shortStringCapo! : 0;
      final xStart = fretBoundaryX(startFret);
      final xEnd = fretBoundaryX(_maxFret);
      canvas.drawLine(Offset(xStart, y), Offset(xEnd, y), stringPaint);

      if (isShortDrone) {
        canvas.drawCircle(
          Offset(xStart, y),
          4.0,
          Paint()
            ..color = lineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      }

      final labelX = leftHanded ? size.width - labelMargin * 0.5 : labelMargin * 0.5;
      final name = s < tuning.openStringNames.length
          ? tuning.openStringNames[s]
          : '';
      _drawText(canvas, name, Offset(labelX, y), labelColor, 11.0, FontWeight.w700);
    }

    // Draw scale notes.
    for (final note in notes) {
      final isShortDroneOpen =
          note.stringIndex == 0 &&
          tuning.shortStringCapo != null &&
          note.fret == 0;
      final cx = isShortDroneOpen
          ? fretBoundaryX(tuning.shortStringCapo!)
          : noteCenterX(note.fret);
      final cy = stringY(note.stringIndex);
      final Color fill;
      final Color fg;
      if (note.isRoot) {
        fill = rootColor;
        fg = onRootColor;
      } else if (note.isCharacteristic) {
        fill = characteristicColor;
        fg = onCharacteristicColor;
      } else {
        fill = noteColor;
        fg = onNoteColor;
      }

      const radius = 10.5;
      canvas.drawCircle(Offset(cx, cy), radius, Paint()..color = fill);
      if (note.fret == 0) {
        canvas.drawCircle(
          Offset(cx, cy),
          radius,
          Paint()
            ..color = lineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      }
      final text = showDegrees ? note.degreeLabel : note.noteName;
      _drawText(
        canvas,
        text,
        Offset(cx, cy),
        fg,
        text.length > 2 ? 7.5 : 9.0,
        FontWeight.w700,
      );
    }
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset center,
    Color color,
    double fontSize,
    FontWeight weight,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: weight),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant ScaleFretboardPainter oldDelegate) {
    return oldDelegate.tuning != tuning ||
        !listEquals(oldDelegate.notes, notes) ||
        oldDelegate.positionBox != positionBox ||
        oldDelegate.showDegrees != showDegrees ||
        oldDelegate.leftHanded != leftHanded ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.rootColor != rootColor ||
        oldDelegate.onRootColor != onRootColor ||
        oldDelegate.characteristicColor != characteristicColor ||
        oldDelegate.onCharacteristicColor != onCharacteristicColor ||
        oldDelegate.noteColor != noteColor ||
        oldDelegate.onNoteColor != onNoteColor ||
        oldDelegate.labelColor != labelColor;
  }
}
