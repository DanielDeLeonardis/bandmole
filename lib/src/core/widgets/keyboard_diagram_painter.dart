import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class KeyboardDiagramPainter extends CustomPainter {
  const KeyboardDiagramPainter({
    required this.keys,
    required this.lineColor,
    required this.activeColor,
    this.rootColor,
    this.rootPitchClass,
    this.onActiveColor = Colors.white,
    this.onRootColor,
    this.preferFlats = false,
    this.showNoteLabels = true,
  });

  final List<int> keys;
  final Color lineColor;
  final Color activeColor;
  final Color? rootColor;
  final int? rootPitchClass;
  final Color onActiveColor;
  final Color? onRootColor;
  final bool preferFlats;
  final bool showNoteLabels;

  static const Set<int> _blackPitchClasses = <int>{1, 3, 6, 8, 10};
  static const List<int> _whitePitchClasses = <int>[0, 2, 4, 5, 7, 9, 11];
  static const Map<int, double> _blackOffsets = <int, double>{
    1: 0.68,
    3: 1.68,
    6: 3.68,
    8: 4.68,
    10: 5.68,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final activeSet = keys.where((k) => k >= 0 && k < 36).toSet();
    final octaves = activeSet.any((k) => k >= 24)
        ? 3
        : (activeSet.any((k) => k >= 12) ? 2 : 1);
    final whiteCount = 7 * octaves;
    final keyWidth = size.width / whiteCount;
    final strokePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    final whiteFill = Paint()..color = Colors.white;
    final blackFill = Paint()..color = Colors.black87;
    final activeFill = Paint()..color = activeColor;
    final rootFill = Paint()..color = rootColor ?? activeColor;
    final resolvedOnRoot = onRootColor ?? onActiveColor;

    var whiteIndex = 0;
    for (var octave = 0; octave < octaves; octave++) {
      for (final pitch in _whitePitchClasses) {
        final note = octave * 12 + pitch;
        final rect = Rect.fromLTWH(
          whiteIndex * keyWidth,
          0,
          keyWidth,
          size.height,
        );
        final isActive = activeSet.contains(note);
        final isRoot =
            isActive && rootPitchClass != null && pitch == rootPitchClass;
        canvas.drawRect(
          rect,
          isRoot ? rootFill : (isActive ? activeFill : whiteFill),
        );
        canvas.drawRect(rect, strokePaint);
        if (showNoteLabels && isActive && keyWidth >= 8) {
          _drawLabel(
            canvas,
            ChordInstrument.pitchClassName(pitch, preferFlats: preferFlats),
            Offset(rect.center.dx, rect.bottom - 10),
            isRoot ? resolvedOnRoot : onActiveColor,
            keyWidth < 11 ? 6.5 : (keyWidth < 14 ? 7.5 : 9.0),
          );
        }
        whiteIndex++;
      }
    }

    final blackHeight = size.height * 0.58;
    final blackWidth = keyWidth * 0.62;
    for (var octave = 0; octave < octaves; octave++) {
      for (final pitch in _blackPitchClasses) {
        final note = octave * 12 + pitch;
        final left = (octave * 7 + _blackOffsets[pitch]!) * keyWidth;
        final rect = Rect.fromLTWH(left, 0, blackWidth, blackHeight);
        final isActive = activeSet.contains(note);
        final isRoot =
            isActive && rootPitchClass != null && pitch == rootPitchClass;
        canvas.drawRect(
          rect,
          isRoot ? rootFill : (isActive ? activeFill : blackFill),
        );
        canvas.drawRect(rect, strokePaint);
        if (showNoteLabels && isActive && blackWidth >= 9) {
          _drawLabel(
            canvas,
            ChordInstrument.pitchClassName(pitch, preferFlats: preferFlats),
            Offset(rect.center.dx, rect.bottom - 8),
            isRoot ? resolvedOnRoot : onActiveColor,
            blackWidth < 12 ? 6.5 : 7.5,
          );
        }
      }
    }
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset center,
    Color color,
    double fontSize,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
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
  bool shouldRepaint(covariant KeyboardDiagramPainter oldDelegate) {
    return !listEquals(oldDelegate.keys, keys) ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.rootColor != rootColor ||
        oldDelegate.rootPitchClass != rootPitchClass ||
        oldDelegate.onActiveColor != onActiveColor ||
        oldDelegate.onRootColor != onRootColor ||
        oldDelegate.preferFlats != preferFlats ||
        oldDelegate.showNoteLabels != showNoteLabels;
  }
}

class KeyboardDiagramWidget extends StatelessWidget {
  const KeyboardDiagramWidget({
    super.key,
    required this.keys,
    this.rootPitchClass,
    this.preferFlats = false,
    this.width = 180,
    this.height = 104,
    this.showNoteLabels = true,
  });

  final List<int> keys;
  final int? rootPitchClass;
  final bool preferFlats;
  final double width;
  final double height;
  final bool showNoteLabels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: KeyboardDiagramPainter(
          keys: keys,
          rootPitchClass: rootPitchClass,
          lineColor: theme.colorScheme.outline,
          activeColor: theme.colorScheme.primary,
          rootColor: theme.colorScheme.tertiary,
          onActiveColor: theme.colorScheme.onPrimary,
          onRootColor: theme.colorScheme.onTertiary,
          preferFlats: preferFlats,
          showNoteLabels: showNoteLabels,
        ),
      ),
    );
  }
}
