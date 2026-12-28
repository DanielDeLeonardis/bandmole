import 'dart:convert';
import 'dart:typed_data';

enum TextCompatibilitySeverity { error, warning, info }

enum TextCompatibilityCategory {
  encoding,
  syntaxBreaking,
  typography,
  lineEndings,
}

enum TextCompatibilityIssueType {
  utf16EncodedFile,
  invalidUtf8Byte,
  replacementCharacter,
  zeroWidthOrInvisible,
  controlCharacter,
  nonBreakingSpace,
  fullWidthDelimiter,
  smartQuote,
  typographicDash,
  horizontalEllipsis,
  unicodeAccidentalInChord,
  legacyOrMixedLineEnding,
  trailingWhitespace,
}

class TextCompatibilityIssue {
  const TextCompatibilityIssue({
    required this.id,
    required this.type,
    required this.category,
    required this.severity,
    required this.startOffset,
    required this.endOffset,
    required this.lineNumber,
    required this.column,
    required this.codePoint,
    required this.originalText,
    required this.originalSnippet,
    required this.suggestedReplacement,
    this.isSafeAutoFix = true,
    this.snippetHighlightStart = -1,
    this.snippetHighlightEnd = -1,
  });

  final String id;
  final TextCompatibilityIssueType type;
  final TextCompatibilityCategory category;
  final TextCompatibilitySeverity severity;
  final int startOffset;
  final int endOffset;
  final int lineNumber;
  final int column;
  final String codePoint;
  final String originalText;
  final String suggestedReplacement;
  final String originalSnippet;
  final bool isSafeAutoFix;
  final int snippetHighlightStart;
  final int snippetHighlightEnd;

  TextCompatibilityIssue withReplacement(String replacement) {
    return TextCompatibilityIssue(
      id: id,
      type: type,
      category: category,
      severity: severity,
      startOffset: startOffset,
      endOffset: endOffset,
      lineNumber: lineNumber,
      column: column,
      codePoint: codePoint,
      originalText: originalText,
      originalSnippet: originalSnippet,
      suggestedReplacement: replacement,
      isSafeAutoFix: isSafeAutoFix,
      snippetHighlightStart: snippetHighlightStart,
      snippetHighlightEnd: snippetHighlightEnd,
    );
  }
}

class TextCompatibilityReport {
  const TextCompatibilityReport({
    required this.sourceText,
    required this.issues,
  });

  final String sourceText;
  final List<TextCompatibilityIssue> issues;

  bool get hasIssues => issues.isNotEmpty;

  bool get hasBlockingOrSyntaxIssues => issues.any(
    (issue) =>
        issue.severity == TextCompatibilitySeverity.error ||
        issue.severity == TextCompatibilitySeverity.warning,
  );

  int get errorCount => issues
      .where((issue) => issue.severity == TextCompatibilitySeverity.error)
      .length;

  int get warningCount => issues
      .where((issue) => issue.severity == TextCompatibilitySeverity.warning)
      .length;

  int get infoCount => issues
      .where((issue) => issue.severity == TextCompatibilitySeverity.info)
      .length;

  Map<TextCompatibilityCategory, List<TextCompatibilityIssue>>
  get issuesByCategory {
    final grouped = <TextCompatibilityCategory, List<TextCompatibilityIssue>>{};
    for (final issue in issues) {
      grouped.putIfAbsent(issue.category, () => <TextCompatibilityIssue>[]).add(
        issue,
      );
    }
    return grouped;
  }
}

/// Scans plain-text and ChordPro song content (plus optional raw file bytes)
/// for encoding problems, syntax-breaking invisible/full-width characters,
/// non-portable typography, and inconsistent line endings.
class TextCompatibilityScanner {
  const TextCompatibilityScanner._();

  /// Windows-1252 (CP1252) extensions for bytes 0x80–0x9F mapped to Unicode
  /// characters (and normalized to portable ASCII where appropriate for chord
  /// sheet compatibility).
  static const Map<int, String> _cp1252Map = <int, String>{
    0x80: '€',
    0x82: "'",
    0x83: 'f',
    0x84: '"',
    0x85: '...',
    0x86: '+',
    0x87: '++',
    0x88: '^',
    0x89: '%',
    0x8A: 'S',
    0x8B: '<',
    0x8C: 'OE',
    0x8E: 'Z',
    0x91: "'",
    0x92: "'",
    0x93: '"',
    0x94: '"',
    0x95: '-',
    0x96: '-',
    0x97: '-',
    0x98: '~',
    0x99: 'TM',
    0x9A: 's',
    0x9B: '>',
    0x9C: 'oe',
    0x9E: 'z',
    0x9F: 'Y',
  };

  static const Map<int, String> _fullWidthDelimiters = <int, String>{
    0xFF3B: '[',
    0xFF3D: ']',
    0xFF5B: '{',
    0xFF5D: '}',
    0xFF1A: ':',
  };

  static const Map<int, String> _smartQuotes = <int, String>{
    0x2018: "'",
    0x2019: "'",
    0x201A: "'",
    0x201B: "'",
    0x201C: '"',
    0x201D: '"',
    0x201E: '"',
    0x201F: '"',
  };

  static const Set<int> _typographicDashes = <int>{
    0x2012,
    0x2013,
    0x2014,
    0x2015,
  };

  static const Set<int> _invisibleCodeUnits = <int>{
    0x00AD, // Soft hyphen
    0x200B, // Zero-width space
    0x200C, // Zero-width non-joiner
    0x200D, // Zero-width joiner
    0x2060, // Word joiner
  };

  static const Set<String> _chordAccidentalDirectives = <String>{
    'key',
    'define',
    'chord',
  };

  static const Set<String> _commentDirectives = <String>{
    'comment',
    'c',
    'comment_italic',
    'ci',
    'comment_box',
    'cb',
  };

  /// Returns `true` if [text] contains classic-Mac (`\r`) or mixed (`\r\n` and
  /// `\n`) line endings.
  static bool hasMixedOrLegacyLineEndings(String text) {
    final stats = _countLineEndings(text);
    return stats.crOnly > 0 || (stats.crlf > 0 && stats.lfOnly > 0);
  }

  /// Scans [text] (and optional [rawBytes] when loaded from disk) and returns
  /// a structured [TextCompatibilityReport] with exact 1-based line/column
  /// coordinates and non-overlapping replacement offsets.
  static TextCompatibilityReport scan({
    required String text,
    Uint8List? rawBytes,
    bool isChordPro = true,
  }) {
    if (rawBytes != null) {
      final utf16 = _tryDecodeUtf16Bom(rawBytes);
      if (utf16 != null) {
        final preview = _lineSnippet(utf16.text, 0);
        return TextCompatibilityReport(
          sourceText: text,
          issues: List<TextCompatibilityIssue>.unmodifiable([
            TextCompatibilityIssue(
              id: 'issue_0',
              type: TextCompatibilityIssueType.utf16EncodedFile,
              category: TextCompatibilityCategory.encoding,
              severity: TextCompatibilitySeverity.error,
              startOffset: 0,
              endOffset: text.length,
              lineNumber: 1,
              column: 1,
              codePoint: utf16.encodingLabel,
              originalText: text,
              originalSnippet: preview,
              suggestedReplacement: utf16.text,
            ),
          ]),
        );
      }
    }

    final issues = <TextCompatibilityIssue>[];
    var nextId = 0;

    final invalidByteHints = rawBytes != null
        ? _extractInvalidUtf8Hints(rawBytes)
        : const <int, ({String codePoint, String replacement, bool isSafeAutoFix})>{};

    // Determine dominant line ending so mixed or classic-Mac (\r) endings can
    // be normalized consistently without flipping already-consistent files.
    final lineEndingStats = _countLineEndings(text);
    final hasClassicMac = lineEndingStats.crOnly > 0;
    final hasMixed =
        (lineEndingStats.crlf > 0 && lineEndingStats.lfOnly > 0) ||
        (hasClassicMac &&
            (lineEndingStats.crlf > 0 || lineEndingStats.lfOnly > 0));
    final targetLineEnding =
        lineEndingStats.crlf > lineEndingStats.lfOnly ? '\r\n' : '\n';
    final trailingWhitespaceSpans = _findTrailingWhitespaceSpans(text);

    var line = 1;
    var column = 1;
    var atLineStart = true;
    var lineIsComment = false;
    var insideChordBracket = false;
    var insideChordDirective = false;
    var insideCommentDirective = false;

    void addIssue({
      required TextCompatibilityIssueType type,
      required TextCompatibilityCategory category,
      required TextCompatibilitySeverity severity,
      required int startOffset,
      required int endOffset,
      required String codePoint,
      required String originalText,
      required String suggestedReplacement,
      bool isSafeAutoFix = true,
    }) {
      final snippet = _snippetWithHighlight(text, startOffset, endOffset);
      issues.add(
        TextCompatibilityIssue(
          id: 'issue_${nextId++}',
          type: type,
          category: category,
          severity: severity,
          startOffset: startOffset,
          endOffset: endOffset,
          lineNumber: line,
          column: column,
          codePoint: codePoint,
          originalText: originalText,
          originalSnippet: snippet.text,
          suggestedReplacement: suggestedReplacement,
          isSafeAutoFix: isSafeAutoFix,
          snippetHighlightStart: snippet.highlightStart,
          snippetHighlightEnd: snippet.highlightEnd,
        ),
      );
    }

    for (var i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i);

      // Handle line endings (\r+\n, \r\n, \r, \n\r, \n) without ever splitting
      // a single corrupted break (\r\r\n or \n\r) into two separate newlines.
      if (code == 0x0D) {
        var crEnd = i + 1;
        while (crEnd < text.length && text.codeUnitAt(crEnd) == 0x0D) {
          crEnd++;
        }
        final crCount = crEnd - i;
        final endsWithLf = crEnd < text.length && text.codeUnitAt(crEnd) == 0x0A;
        if (crCount == 1 && endsWithLf) {
          if (hasMixed && targetLineEnding != '\r\n') {
            addIssue(
              type: TextCompatibilityIssueType.legacyOrMixedLineEnding,
              category: TextCompatibilityCategory.lineEndings,
              severity: TextCompatibilitySeverity.warning,
              startOffset: i,
              endOffset: i + 2,
              codePoint: 'CRLF',
              originalText: '\r\n',
              suggestedReplacement: targetLineEnding,
            );
          }
          i++; // Consume the paired \n.
        } else if (crCount > 1 && endsWithLf) {
          // Compound CR+CRLF (e.g. \r\r\n): normalize to a single line break.
          final runEnd = crEnd + 1;
          addIssue(
            type: TextCompatibilityIssueType.legacyOrMixedLineEnding,
            category: TextCompatibilityCategory.lineEndings,
            severity: TextCompatibilitySeverity.warning,
            startOffset: i,
            endOffset: runEnd,
            codePoint: 'CR+CRLF',
            originalText: text.substring(i, runEnd),
            suggestedReplacement: targetLineEnding,
          );
          i = runEnd - 1;
        } else {
          addIssue(
            type: TextCompatibilityIssueType.legacyOrMixedLineEnding,
            category: TextCompatibilityCategory.lineEndings,
            severity: TextCompatibilitySeverity.warning,
            startOffset: i,
            endOffset: i + 1,
            codePoint: 'U+000D',
            originalText: '\r',
            suggestedReplacement: targetLineEnding,
          );
        }
        line++;
        column = 1;
        atLineStart = true;
        lineIsComment = false;
        insideChordBracket = false;
        insideChordDirective = false;
        insideCommentDirective = false;
        continue;
      }

      if (code == 0x0A) {
        final isInvertedLfCr =
            i + 1 < text.length &&
            text.codeUnitAt(i + 1) == 0x0D &&
            !(i + 2 < text.length && text.codeUnitAt(i + 2) == 0x0A);
        if (isInvertedLfCr) {
          // Inverted LF+CR (\n\r): normalize to a single line break.
          addIssue(
            type: TextCompatibilityIssueType.legacyOrMixedLineEnding,
            category: TextCompatibilityCategory.lineEndings,
            severity: TextCompatibilitySeverity.warning,
            startOffset: i,
            endOffset: i + 2,
            codePoint: 'LF+CR',
            originalText: '\n\r',
            suggestedReplacement: targetLineEnding,
          );
          i++;
        } else if (hasMixed && targetLineEnding != '\n') {
          addIssue(
            type: TextCompatibilityIssueType.legacyOrMixedLineEnding,
            category: TextCompatibilityCategory.lineEndings,
            severity: TextCompatibilitySeverity.warning,
            startOffset: i,
            endOffset: i + 1,
            codePoint: 'LF',
            originalText: '\n',
            suggestedReplacement: targetLineEnding,
          );
        }
        line++;
        column = 1;
        atLineStart = true;
        lineIsComment = false;
        insideChordBracket = false;
        insideChordDirective = false;
        insideCommentDirective = false;
        continue;
      }

      // Skip column increment for a valid leading UTF-8 BOM at index 0.
      if (code == 0xFEFF && i == 0) {
        continue;
      }

      // 0. Trailing whitespace (spaces, tabs, trailing NBSPs) at line end.
      final trailingEnd = trailingWhitespaceSpans[i];
      if (trailingEnd != null) {
        final rawTrailing = text.substring(i, trailingEnd);
        addIssue(
          type: TextCompatibilityIssueType.trailingWhitespace,
          category: TextCompatibilityCategory.lineEndings,
          severity: TextCompatibilitySeverity.info,
          startOffset: i,
          endOffset: trailingEnd,
          codePoint: _trailingWhitespaceCodePoint(rawTrailing),
          originalText: rawTrailing,
          suggestedReplacement: '',
        );
        column += trailingEnd - i;
        i = trailingEnd - 1;
        continue;
      }

      if (atLineStart && code != 0x20 && code != 0x09) {
        atLineStart = false;
        if (isChordPro && code == 0x23) {
          lineIsComment = true;
        }
      }

      if (isChordPro && !lineIsComment) {
        if (code == 0x7B || code == 0xFF5B) {
          final directiveName = _directiveNameAt(text, i + 1);
          insideChordDirective =
              directiveName != null &&
              _chordAccidentalDirectives.contains(directiveName);
          insideCommentDirective =
              directiveName != null &&
              _commentDirectives.contains(directiveName);
        } else if (code == 0x7D || code == 0xFF5D) {
          insideChordDirective = false;
          insideCommentDirective = false;
        } else if (!insideCommentDirective &&
            (code == 0x5B || code == 0xFF3B)) {
          insideChordBracket = true;
        } else if (code == 0x5D || code == 0xFF3D) {
          insideChordBracket = false;
        }
      }

      // 1. Encoding / replacement characters.
      if (code == 0xFFFD) {
        final hint = invalidByteHints[i];
        if (hint != null) {
          addIssue(
            type: TextCompatibilityIssueType.invalidUtf8Byte,
            category: TextCompatibilityCategory.encoding,
            severity: TextCompatibilitySeverity.error,
            startOffset: i,
            endOffset: i + 1,
            codePoint: hint.codePoint,
            originalText: text[i],
            suggestedReplacement: hint.replacement,
            isSafeAutoFix: hint.isSafeAutoFix,
          );
        } else {
          addIssue(
            type: TextCompatibilityIssueType.replacementCharacter,
            category: TextCompatibilityCategory.encoding,
            severity: TextCompatibilitySeverity.error,
            startOffset: i,
            endOffset: i + 1,
            codePoint: 'U+FFFD',
            originalText: text[i],
            suggestedReplacement: '',
            isSafeAutoFix: false,
          );
        }
      }
      // 2. Mid-file BOM or zero-width/invisible characters (leading BOM at index 0 is valid).
      else if ((code == 0xFEFF && i > 0) ||
          _invisibleCodeUnits.contains(code)) {
        addIssue(
          type: TextCompatibilityIssueType.zeroWidthOrInvisible,
          category: TextCompatibilityCategory.syntaxBreaking,
          severity: TextCompatibilitySeverity.warning,
          startOffset: i,
          endOffset: i + 1,
          codePoint: _formatCodePoint(code),
          originalText: text[i],
          suggestedReplacement: '',
        );
      }
      // 3. C0 / C1 control characters (excluding \t, \r, \n).
      else if (_isDisallowedControlChar(code)) {
        addIssue(
          type: TextCompatibilityIssueType.controlCharacter,
          category: TextCompatibilityCategory.syntaxBreaking,
          severity: TextCompatibilitySeverity.warning,
          startOffset: i,
          endOffset: i + 1,
          codePoint: _formatCodePoint(code),
          originalText: text[i],
          suggestedReplacement: '',
        );
      }
      // 4. Non-breaking space.
      else if (code == 0x00A0) {
        addIssue(
          type: TextCompatibilityIssueType.nonBreakingSpace,
          category: TextCompatibilityCategory.syntaxBreaking,
          severity: TextCompatibilitySeverity.warning,
          startOffset: i,
          endOffset: i + 1,
          codePoint: 'U+00A0',
          originalText: text[i],
          suggestedReplacement: ' ',
        );
      }
      // 5. Full-width ChordPro delimiters.
      else if (_fullWidthDelimiters.containsKey(code)) {
        addIssue(
          type: TextCompatibilityIssueType.fullWidthDelimiter,
          category: TextCompatibilityCategory.syntaxBreaking,
          severity: TextCompatibilitySeverity.warning,
          startOffset: i,
          endOffset: i + 1,
          codePoint: _formatCodePoint(code),
          originalText: text[i],
          suggestedReplacement: _fullWidthDelimiters[code]!,
        );
      }
      // 6. Smart/curly quotes.
      else if (_smartQuotes.containsKey(code)) {
        addIssue(
          type: TextCompatibilityIssueType.smartQuote,
          category: TextCompatibilityCategory.typography,
          severity: TextCompatibilitySeverity.info,
          startOffset: i,
          endOffset: i + 1,
          codePoint: _formatCodePoint(code),
          originalText: text[i],
          suggestedReplacement: _smartQuotes[code]!,
        );
      }
      // 7. Typographic dashes.
      else if (_typographicDashes.contains(code)) {
        addIssue(
          type: TextCompatibilityIssueType.typographicDash,
          category: TextCompatibilityCategory.typography,
          severity: TextCompatibilitySeverity.info,
          startOffset: i,
          endOffset: i + 1,
          codePoint: _formatCodePoint(code),
          originalText: text[i],
          suggestedReplacement: '-',
        );
      }
      // 8. Horizontal ellipsis.
      else if (code == 0x2026) {
        addIssue(
          type: TextCompatibilityIssueType.horizontalEllipsis,
          category: TextCompatibilityCategory.typography,
          severity: TextCompatibilitySeverity.info,
          startOffset: i,
          endOffset: i + 1,
          codePoint: 'U+2026',
          originalText: text[i],
          suggestedReplacement: '...',
        );
      }
      // 9. Unicode sharp/flat symbols inside [Chord] brackets or {key}/{define}/{chord} directives.
      else if (isChordPro &&
          !lineIsComment &&
          !insideCommentDirective &&
          (insideChordBracket || insideChordDirective) &&
          (code == 0x266F || code == 0x266D)) {
        addIssue(
          type: TextCompatibilityIssueType.unicodeAccidentalInChord,
          category: TextCompatibilityCategory.typography,
          severity: TextCompatibilitySeverity.info,
          startOffset: i,
          endOffset: i + 1,
          codePoint: _formatCodePoint(code),
          originalText: text[i],
          suggestedReplacement: code == 0x266F ? '#' : 'b',
        );
      }

      // Count Unicode scalar values rather than UTF-16 code units by skipping
      // trailing low surrogates (0xDC00–0xDFFF).
      if (code < 0xDC00 || code > 0xDFFF) {
        column++;
      }
    }

    return TextCompatibilityReport(
      sourceText: text,
      issues: List<TextCompatibilityIssue>.unmodifiable(issues),
    );
  }

  /// Applies [selectedIssues] to [text], replacing only the user-confirmed
  /// offsets while preserving every untouched character and directive.
  static String applyFixes(
    String text,
    Iterable<TextCompatibilityIssue> selectedIssues,
  ) {
    final sorted =
        selectedIssues
            .where(
              (issue) =>
                  issue.startOffset >= 0 &&
                  issue.endOffset >= issue.startOffset &&
                  issue.endOffset <= text.length,
            )
            .toList()
          ..sort((a, b) => b.startOffset.compareTo(a.startOffset));

    var updated = text;
    var lastStart = updated.length + 1;
    for (final issue in sorted) {
      if (issue.endOffset > lastStart) {
        continue; // Skip any overlapping range defensively.
      }
      updated = updated.replaceRange(
        issue.startOffset,
        issue.endOffset,
        issue.suggestedReplacement,
      );
      lastStart = issue.startOffset;
    }
    return updated;
  }

  static bool _isDisallowedControlChar(int code) {
    if (code == 0x09 || code == 0x0A || code == 0x0D) return false;
    return code < 0x20 || (code >= 0x7F && code <= 0x9F);
  }

  static String _formatCodePoint(int code) =>
      'U+${code.toRadixString(16).toUpperCase().padLeft(4, '0')}';

  static ({int crlf, int lfOnly, int crOnly}) _countLineEndings(String text) {
    var crlf = 0;
    var lfOnly = 0;
    var crOnly = 0;
    for (var i = 0; i < text.length; i++) {
      final code = text.codeUnitAt(i);
      if (code == 0x0D) {
        var crEnd = i + 1;
        while (crEnd < text.length && text.codeUnitAt(crEnd) == 0x0D) {
          crEnd++;
        }
        final crCount = crEnd - i;
        final endsWithLf = crEnd < text.length && text.codeUnitAt(crEnd) == 0x0A;
        if (crCount == 1 && endsWithLf) {
          crlf++;
          i++;
        } else if (crCount > 1 && endsWithLf) {
          crOnly++;
          i = crEnd;
        } else {
          crOnly++;
        }
      } else if (code == 0x0A) {
        final isInvertedLfCr =
            i + 1 < text.length &&
            text.codeUnitAt(i + 1) == 0x0D &&
            !(i + 2 < text.length && text.codeUnitAt(i + 2) == 0x0A);
        if (isInvertedLfCr) {
          crOnly++;
          i++;
        } else {
          lfOnly++;
        }
      }
    }
    return (crlf: crlf, lfOnly: lfOnly, crOnly: crOnly);
  }

  static ({String encodingLabel, String text})? _tryDecodeUtf16Bom(
    Uint8List bytes,
  ) {
    if (bytes.length < 4 || bytes.length.isOdd) return null;
    final isLe = bytes[0] == 0xFF && bytes[1] == 0xFE;
    final isBe = bytes[0] == 0xFE && bytes[1] == 0xFF;
    if (!isLe && !isBe) return null;
    final codeUnits = <int>[];
    for (var i = 2; i + 1 < bytes.length; i += 2) {
      final unit = isLe
          ? (bytes[i] | (bytes[i + 1] << 8))
          : ((bytes[i] << 8) | bytes[i + 1]);
      codeUnits.add(unit);
    }
    return (
      encodingLabel: isLe ? 'UTF-16LE' : 'UTF-16BE',
      text: String.fromCharCodes(codeUnits),
    );
  }

  static String? _directiveNameAt(String text, int start) {
    var i = start;
    while (i < text.length &&
        (text.codeUnitAt(i) == 0x20 || text.codeUnitAt(i) == 0x09)) {
      i++;
    }
    final nameStart = i;
    while (i < text.length) {
      final c = text.codeUnitAt(i);
      final isNameChar =
          (c >= 0x41 && c <= 0x5A) ||
          (c >= 0x61 && c <= 0x7A) ||
          (c >= 0x30 && c <= 0x39) ||
          c == 0x5F;
      if (!isNameChar) break;
      i++;
    }
    if (i == nameStart) return null;
    return text.substring(nameStart, i).toLowerCase();
  }

  static Map<int, int> _findTrailingWhitespaceSpans(String text) {
    final spans = <int, int>{};
    var lineStart = 0;
    var i = 0;
    while (i <= text.length) {
      final isEnd = i == text.length;
      final code = isEnd ? 0 : text.codeUnitAt(i);
      if (isEnd || code == 0x0A || code == 0x0D) {
        var wsStart = i;
        while (wsStart > lineStart) {
          final prev = text.codeUnitAt(wsStart - 1);
          if (prev == 0x20 || prev == 0x09 || prev == 0x00A0) {
            wsStart--;
          } else {
            break;
          }
        }
        if (wsStart < i) {
          spans[wsStart] = i;
        }
        if (isEnd) break;
        if (code == 0x0D) {
          var crEnd = i + 1;
          while (crEnd < text.length && text.codeUnitAt(crEnd) == 0x0D) {
            crEnd++;
          }
          if (crEnd < text.length && text.codeUnitAt(crEnd) == 0x0A) {
            i = crEnd + 1;
          } else {
            i += 1;
          }
        } else {
          final isInvertedLfCr =
              i + 1 < text.length &&
              text.codeUnitAt(i + 1) == 0x0D &&
              !(i + 2 < text.length && text.codeUnitAt(i + 2) == 0x0A);
          i += isInvertedLfCr ? 2 : 1;
        }
        lineStart = i;
        continue;
      }
      i++;
    }
    return spans;
  }

  static String _trailingWhitespaceCodePoint(String raw) {
    var hasSpace = false;
    var hasTab = false;
    var hasNbsp = false;
    for (var i = 0; i < raw.length; i++) {
      final c = raw.codeUnitAt(i);
      if (c == 0x20) {
        hasSpace = true;
      } else if (c == 0x09) {
        hasTab = true;
      } else if (c == 0x00A0) {
        hasNbsp = true;
      }
    }
    final parts = <String>[
      if (hasSpace) 'U+0020',
      if (hasTab) 'U+0009',
      if (hasNbsp) 'U+00A0',
    ];
    return parts.isEmpty ? 'WS' : parts.join('/');
  }

  static String _formatWhitespaceRun(String raw) {
    final buffer = StringBuffer();
    var i = 0;
    while (i < raw.length) {
      final unit = raw.codeUnitAt(i);
      var count = 1;
      while (i + count < raw.length && raw.codeUnitAt(i + count) == unit) {
        count++;
      }
      final label = switch (unit) {
        0x20 => 'SPACE',
        0x09 => 'TAB',
        0x00A0 => 'NBSP',
        _ => _formatCodePoint(unit),
      };
      buffer.write(count == 1 ? '[$label]' : '[$label×$count]');
      i += count;
    }
    return buffer.toString();
  }

  static String _visibleToken(String raw, int code) {
    if (raw == '\r\n') return '[CRLF]';
    if (raw == '\n\r') return '[LF][CR]';
    if (raw.length > 2 &&
        raw.endsWith('\r\n') &&
        raw.codeUnits.sublist(0, raw.length - 1).every((c) => c == 0x0D)) {
      return '[CR][CRLF]';
    }
    if (raw == '\r') return '[CR]';
    if (raw == '\n') return '[LF]';
    if (raw.isNotEmpty &&
        (raw.length > 1 || code == 0x20 || code == 0x09) &&
        raw.codeUnits.every((c) => c == 0x20 || c == 0x09 || c == 0x00A0)) {
      return _formatWhitespaceRun(raw);
    }
    switch (code) {
      case 0x00A0:
        return '[NBSP]';
      case 0x00AD:
        return '[SHY]';
      case 0x200B:
        return '[ZWSP]';
      case 0x200C:
        return '[ZWNJ]';
      case 0x200D:
        return '[ZWJ]';
      case 0x2060:
        return '[WJ]';
      case 0xFEFF:
        return '[BOM]';
      default:
        if (_isDisallowedControlChar(code)) {
          return '[${_formatCodePoint(code)}]';
        }
        return raw;
    }
  }

  static ({String text, int highlightStart, int highlightEnd})
  _snippetWithHighlight(String text, int startOffset, int endOffset) {
    var lineStart = startOffset;
    while (lineStart > 0) {
      final prev = text.codeUnitAt(lineStart - 1);
      if (prev == 0x0A || prev == 0x0D) break;
      lineStart--;
    }
    var lineEnd = startOffset;
    while (lineEnd < text.length) {
      final cur = text.codeUnitAt(lineEnd);
      if (cur == 0x0A || cur == 0x0D) break;
      lineEnd++;
    }
    final lineText = text.substring(lineStart, lineEnd);
    final relStart = (startOffset - lineStart).clamp(0, lineText.length);
    final relEnd = (endOffset - lineStart).clamp(relStart, lineText.length);
    var windowStart = 0;
    var windowEnd = lineText.length;
    if (lineText.length > 60) {
      windowStart = (relStart - 25).clamp(0, lineText.length - 60);
      windowEnd = (windowStart + 60).clamp(windowStart, lineText.length);
    }

    final prefix = lineText.substring(windowStart, relStart);
    final rawTarget = text.substring(startOffset, endOffset);
    final token = _visibleToken(
      rawTarget,
      rawTarget.isNotEmpty ? rawTarget.codeUnitAt(0) : 0,
    );
    final suffix = relEnd < windowEnd
        ? lineText.substring(relEnd, windowEnd)
        : '';
    final rendered = '$prefix$token$suffix';
    return (
      text: rendered,
      highlightStart: prefix.length,
      highlightEnd: prefix.length + token.length,
    );
  }

  static String _lineSnippet(String text, int offset) {
    var start = offset;
    while (start > 0) {
      final prev = text.codeUnitAt(start - 1);
      if (prev == 0x0A || prev == 0x0D) break;
      start--;
    }
    var end = offset;
    while (end < text.length) {
      final cur = text.codeUnitAt(end);
      if (cur == 0x0A || cur == 0x0D) break;
      end++;
    }
    final lineText = text.substring(start, end);
    if (lineText.length <= 60) return lineText;
    final rel = offset - start;
    final windowStart = (rel - 25).clamp(0, lineText.length - 60);
    final windowEnd = (windowStart + 60).clamp(windowStart, lineText.length);
    return lineText.substring(windowStart, windowEnd);
  }

  /// Maps UTF-16 offsets of `U+FFFD` replacement characters produced by
  /// `utf8.decode(rawBytes, allowMalformed: true)` back to the original invalid
  /// byte sequence (maximal subpart per RFC 3629 / WHATWG UTF-8 decoding) and
  /// its Windows-1252 / Latin-1 character suggestion.
  static Map<int, ({String codePoint, String replacement, bool isSafeAutoFix})>
  _extractInvalidUtf8Hints(Uint8List bytes) {
    final hints =
        <int, ({String codePoint, String replacement, bool isSafeAutoFix})>{};
    var utf16Offset = 0;
    var i = 0;
    while (i < bytes.length) {
      final b0 = bytes[i];
      if (b0 < 0x80) {
        utf16Offset += 1;
        i += 1;
        continue;
      }
      final seqLen = _validUtf8SequenceLength(bytes, i);
      if (seqLen > 0) {
        final decoded = utf8.decode(bytes.sublist(i, i + seqLen));
        utf16Offset += decoded.length;
        i += seqLen;
        continue;
      }
      // Invalid byte sequence -> Dart's allowMalformed decoder emits one U+FFFD
      // per maximal subpart at utf16Offset.
      final badLen = _malformedUtf8SubpartLength(bytes, i);
      final hexParts = <String>[];
      final buffer = StringBuffer();
      var allMapped = true;
      for (var k = 0; k < badLen; k++) {
        final b = bytes[i + k];
        hexParts.add('0x${b.toRadixString(16).toUpperCase().padLeft(2, '0')}');
        final mapped = _decodeWindows1252Byte(b);
        if (mapped.isEmpty) {
          allMapped = false;
        } else {
          buffer.write(mapped);
        }
      }
      final replacement = buffer.toString();
      hints[utf16Offset] = (
        codePoint: hexParts.join(' '),
        replacement: replacement,
        isSafeAutoFix: allMapped && replacement.isNotEmpty,
      );
      utf16Offset += 1;
      i += badLen;
    }
    return hints;
  }

  static bool _isValidSecondUtf8Byte(int b0, int b1) {
    if (b0 == 0xE0) return b1 >= 0xA0 && b1 <= 0xBF;
    if (b0 == 0xED) return b1 >= 0x80 && b1 <= 0x9F;
    if (b0 == 0xF0) return b1 >= 0x90 && b1 <= 0xBF;
    if (b0 == 0xF4) return b1 >= 0x80 && b1 <= 0x8F;
    return (b1 & 0xC0) == 0x80;
  }

  static int _malformedUtf8SubpartLength(Uint8List bytes, int index) {
    final b0 = bytes[index];
    if (b0 >= 0xE0 && b0 <= 0xEF && index + 1 < bytes.length) {
      if (_isValidSecondUtf8Byte(b0, bytes[index + 1])) return 2;
    } else if (b0 >= 0xF0 && b0 <= 0xF4 && index + 1 < bytes.length) {
      if (_isValidSecondUtf8Byte(b0, bytes[index + 1])) {
        if (index + 2 < bytes.length && (bytes[index + 2] & 0xC0) == 0x80) {
          return 3;
        }
        return 2;
      }
    }
    return 1;
  }

  static int _validUtf8SequenceLength(Uint8List bytes, int index) {
    final b0 = bytes[index];
    if (b0 >= 0xC2 && b0 <= 0xDF && index + 1 < bytes.length) {
      final b1 = bytes[index + 1];
      if ((b1 & 0xC0) == 0x80) return 2;
    } else if (b0 >= 0xE0 && b0 <= 0xEF && index + 2 < bytes.length) {
      final b1 = bytes[index + 1];
      final b2 = bytes[index + 2];
      if (_isValidSecondUtf8Byte(b0, b1) && (b2 & 0xC0) == 0x80) return 3;
    } else if (b0 >= 0xF0 && b0 <= 0xF4 && index + 3 < bytes.length) {
      final b1 = bytes[index + 1];
      final b2 = bytes[index + 2];
      final b3 = bytes[index + 3];
      if (_isValidSecondUtf8Byte(b0, b1) &&
          (b2 & 0xC0) == 0x80 &&
          (b3 & 0xC0) == 0x80) {
        return 4;
      }
    }
    return 0;
  }

  static String _decodeWindows1252Byte(int byte) {
    if (_cp1252Map.containsKey(byte)) {
      return _cp1252Map[byte]!;
    }
    if (byte == 0xA0) return ' ';
    if (byte >= 0xA1 && byte <= 0xFF) {
      return String.fromCharCode(byte);
    }
    return '';
  }
}
