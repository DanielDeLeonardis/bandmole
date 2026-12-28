import 'package:flutter/material.dart';

/// Shared typography helpers so monospace song charts, tabs, chords, and
/// ChordPro source render consistently across Windows, macOS, Linux, Android,
/// iOS, and Web without relying on a Windows-only font family.
abstract final class AppTypography {
  static const String monospaceFamily = 'Consolas';
  static const List<String> monospaceFallback = <String>[
    'Menlo',
    'DejaVu Sans Mono',
    'Roboto Mono',
    'monospace',
  ];

  static TextStyle monospaceStyle({
    TextStyle? base,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
    FontStyle? fontStyle,
    double? letterSpacing,
  }) {
    final style = base ?? const TextStyle();
    return style.copyWith(
      fontFamily: monospaceFamily,
      fontFamilyFallback: monospaceFallback,
      fontSize: fontSize ?? style.fontSize,
      fontWeight: fontWeight ?? style.fontWeight,
      height: height ?? style.height,
      color: color ?? style.color,
      fontStyle: fontStyle ?? style.fontStyle,
      letterSpacing: letterSpacing ?? style.letterSpacing,
    );
  }
}
