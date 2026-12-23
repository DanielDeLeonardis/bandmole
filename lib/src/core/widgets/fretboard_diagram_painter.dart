import 'package:flutter/foundation.dart';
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
    this.shortStringCapo,
  });

  /// Diagram-relative frets per string (`-1` muted, `0` open, `>=1` fret slot).
  final List<int> relativeFrets;
  final int baseFret;
  final List<String> fingers;
  final List<FretboardBarreSpec> barres;
  final List<String> stringNames;
  final bool leftHanded;

  /// Optional fret position where string 0 starts (e.g. `5` for 5-string banjo
  /// short 5th drone string).
  final int? shortStringCapo;

  int get stringCount => relativeFrets.isNotEmpty ? relativeFrets.length : 6;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FretboardDiagramSpec &&
          listEquals(other.relativeFrets, relativeFrets) &&
          other.baseFret == baseFret &&
          listEquals(other.fingers, fingers) &&
          listEquals(other.barres, barres) &&
          listEquals(other.stringNames, stringNames) &&
          other.leftHanded == leftHanded &&
          other.shortStringCapo == shortStringCapo;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(relativeFrets),
    baseFret,
    Object.hashAll(fingers),
    Object.hashAll(barres),
    Object.hashAll(stringNames),
    leftHanded,
    shortStringCapo,
  );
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
    final pegPaint = Paint()
      ..color = mutedTextColor
      ..style = PaintingStyle.fill;

    // Relative fret slot where the 5-string banjo short drone string begins
    final shortCapo = spec.shortStringCapo;
    final shortCapoRelativeFret =
        shortCapo != null && spec.baseFret <= shortCapo
        ? (shortCapo - spec.baseFret + 1).clamp(1, fretCount)
        : null;
    final shortStringStartY = shortCapoRelativeFret != null
        ? top + (shortCapoRelativeFret - 1) * fretSpacing
        : top;

    final labelFontSize = stringCount >= 7 ? 8.5 : 10.0;

    // Strings and optional tuning labels
    for (var s = 0; s < stringCount; s++) {
      final x = _stringX(s, stringCount, left, stringSpacing);
      final startY = (s == 0 && shortCapoRelativeFret != null)
          ? shortStringStartY
          : top;
      canvas.drawLine(Offset(x, startY), Offset(x, bottom), linePaint);
      if (s == 0 && shortCapoRelativeFret != null) {
        // Draw 5th-string drone peg marker on the short string
        canvas.drawCircle(Offset(x, shortStringStartY), 3.2, pegPaint);
      }
      if (s < spec.stringNames.length) {
        _drawText(
          canvas,
          spec.stringNames[s],
          Offset(x, bottom + 12),
          TextStyle(
            color: mutedTextColor,
            fontSize: labelFontSize,
            fontWeight: FontWeight.w600,
          ),
        );
      }
    }

    // Horizontal fret lines and nut/base-fret indicator
    double rowLeftFor(int fretRow) =>
        (shortCapoRelativeFret != null &&
            fretRow < shortCapoRelativeFret &&
            !spec.leftHanded)
        ? left + stringSpacing
        : left;
    double rowRightFor(int fretRow) =>
        (shortCapoRelativeFret != null &&
            fretRow < shortCapoRelativeFret &&
            spec.leftHanded)
        ? right - stringSpacing
        : right;

    if (spec.baseFret <= 1) {
      canvas.drawLine(
        Offset(rowLeftFor(0), top),
        Offset(rowRightFor(0), top),
        nutPaint,
      );
      for (var f = 1; f <= fretCount; f++) {
        final y = top + f * fretSpacing;
        canvas.drawLine(
          Offset(rowLeftFor(f), y),
          Offset(rowRightFor(f), y),
          linePaint,
        );
      }
    } else {
      for (var f = 0; f <= fretCount; f++) {
        final y = top + f * fretSpacing;
        canvas.drawLine(
          Offset(rowLeftFor(f), y),
          Offset(rowRightFor(f), y),
          linePaint,
        );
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

    final dotRadius = stringCount >= 7 ? 7.2 : 8.5;

    // Muted, open, and fretted note markers
    for (var s = 0; s < stringCount; s++) {
      final x = _stringX(s, stringCount, left, stringSpacing);
      final fret = s < spec.relativeFrets.length ? spec.relativeFrets[s] : -1;
      final markerTopY = (s == 0 && shortCapoRelativeFret != null)
          ? shortStringStartY - 11
          : top - 11;
      if (fret < 0) {
        _drawText(
          canvas,
          'x',
          Offset(x, markerTopY),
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
          Offset(x, markerTopY),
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
      canvas.drawCircle(Offset(x, y), dotRadius, noteFillPaint);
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
              fontSize: stringCount >= 7 ? 8.5 : 9.5,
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
