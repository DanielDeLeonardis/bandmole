import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/src/features/chordpro_editor/domain/text_compatibility_scanner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TextCompatibilityScanner', () {
    test('returns clean report for valid UTF-8 ChordPro with leading BOM and consistent line endings', () {
      const cleanLf = '\uFEFF{title: Clean Song}\n[G]Hello\tWorld\n[D]Fine\n';
      final reportLf = TextCompatibilityScanner.scan(
        text: cleanLf,
        rawBytes: Uint8List.fromList(utf8.encode(cleanLf)),
      );
      expect(reportLf.hasIssues, isFalse);
      expect(reportLf.hasBlockingOrSyntaxIssues, isFalse);
      expect(reportLf.errorCount, 0);
      expect(reportLf.warningCount, 0);
      expect(reportLf.infoCount, 0);
      expect(reportLf.issuesByCategory, isEmpty);

      const cleanCrlf = '{title: Windows Song}\r\n[C]Line 1\r\n[G]Line 2\r\n';
      final reportCrlf = TextCompatibilityScanner.scan(text: cleanCrlf);
      expect(reportCrlf.hasIssues, isFalse);
    });

    test('detects invalid UTF-8 / Windows-1252 bytes alongside multi-byte UTF-8 sequences', () {
      // Combine valid 2-byte (é), 3-byte (€, 0xE0/0xED boundaries), 4-byte (🎸),
      // plus raw CP1252 bytes: 0x92 ('), 0x93 ("), 0x96 (-), 0x85 (...),
      // 0xA0 (space), 0xE9 (é), and 0x81 (unmapped CP1252 -> empty).
      final bytes = Uint8List.fromList(<int>[
        ...utf8.encode('Caf\u00E9 \u0800 \uD7FF \u20AC \u{10000} \u{1F3B8} It'),
        0x92,
        ...utf8.encode('s '),
        0x93,
        ...utf8.encode('live'),
        0x94,
        0xA0,
        0x96,
        0x85,
        0xE9,
        0x20,
        0x81,
      ]);
      final decoded = utf8.decode(bytes, allowMalformed: true);
      final report = TextCompatibilityScanner.scan(
        text: decoded,
        rawBytes: bytes,
      );

      final encodingIssues = report.issues
          .where((i) => i.type == TextCompatibilityIssueType.invalidUtf8Byte)
          .toList();
      expect(encodingIssues, hasLength(8));
      expect(report.hasBlockingOrSyntaxIssues, isTrue);
      expect(report.errorCount, 8);
      expect(
        encodingIssues.map((i) => i.codePoint),
        ['0x92', '0x93', '0x94', '0xA0', '0x96', '0x85', '0xE9', '0x81'],
      );
      expect(
        encodingIssues.map((i) => i.suggestedReplacement),
        ["'", '"', '"', ' ', '-', '...', 'é', ''],
      );
      final allEncoding = report.issuesByCategory[TextCompatibilityCategory.encoding]!;
      expect(allEncoding, hasLength(8));
      expect(
        TextCompatibilityScanner.applyFixes(decoded, encodingIssues),
        contains("It's \"live\" -...é "),
      );
    });

    test('tracks multi-byte malformed UTF-8 maximal subparts without losing offset alignment', () {
      // 0xE9 0x92 is a 2-byte malformed maximal subpart (é' in CP1252),
      // 0xF0 0x92 0x93 is a 3-byte malformed maximal subpart (ð'" in CP1252),
      // 0xF0 0x92 followed by 'x' is a 2-byte malformed maximal subpart (ð' in CP1252),
      // followed by a standalone 0x92 (').
      final bytes = Uint8List.fromList(<int>[
        0xE9,
        0x92,
        0x20,
        0xF0,
        0x92,
        0x93,
        0x20,
        0xF0,
        0x92,
        ...utf8.encode('x'),
        0x92,
      ]);
      final decoded = utf8.decode(bytes, allowMalformed: true);
      final report = TextCompatibilityScanner.scan(text: decoded, rawBytes: bytes);

      expect(report.issues, hasLength(4));
      expect(
        report.issues.map((i) => i.codePoint),
        ['0xE9 0x92', '0xF0 0x92 0x93', '0xF0 0x92', '0x92'],
      );
      expect(
        report.issues.map((i) => i.suggestedReplacement),
        ["é'", 'ð\'"', "ð'", "'"],
      );
      expect(report.issues.every((i) => i.isSafeAutoFix), isTrue);
      expect(
        TextCompatibilityScanner.applyFixes(decoded, report.issues),
        "é' ð'\" ð'x'",
      );
    });

    test('detects unmapped CP1252 byte 0x81 and literal U+FFFD without rawBytes', () {
      final bytes = Uint8List.fromList(<int>[...utf8.encode('A'), 0x81, ...utf8.encode('B')]);
      final decoded = utf8.decode(bytes, allowMalformed: true);
      final withBytes = TextCompatibilityScanner.scan(text: decoded, rawBytes: bytes);
      expect(withBytes.issues.single.type, TextCompatibilityIssueType.invalidUtf8Byte);
      expect(withBytes.issues.single.codePoint, '0x81');
      expect(withBytes.issues.single.isSafeAutoFix, isFalse);

      final withoutBytes = TextCompatibilityScanner.scan(text: 'Bad \uFFFD char');
      expect(withoutBytes.issues.single.type, TextCompatibilityIssueType.replacementCharacter);
      expect(withoutBytes.issues.single.codePoint, 'U+FFFD');
      expect(withoutBytes.issues.single.isSafeAutoFix, isFalse);
      expect(withoutBytes.issues.single.lineNumber, 1);
      expect(withoutBytes.issues.single.column, 5);
    });

    test('detects invisible, control, NBSP, full-width delimiters, typography, and chord accidentals with exact line/col', () {
      const sample =
          '｛title：My\u00A0Song\u200B｝\n'
          '［F♯m］Don\u2019t \u201Cstop\u201D \u2014 wait\u2026\x07\n'
          'Line with \uFEFFmid-BOM and [B♭] plus plain ♯ outside\n';

      final report = TextCompatibilityScanner.scan(text: sample);
      final types = report.issues.map((i) => i.type).toSet();

      expect(
        types,
        containsAll(<TextCompatibilityIssueType>[
          TextCompatibilityIssueType.fullWidthDelimiter,
          TextCompatibilityIssueType.nonBreakingSpace,
          TextCompatibilityIssueType.zeroWidthOrInvisible,
          TextCompatibilityIssueType.smartQuote,
          TextCompatibilityIssueType.typographicDash,
          TextCompatibilityIssueType.horizontalEllipsis,
          TextCompatibilityIssueType.controlCharacter,
          TextCompatibilityIssueType.unicodeAccidentalInChord,
        ]),
      );

      // Plain ♯ outside [...] is NOT flagged as unicodeAccidentalInChord.
      final accidentals = report.issues
          .where((i) => i.type == TextCompatibilityIssueType.unicodeAccidentalInChord)
          .toList();
      expect(accidentals, hasLength(2));
      expect(accidentals[0].suggestedReplacement, '#');
      expect(accidentals[0].lineNumber, 2);
      expect(accidentals[1].suggestedReplacement, 'b');
      expect(accidentals[1].lineNumber, 3);

      // Apply all fixes and verify exact repaired output + idempotency.
      final repaired = TextCompatibilityScanner.applyFixes(sample, report.issues);
      expect(
        repaired,
        '{title:My Song}\n'
        '[F#m]Don\'t "stop" - wait...\n'
        'Line with mid-BOM and [Bb] plus plain ♯ outside\n',
      );
      expect(TextCompatibilityScanner.scan(text: repaired).hasIssues, isFalse);
    });

    test('detects classic-Mac CR and mixed CRLF/LF line endings and normalizes cleanly', () {
      const classicMac = 'Line 1\rLine 2\rLine 3';
      final macReport = TextCompatibilityScanner.scan(text: classicMac);
      expect(macReport.issues, hasLength(2));
      expect(
        macReport.issues.every(
          (i) => i.type == TextCompatibilityIssueType.legacyOrMixedLineEnding,
        ),
        isTrue,
      );
      final macFixed = TextCompatibilityScanner.applyFixes(
        classicMac,
        macReport.issues,
      );
      expect(macFixed, 'Line 1\nLine 2\nLine 3');
      expect(TextCompatibilityScanner.scan(text: macFixed).hasIssues, isFalse);

      // Mixed LF-dominant (2 LF vs 1 CRLF) normalizes CRLF -> LF.
      const lfDominant = 'A\r\nB\nC\n';
      final lfReport = TextCompatibilityScanner.scan(text: lfDominant);
      expect(lfReport.issues, hasLength(1));
      expect(lfReport.issues.single.codePoint, 'CRLF');
      expect(lfReport.issues.single.suggestedReplacement, '\n');
      expect(
        TextCompatibilityScanner.applyFixes(lfDominant, lfReport.issues),
        'A\nB\nC\n',
      );

      // Mixed CRLF-dominant (2 CRLF vs 1 LF) normalizes LF -> CRLF.
      const crlfDominant = 'A\r\nB\r\nC\nD';
      final crlfReport = TextCompatibilityScanner.scan(text: crlfDominant);
      expect(crlfReport.issues, hasLength(1));
      expect(crlfReport.issues.single.codePoint, 'LF');
      expect(crlfReport.issues.single.suggestedReplacement, '\r\n');
      expect(
        TextCompatibilityScanner.applyFixes(crlfDominant, crlfReport.issues),
        'A\r\nB\r\nC\r\nD',
      );
    });

    test('supports partial selection, long-line snippet windowing, and ignores overlapping offsets', () {
      final longLine = '${'x' * 40}\u2019${'y' * 40}\u2014end';
      final report = TextCompatibilityScanner.scan(text: longLine);
      expect(report.issues, hasLength(2));
      expect(report.issues.first.originalSnippet.length, lessThanOrEqualTo(60));
      expect(report.infoCount, 2);

      // Partial selection: fix only the smart quote, leave the em-dash untouched.
      final partial = TextCompatibilityScanner.applyFixes(longLine, [
        report.issues.first,
      ]);
      expect(partial, contains("x'y"));
      expect(partial, contains('\u2014end'));

      // Overlapping defensive check: duplicate issue passed twice applies once cleanly.
      final deduped = TextCompatibilityScanner.applyFixes(longLine, [
        report.issues.first,
        report.issues.first,
      ]);
      expect(deduped, partial);
    });

    test('detects UTF-16LE and UTF-16BE BOM files and restores clean UTF-8 text (TD-06)', () {
      const expected = '{title: Acoustic}\n[G]Hello world\n';
      final leBytes = <int>[0xFF, 0xFE];
      final beBytes = <int>[0xFE, 0xFF];
      for (final unit in expected.codeUnits) {
        leBytes
          ..add(unit & 0xFF)
          ..add((unit >> 8) & 0xFF);
        beBytes
          ..add((unit >> 8) & 0xFF)
          ..add(unit & 0xFF);
      }

      for (final entry in [
        (label: 'UTF-16LE', bytes: Uint8List.fromList(leBytes)),
        (label: 'UTF-16BE', bytes: Uint8List.fromList(beBytes)),
      ]) {
        final mangled = utf8.decode(entry.bytes, allowMalformed: true);
        final report = TextCompatibilityScanner.scan(
          text: mangled,
          rawBytes: entry.bytes,
        );
        expect(report.issues, hasLength(1));
        final issue = report.issues.single;
        expect(issue.type, TextCompatibilityIssueType.utf16EncodedFile);
        expect(issue.codePoint, entry.label);
        expect(issue.isSafeAutoFix, isTrue);
        expect(issue.originalSnippet, '{title: Acoustic}');
        final repaired = TextCompatibilityScanner.applyFixes(mangled, [issue]);
        expect(repaired, expected);
        expect(TextCompatibilityScanner.scan(text: repaired).hasIssues, isFalse);
      }
    });

    test('hasMixedOrLegacyLineEndings distinguishes uniform vs mixed/legacy endings (TD-07)', () {
      expect(TextCompatibilityScanner.hasMixedOrLegacyLineEndings('a\nb\n'), isFalse);
      expect(TextCompatibilityScanner.hasMixedOrLegacyLineEndings('a\r\nb\r\n'), isFalse);
      expect(TextCompatibilityScanner.hasMixedOrLegacyLineEndings('a\rb'), isTrue);
      expect(TextCompatibilityScanner.hasMixedOrLegacyLineEndings('a\r\nb\n'), isTrue);
    });

    test('produces visible markers and exact highlight spans for invisible/control chars (TD-08)', () {
      const sample = 'A\u200BB\u00A0C\u00ADD\u200CE\u200DF\u2060G\uFEFFH\x07I\rJ';
      final report = TextCompatibilityScanner.scan(text: sample);
      final tokens = report.issues
          .map(
            (i) => i.originalSnippet.substring(
              i.snippetHighlightStart,
              i.snippetHighlightEnd,
            ),
          )
          .toList();
      expect(tokens, [
        '[ZWSP]',
        '[NBSP]',
        '[SHY]',
        '[ZWNJ]',
        '[ZWJ]',
        '[WJ]',
        '[BOM]',
        '[U+0007]',
        '[CR]',
      ]);
    });

    test('respects isChordPro context, directives, comments, leading BOM, and surrogate columns (TD-09)', () {
      // Leading BOM at index 0 should NOT shift column numbers on line 1;
      // non-BMP emoji (🎸) should count as 1 column, not 2 UTF-16 code units.
      const bomAndEmoji = '\uFEFF\u{1F3B8}A\u2019';
      final bomReport = TextCompatibilityScanner.scan(text: bomAndEmoji);
      expect(bomReport.issues, hasLength(1));
      expect(bomReport.issues.single.lineNumber, 1);
      expect(bomReport.issues.single.column, 3);

      // Plain-text (.txt) should NOT flag Unicode accidentals inside [Verse 1 — B♭].
      const plainTxt = '[Verse 1 - B\u266D]\nHello\n';
      final plainReport = TextCompatibilityScanner.scan(
        text: plainTxt,
        isChordPro: false,
      );
      expect(plainReport.hasIssues, isFalse);

      // ChordPro should flag Unicode ♯/♭ in [F♯m], {key: B♭}, {define: C♯m}, {chord: E♭},
      // while ignoring # [B♭] comments and {comment: [B♭]} directives.
      const chordPro =
          '# [B\u266D] comment line\n'
          '{comment: play [B\u266D]}\n'
          '{key: B\u266D}\n'
          '{define: F\u266Fm frets 2 4 4 2 2 2}\n'
          '{chord: E\u266D}\n'
          '[C\u266F]Hi\n';
      final cpReport = TextCompatibilityScanner.scan(
        text: chordPro,
        isChordPro: true,
      );
      expect(cpReport.issues, hasLength(4));
      expect(
        cpReport.issues.map((i) => (i.lineNumber, i.suggestedReplacement)),
        [(3, 'b'), (4, '#'), (5, 'b'), (6, '#')],
      );

      // Custom replacement via withReplacement (TD-10c).
      const broken = 'Hi\uFFFD';
      final fffdReport = TextCompatibilityScanner.scan(text: broken);
      final custom = fffdReport.issues.single.withReplacement('!');
      expect(TextCompatibilityScanner.applyFixes(broken, [custom]), 'Hi!');
    });

    test('detects and removes trailing spaces, tabs, and trailing NBSPs in both .txt and ChordPro files (Phase 8)', () {
      const chordPro = '{title: Demo}   \n[G]Hello world\t\n   \n[C]Last line \t\u00A0';
      final cpReport = TextCompatibilityScanner.scan(
        text: chordPro,
        isChordPro: true,
      );
      expect(cpReport.hasBlockingOrSyntaxIssues, isFalse);
      expect(cpReport.issues, hasLength(4));
      expect(
        cpReport.issues.every(
          (i) =>
              i.type == TextCompatibilityIssueType.trailingWhitespace &&
              i.category == TextCompatibilityCategory.lineEndings &&
              i.severity == TextCompatibilitySeverity.info &&
              i.isSafeAutoFix &&
              i.suggestedReplacement.isEmpty,
        ),
        isTrue,
      );
      expect(cpReport.issues[0].codePoint, 'U+0020');
      expect(cpReport.issues[1].codePoint, 'U+0009');
      expect(cpReport.issues[3].codePoint, 'U+0020/U+0009/U+00A0');

      final tokens = cpReport.issues
          .map(
            (i) => i.originalSnippet.substring(
              i.snippetHighlightStart,
              i.snippetHighlightEnd,
            ),
          )
          .toList();
      expect(tokens, [
        '[SPACE×3]',
        '[TAB]',
        '[SPACE×3]',
        '[SPACE][TAB][NBSP]',
      ]);

      final cleanedCp = TextCompatibilityScanner.applyFixes(
        chordPro,
        cpReport.issues,
      );
      expect(cleanedCp, '{title: Demo}\n[G]Hello world\n\n[C]Last line');
      expect(TextCompatibilityScanner.scan(text: cleanedCp).hasIssues, isFalse);

      // Plain-text (.txt) with CRLF + trailing spaces/tabs + mid-line NBSP:
      // non-overlapping spans preserve line endings while removing trailing whitespace.
      const plainTxt = 'Verse 1  \r\nHello\u00A0world\t\t\r\n';
      final txtReport = TextCompatibilityScanner.scan(
        text: plainTxt,
        isChordPro: false,
      );
      expect(
        txtReport.issues.map((i) => i.type).toList(),
        [
          TextCompatibilityIssueType.trailingWhitespace,
          TextCompatibilityIssueType.nonBreakingSpace,
          TextCompatibilityIssueType.trailingWhitespace,
        ],
      );
      final cleanedTxt = TextCompatibilityScanner.applyFixes(
        plainTxt,
        txtReport.issues,
      );
      expect(cleanedTxt, 'Verse 1\r\nHello world\r\n');
      expect(
        TextCompatibilityScanner.scan(text: cleanedTxt, isChordPro: false).hasIssues,
        isFalse,
      );
    });

    test('normalizes compound CR+CRLF (\\r\\r\\n) and inverted LF+CR (\\n\\r) without adding blank lines', () {
      const doubleCr = 'Line 1  \r\r\nLine 2\r\r\nLine 3';
      final crReport = TextCompatibilityScanner.scan(text: doubleCr);
      expect(
        TextCompatibilityScanner.hasMixedOrLegacyLineEndings(doubleCr),
        isTrue,
      );
      expect(
        crReport.issues
            .where(
              (i) =>
                  i.type == TextCompatibilityIssueType.legacyOrMixedLineEnding,
            )
            .map((i) => i.codePoint),
        ['CR+CRLF', 'CR+CRLF'],
      );
      final crFixed = TextCompatibilityScanner.applyFixes(
        doubleCr,
        crReport.issues,
      );
      expect(crFixed, 'Line 1\nLine 2\nLine 3');
      expect(TextCompatibilityScanner.scan(text: crFixed).hasIssues, isFalse);

      const invertedLfCr = 'Verse 1\n\rVerse 2\n\rVerse 3';
      final invReport = TextCompatibilityScanner.scan(text: invertedLfCr);
      expect(
        invReport.issues.map((i) => i.codePoint),
        ['LF+CR', 'LF+CR'],
      );
      final invFixed = TextCompatibilityScanner.applyFixes(
        invertedLfCr,
        invReport.issues,
      );
      expect(invFixed, 'Verse 1\nVerse 2\nVerse 3');
      expect(TextCompatibilityScanner.scan(text: invFixed).hasIssues, isFalse);

      // Intentional blank line (\n followed by \r\n) must be preserved, not collapsed.
      const intentionalBlank = 'Verse 1\n\r\nVerse 2\r\n';
      final blankReport = TextCompatibilityScanner.scan(text: intentionalBlank);
      final blankFixed = TextCompatibilityScanner.applyFixes(
        intentionalBlank,
        blankReport.issues,
      );
      expect(blankFixed, 'Verse 1\r\n\r\nVerse 2\r\n');
    });
  });
}
