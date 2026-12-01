import 'package:flutter/material.dart';

class FretboardBarreSpec {
  const FretboardBarreSpec({
    required this.relativeFret,
    required this.startString,
    required this.endString,
  });

  final int relativeFret;
  final int startString;
  final int endString;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FretboardBarreSpec &&
          other.relativeFret == relativeFret &&
          other.startString == startString &&
          other.endString == endString;

  @override
  int get hashCode => Object.hash(relativeFret, startString, endString);
}

class FretboardDiagramSpec {
  const FretboardDiagramSpec({
    required this.relativeFrets,
    required this.baseFret,
    this.fingers = const <String>[],
    this.barres = const <FretboardBarreSpec>[],
    this.stringNames = const <String>[],
    this.leftHanded = false,
  });

  /// Diagram-relative frets per string (`-1` muted, `0` open, `>=1` fret slot).
  final List<int> relativeFrets;
  final int baseFret;
  final List<String> fingers;
  final List<FretboardBarreSpec> barres;
  final List<String> stringNames;
  final bool leftHanded;

  int get stringCount => relativeFrets.isNotEmpty ? relativeFrets.length : 6;
}

class FretboardDiagramPainter extends CustomPainter {
  const FretboardDiagramPainter({
    required this.spec,
    required this.showFingers,
    required this.lineColor,
    required this.noteColor,
    required this.onNoteColor,
    required this.mutedTextColor,
  });

  final FretboardDiagramSpec spec;
  final bool showFingers;
  final Color lineColor;
  final Color noteColor;
  final Color onNoteColor;
  final Color mutedTextColor;

  double _stringX(int index, int count, double left, double spacing) {
    final mapped = spec.leftHanded ? (count - 1 - index) : index;
    return left + mapped * spacing;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final stringCount = spec.stringCount;
    final highestRelative = spec.relativeFrets.fold<int>(
      0,
      (prev, f) => f > prev ? f : prev,
    );
    final fretCount = highestRelative > 5 ? highestRelative : 5;

    const left = 24.0;
    final right = size.width - 14.0;
    const top = 22.0;
    final bottom = size.height - (spec.stringNames.isNotEmpty ? 24.0 : 14.0);
    final stringSpacing = stringCount <= 1
        ? 0.0
        : (right - left) / (stringCount - 1);
    final fretSpacing = (bottom - top) / fretCount;

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final nutPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 4.0
      ..style = PaintingStyle.stroke;
    final noteFillPaint = Paint()
      ..color = noteColor
      ..style = PaintingStyle.fill;

    // Strings and optional tuning labels
    for (var s = 0; s < stringCount; s++) {
      final x = _stringX(s, stringCount, left, stringSpacing);
      canvas.drawLine(Offset(x, top), Offset(x, bottom), linePaint);
      if (s < spec.stringNames.length) {
        _drawText(
          canvas,
          spec.stringNames[s],
          Offset(x, bottom + 12),
          TextStyle(
            color: mutedTextColor,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        );
      }
    }

    // Nut or base-fret indicator + horizontal frets
    if (spec.baseFret <= 1) {
      canvas.drawLine(Offset(left, top), Offset(right, top), nutPaint);
      for (var f = 1; f <= fretCount; f++) {
        final y = top + f * fretSpacing;
        canvas.drawLine(Offset(left, y), Offset(right, y), linePaint);
      }
    } else {
      for (var f = 0; f <= fretCount; f++) {
        final y = top + f * fretSpacing;
        canvas.drawLine(Offset(left, y), Offset(right, y), linePaint);
      }
      _drawText(
        canvas,
        '${spec.baseFret}fr',
        Offset(left - 13, top + fretSpacing * 0.5),
        TextStyle(
          color: mutedTextColor,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      );
    }

    // Barre capsules
    for (final barre in spec.barres) {
      if (barre.relativeFret <= 0 || barre.relativeFret > fretCount) continue;
      final x1 = _stringX(barre.startString, stringCount, left, stringSpacing);
      final x2 = _stringX(barre.endString, stringCount, left, stringSpacing);
      final minX = x1 < x2 ? x1 : x2;
      final maxX = x1 > x2 ? x1 : x2;
      final y = top + (barre.relativeFret - 0.5) * fretSpacing;
      final rect = RRect.fromLTRBR(
        minX - 8,
        y - 8,
        maxX + 8,
        y + 8,
        const Radius.circular(8),
      );
      canvas.drawRRect(rect, noteFillPaint);
    }

    // Muted, open, and fretted note markers
    for (var s = 0; s < stringCount; s++) {
      final x = _stringX(s, stringCount, left, stringSpacing);
      final fret = s < spec.relativeFrets.length ? spec.relativeFrets[s] : -1;
      if (fret < 0) {
        _drawText(
          canvas,
          'x',
          Offset(x, top - 11),
          TextStyle(
            color: mutedTextColor,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        );
        continue;
      }
      if (fret == 0) {
        _drawText(
          canvas,
          'o',
          Offset(x, top - 11),
          TextStyle(
            color: mutedTextColor,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        );
        continue;
      }

      if (fret > fretCount) continue;
      final y = top + (fret - 0.5) * fretSpacing;
      canvas.drawCircle(Offset(x, y), 8.5, noteFillPaint);
      if (showFingers && s < spec.fingers.length) {
        final finger = spec.fingers[s].trim();
        if (finger.isNotEmpty &&
            finger != '0' &&
            finger != '-' &&
            finger.toLowerCase() != 'x' &&
            finger.toLowerCase() != 'n') {
          _drawText(
            canvas,
            finger,
            Offset(x, y),
            TextStyle(
              color: onNoteColor,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          );
        }
      }
    }
  }

  void _drawText(Canvas canvas, String text, Offset center, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant FretboardDiagramPainter oldDelegate) {
    return oldDelegate.spec != spec ||
        oldDelegate.showFingers != showFingers ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.noteColor != noteColor ||
        oldDelegate.onNoteColor != onNoteColor ||
        oldDelegate.mutedTextColor != mutedTextColor;
  }
}
