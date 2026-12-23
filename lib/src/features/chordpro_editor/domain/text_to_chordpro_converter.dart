import 'dart:math' as math;

import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';

/// User-configurable toggles controlling which deterministic heuristics run
/// during plain-text to ChordPro conversion.
class TextToChordProOptions {
  const TextToChordProOptions({
    this.convertMetadataHeaders = true,
    this.convertChordDefinitions = true,
    this.wrapSections = true,
    this.wrapTablature = true,
    this.convertChords = true,
  });

  final bool convertMetadataHeaders;
  final bool convertChordDefinitions;
  final bool wrapSections;
  final bool wrapTablature;
  final bool convertChords;

  TextToChordProOptions copyWith({
    bool? convertMetadataHeaders,
    bool? convertChordDefinitions,
    bool? wrapSections,
    bool? wrapTablature,
    bool? convertChords,
  }) {
    return TextToChordProOptions(
      convertMetadataHeaders:
          convertMetadataHeaders ?? this.convertMetadataHeaders,
      convertChordDefinitions:
          convertChordDefinitions ?? this.convertChordDefinitions,
      wrapSections: wrapSections ?? this.wrapSections,
      wrapTablature: wrapTablature ?? this.wrapTablature,
      convertChords: convertChords ?? this.convertChords,
    );
  }
}

/// Detailed, inspectable result returned by [TextToChordProConverter.convert].
class TextToChordProConversionSummary {
  const TextToChordProConversionSummary({
    required this.document,
    required this.metadataHeadersConverted,
    required this.chordDefinitionsConverted,
    required this.sectionsWrapped,
    required this.tablatureBlocksWrapped,
    required this.gridBlocksWrapped,
    required this.chordLinesConverted,
    required this.ambiguousLines,
  });

  final ChordProDocument document;
  final List<String> metadataHeadersConverted;
  final List<String> chordDefinitionsConverted;
  final List<String> sectionsWrapped;
  final int tablatureBlocksWrapped;
  final int gridBlocksWrapped;
  final int chordLinesConverted;
  final List<int> ambiguousLines;

  bool get hasAnyDetectedChanges =>
      metadataHeadersConverted.isNotEmpty ||
      chordDefinitionsConverted.isNotEmpty ||
      sectionsWrapped.isNotEmpty ||
      tablatureBlocksWrapped > 0 ||
      gridBlocksWrapped > 0 ||
      chordLinesConverted > 0;
}

class _ParsedSectionHeading {
  const _ParsedSectionHeading({
    required this.kind,
    required this.label,
    required this.isDefaultLabel,
    this.isExplicitChorusRecall = false,
    this.inlineRemainder,
  });

  final String kind;
  final String label;
  final bool isDefaultLabel;
  final bool isExplicitChorusRecall;
  final String? inlineRemainder;
}

class _ParsedChordDefinition {
  const _ParsedChordDefinition({
    required this.chordName,
    required this.baseFret,
    required this.relativeFrets,
  });

  final String chordName;
  final int baseFret;
  final List<String> relativeFrets;

  String toDirective() =>
      '{define: $chordName base-fret $baseFret frets ${relativeFrets.join(' ')}}';
}

/// Deterministic, conservative plain-text to ChordPro 6.101 converter.
///
/// Detects first-line `Title - Artist` headers, colon and colon-less preamble
/// metadata (`Capo 2`, `Key of G`, etc.), plain-text chord voicing definitions
/// (with automatic `base-fret` normalization), standard song sections (`intro`,
/// `verse`, `pre-chorus`, `chorus` & chorus recall, `bridge`, `solo`/`break`/
/// `instrumental`/`interlude`, `outro`/`coda`/`tag`—including inline content
/// after colons or spaced dashes, qualifiers, and decorative banners), ASCII
/// tablature staves (preserving tuning header rows above tabs), structured
/// chord grids, bar-line and dash/slash chord progressions, and
/// chord-over-lyric lines.
abstract final class TextToChordProConverter {
  static const Set<String> _ambiguousInlineChords = <String>{'A', 'Am'};

  static final RegExp _directiveRegExp = RegExp(
    r'^\s*\{([A-Za-z_][\w-]*!?)(?:(?::\s*|\s+)(.*?))?\}\s*$',
  );

  static final RegExp _chordTokenRegExp = RegExp(
    r'^(?:N\.?C\.?|[A-G](?:#|b)?(?:(?:maj|min|dim|aug|sus|add|ad|m|M|\+|°|ø|o7|Δ)?(?:6/9|[245679]|11|13)?)*(?:(?:sus|add|ad)(?:[249]|11|13)|dim5|aug5|alt|no[35]|(?:[#b+-](?:5|9|11|13))|\([^)]+\))*(?:/[A-G](?:#|b)?)?)$',
  );

  static final RegExp _tokensRegExp = RegExp(r'\S+');

  static final RegExp _unicodeLetterRegExp = RegExp(r'\p{L}', unicode: true);

  static final RegExp _metadataHeaderRegExp = RegExp(
    r'^\s*(title|subtitle|artist|by|composer|music|lyricist|words|album|year|key|capo|tempo|bpm|time(?:\s+signature)?|tuning)\s*:\s*(.+?)\s*$',
    caseSensitive: false,
  );

  static final RegExp _colonlessCapoRegExp = RegExp(
    r'^\s*capo\s+(?:(?:on\s+|fret\s+)?)(\d+)(?:st|nd|rd|th)?(?:\s+fret)?\s*$',
    caseSensitive: false,
  );

  static final RegExp _colonlessKeyRegExp = RegExp(
    r'^\s*key(?:\s+of)?\s+([A-G](?:#|b|♯|♭)?(?:m|min|minor|maj|major)?)\s*$',
    caseSensitive: false,
  );

  static final RegExp _chordDefsHeadingRegExp = RegExp(
    r'^\s*(?:\[\s*)?chords?(?:\s+(?:used|definitions?))?(?:\s*\])?\s*:?\s*$',
    caseSensitive: false,
  );

  static final RegExp _chordDefSingleRegExp = RegExp(
    r'^([A-G](?:#|b)?[A-Za-z0-9#b+°ø/()-]{0,14}?)\s*(?:[:=]\s*|\(\s*|\s{2,})((?:[xXnN0-9]{4,7}|(?:[xXnN]|\d{1,2})(?:[\s-](?:[xXnN]|\d{1,2})){3,6}))\s*\)?$',
  );

  static final RegExp _tabLineRegExp = RegExp(
    r'^\s*(?:[A-Ga-g][#b]?\s*)?\|[-0-9hHpPbBsS/\\~^xX*()|.\s]{3,}\s*$',
  );

  static final RegExp _tuningNoteTokenRegExp = RegExp(r'^[A-Ga-g][#b]?$');

  static final RegExp _sectionDelimitedRegExp = RegExp(
    r'^(?:\[\s*([^\]\r\n]+?)\s*\]|\(\s*([^\)\r\n]+?)\s*\))\s*:?\s*(.*)$',
  );

  static final RegExp _sectionColonRegExp = RegExp(
    r'^([^:\r\n]+?)\s*:\s*(.*)$',
  );

  static final RegExp _sectionSpacedDashRegExp = RegExp(
    r'^([^\r\n]+?)\s+[-–—]\s+(.+)$',
  );

  static final RegExp _decorativeEdgesRegExp = RegExp(
    r'^[-=*_~•#]+\s*|\s*[-=*_~•#]+$',
  );

  static final RegExp _repeatSuffixRegExp = RegExp(
    r'(?:\b(?:x\s*\d+|\d+\s*x)\b|\brepeat\b)',
    caseSensitive: false,
  );

  static final RegExp _barRepeatTokenRegExp = RegExp(
    r'^(?:x\d+|\d+x|\(x\d+\)|\(\d+x\))$',
    caseSensitive: false,
  );

  static final RegExp _separatorChordSplitRegExp = RegExp(
    r'\s*(?:->|[-–—/|,;]+)\s*',
  );

  static TextToChordProConversionSummary convert(
    String source, {
    TextToChordProOptions options = const TextToChordProOptions(),
  }) {
    final doc = ChordProDocument(source);
    final ending = doc.lineEnding;
    final lines = doc.lines;
    final output = <String>[];

    final metadataConverted = <String>[];
    final chordDefsConverted = <String>[];
    final sectionsWrapped = <String>[];
    var tabBlocksWrapped = 0;
    var gridBlocksWrapped = 0;
    var chordLinesConverted = 0;
    final ambiguousLines = <int>[];

    String? openSectionKind;
    String? openSectionLabel;
    int? openSectionOutputIndex;
    var hasSeenChorus = false;
    var inHeaderPreamble = true;
    var hasSeenFirstContentLine = false;

    String? consumeEmptyOpenSectionLabel() {
      if (openSectionKind == null) return null;
      final startIdx = openSectionOutputIndex!;
      for (var i = startIdx + 1; i < output.length; i++) {
        if (output[i].trim().isNotEmpty) return null;
      }
      final label = openSectionLabel;
      output.removeRange(startIdx, output.length);
      if (sectionsWrapped.isNotEmpty && sectionsWrapped.last == label) {
        sectionsWrapped.removeLast();
      }
      openSectionKind = null;
      openSectionLabel = null;
      openSectionOutputIndex = null;
      return label;
    }

    void closeOpenSection() {
      if (openSectionKind == null) return;
      final trailingBlanks = <String>[];
      while (output.isNotEmpty && output.last.trim().isEmpty) {
        trailingBlanks.add(output.removeLast());
      }
      output.add('{end_of_$openSectionKind}');
      openSectionKind = null;
      openSectionLabel = null;
      openSectionOutputIndex = null;
      if (trailingBlanks.isNotEmpty) {
        output.addAll(trailingBlanks.reversed);
      }
    }

    bool processContentLine(
      String contentLine,
      int lineIndex, {
      required bool allowNextLineMerge,
    }) {
      if (!options.convertChords) {
        output.add(contentLine);
        return false;
      }

      // Preserve standard tuning header rows immediately above a tab block
      // (e.g. "E A D G B E" or "G C E A") rather than bracketing them as chords.
      if (_isTuningHeaderBeforeTab(lines, lineIndex)) {
        output.add(contentLine);
        return false;
      }

      final convertedBarLine = _tryConvertChordBarLine(contentLine);
      if (convertedBarLine != null) {
        output.add(convertedBarLine);
        chordLinesConverted++;
        return false;
      }

      final convertedSepLine = _tryConvertSeparatorChordLine(contentLine);
      if (convertedSepLine != null) {
        output.add(convertedSepLine);
        chordLinesConverted++;
        return false;
      }

      final tokens = _tokensRegExp.allMatches(contentLine).toList();
      final isChordLine = _isChordOnlyLine(tokens);

      if (isChordLine) {
        final hasNext = allowNextLineMerge && lineIndex + 1 < lines.length;
        final nextLine = hasNext ? lines[lineIndex + 1] : '';
        final nextTrimmed = nextLine.trim();
        final nextTokens = _tokensRegExp.allMatches(nextLine).toList();
        final nextIsChordLine = _isChordOnlyLine(nextTokens);
        final nextIsSpecial =
            nextTrimmed.startsWith('#') ||
            _directiveRegExp.hasMatch(nextLine) ||
            (options.wrapSections &&
                _tryParseSectionHeading(nextLine) != null) ||
            (options.convertChordDefinitions &&
                _tryParseChordDefinitionLine(nextLine) != null) ||
            (options.wrapTablature && _isTablatureLine(nextLine)) ||
            _isStructuredGridLine(nextLine) ||
            _tryConvertChordBarLine(nextLine) != null ||
            _tryConvertSeparatorChordLine(nextLine) != null;

        final canMergeAboveLyric =
            hasNext &&
            nextTrimmed.isNotEmpty &&
            !nextIsChordLine &&
            !nextIsSpecial &&
            !nextLine.contains('[') &&
            _visualColumn(contentLine, tokens.first.start) <=
                _visualColumn(nextLine, nextLine.length) + 4;

        if (canMergeAboveLyric) {
          var lyric = lines[lineIndex + 1];
          final trailingChords = <String>[];
          final lyricVisualLength = _visualColumn(lyric, lyric.length);
          final inBounds = <RegExpMatch>[];
          for (final token in tokens) {
            final col = _visualColumn(contentLine, token.start);
            if (col > lyricVisualLength) {
              trailingChords.add('[${token.group(0)}]');
            } else {
              inBounds.add(token);
            }
          }
          for (final token in inBounds.reversed) {
            final col = _visualColumn(contentLine, token.start);
            final offset = _charIndexForVisualColumn(lyric, col);
            lyric = lyric.replaceRange(offset, offset, '[${token.group(0)}]');
          }
          if (trailingChords.isNotEmpty) {
            final separator = lyric.isEmpty || lyric.endsWith(' ') ? '' : ' ';
            lyric = '$lyric$separator${trailingChords.join(' ')}';
          }
          output.add(lyric);
          chordLinesConverted++;
          return true;
        } else {
          final leadingSpaces = contentLine.substring(0, tokens.first.start);
          final chordList = tokens.map((m) => '[${m.group(0)}]').join(' ');
          output.add('$leadingSpaces$chordList');
          chordLinesConverted++;
          return false;
        }
      }

      final chordTokens = tokens
          .where((match) => isChordToken(match.group(0)!))
          .toList();
      final unambiguousChords = chordTokens
          .where((match) => !_ambiguousInlineChords.contains(match.group(0)))
          .length;

      if (!contentLine.contains('[') &&
          unambiguousChords >= 2 &&
          chordTokens.length < tokens.length) {
        var converted = contentLine;
        for (final token in chordTokens.reversed) {
          converted = converted.replaceRange(
            token.start,
            token.end,
            '[${token.group(0)}]',
          );
        }
        output.add(converted.replaceAll(RegExp(r'\] +'), ']'));
        chordLinesConverted++;
      } else {
        if (!contentLine.contains('[') && chordTokens.isNotEmpty) {
          ambiguousLines.add(lineIndex + 1);
        }
        output.add(contentLine);
      }
      return false;
    }

    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      final cleanedLine = _cleanForInspection(line);
      final trimmed = cleanedLine.trim();

      if (trimmed.isEmpty) {
        output.add(line);
        continue;
      }

      if (trimmed.startsWith('#') || _directiveRegExp.hasMatch(cleanedLine)) {
        output.add(line);
        continue;
      }

      // 1. Header metadata lines (colon and colon-less Capo/Key, before song body).
      if (inHeaderPreamble && options.convertMetadataHeaders) {
        final meta = _tryParseMetadataHeader(cleanedLine);
        if (meta != null) {
          hasSeenFirstContentLine = true;
          output.add(meta.directive);
          metadataConverted.add(meta.label);
          continue;
        }
      }

      // 1b. Standalone "Chords:" / "Chords Used:" heading directly above chord definitions.
      if (options.convertChordDefinitions &&
          _chordDefsHeadingRegExp.hasMatch(cleanedLine) &&
          _nextNonBlankIsChordDefinition(lines, index + 1)) {
        hasSeenFirstContentLine = true;
        closeOpenSection();
        output.add('# $trimmed');
        continue;
      }

      // 2. Plain-text chord voicing definitions (e.g. "G: 320003", "A: 577655").
      if (options.convertChordDefinitions) {
        final defs = _tryParseChordDefinitionLine(cleanedLine);
        if (defs != null && defs.isNotEmpty) {
          hasSeenFirstContentLine = true;
          closeOpenSection();
          for (final def in defs) {
            output.add(def.toDirective());
            chordDefsConverted.add(def.chordName);
          }
          continue;
        }
      }

      // 3. Contiguous ASCII tablature blocks (4–7 lines).
      if (options.wrapTablature) {
        final tabEnd = _detectTablatureBlockEnd(lines, index);
        if (tabEnd != null) {
          hasSeenFirstContentLine = true;
          inHeaderPreamble = false;
          final inheritedLabel = consumeEmptyOpenSectionLabel();
          closeOpenSection();
          output.add(
            inheritedLabel != null
                ? '{start_of_tab: $inheritedLabel}'
                : '{start_of_tab}',
          );
          for (var t = index; t <= tabEnd; t++) {
            output.add(lines[t]);
          }
          output.add('{end_of_tab}');
          tabBlocksWrapped++;
          index = tabEnd;
          continue;
        }
      }

      // 4. Section headings (Intro, Verse, Pre-Chorus, Chorus, Bridge, Solo/Break, Outro...).
      if (options.wrapSections) {
        final heading = _tryParseSectionHeading(cleanedLine);
        if (heading != null) {
          hasSeenFirstContentLine = true;
          inHeaderPreamble = false;
          closeOpenSection();
          final remainder = heading.inlineRemainder?.trim();
          final hasInlineBody = remainder != null && remainder.isNotEmpty;
          final hasBodyBelow =
              hasInlineBody || _hasSectionBodyBelow(lines, index + 1);
          final shouldEmitChorusRecall =
              heading.kind == 'chorus' &&
              !hasBodyBelow &&
              (hasSeenChorus || heading.isExplicitChorusRecall);
          if (shouldEmitChorusRecall) {
            final directive = heading.isDefaultLabel
                ? '{chorus}'
                : '{chorus: ${heading.label}}';
            output.add(directive);
            sectionsWrapped.add(heading.label);
          } else if (hasInlineBody &&
              options.convertChords &&
              _isStructuredGridLine(remainder)) {
            // Inline grid after a section heading (plus any contiguous grid rows below).
            output.add('{start_of_grid: ${heading.label}}');
            output.add(remainder);
            while (index + 1 < lines.length &&
                _isStructuredGridLine(lines[index + 1])) {
              output.add(lines[++index]);
            }
            output.add('{end_of_grid}');
            gridBlocksWrapped++;
          } else {
            final openDirective =
                heading.isDefaultLabel &&
                    (heading.kind == 'intro' || heading.kind == 'outro')
                ? '{start_of_${heading.kind}}'
                : '{start_of_${heading.kind}: ${heading.label}}';
            openSectionOutputIndex = output.length;
            output.add(openDirective);
            openSectionKind = heading.kind;
            openSectionLabel = heading.label;
            if (heading.kind == 'chorus') {
              hasSeenChorus = true;
            }
            sectionsWrapped.add(heading.label);
            if (hasInlineBody) {
              processContentLine(remainder, index, allowNextLineMerge: false);
            }
          }
          continue;
        }
      }

      // 4b. First non-empty line "Title - Artist" header (e.g. "I Feel The Earth Move - Carole King").
      if (!hasSeenFirstContentLine &&
          inHeaderPreamble &&
          options.convertMetadataHeaders &&
          !_isStructuredGridLine(cleanedLine) &&
          _tryConvertChordBarLine(cleanedLine) == null &&
          _tryConvertSeparatorChordLine(cleanedLine) == null &&
          !_isChordOnlyLine(_tokensRegExp.allMatches(cleanedLine).toList())) {
        final titleArtist = _tryParseFirstLineTitleArtist(cleanedLine);
        if (titleArtist != null) {
          hasSeenFirstContentLine = true;
          output.add('{title: ${titleArtist.title}}');
          output.add('{artist: ${titleArtist.artist}}');
          metadataConverted.add('Title');
          metadataConverted.add('Artist');
          continue;
        }
      }

      // Any non-header content ends the metadata preamble.
      hasSeenFirstContentLine = true;
      inHeaderPreamble = false;

      // 5. Structured chord grid blocks (e.g. "| G . D . | Em . C . |").
      if (options.convertChords && _isStructuredGridLine(cleanedLine)) {
        final gridEnd = _detectGridBlockEnd(lines, index);
        final inheritedLabel = consumeEmptyOpenSectionLabel();
        closeOpenSection();
        output.add(
          inheritedLabel != null
              ? '{start_of_grid: $inheritedLabel}'
              : '{start_of_grid}',
        );
        for (var g = index; g <= gridEnd; g++) {
          output.add(lines[g]);
        }
        output.add('{end_of_grid}');
        gridBlocksWrapped++;
        index = gridEnd;
        continue;
      }

      // 6. Chord bar lines, separator chord progressions, chord-over-lyric, and inline chords.
      final consumedNext = processContentLine(
        line,
        index,
        allowNextLineMerge: true,
      );
      if (consumedNext) {
        index++;
      }
    }

    closeOpenSection();

    return TextToChordProConversionSummary(
      document: ChordProDocument(output.join(ending)),
      metadataHeadersConverted: List<String>.unmodifiable(metadataConverted),
      chordDefinitionsConverted: List<String>.unmodifiable(chordDefsConverted),
      sectionsWrapped: List<String>.unmodifiable(sectionsWrapped),
      tablatureBlocksWrapped: tabBlocksWrapped,
      gridBlocksWrapped: gridBlocksWrapped,
      chordLinesConverted: chordLinesConverted,
      ambiguousLines: List<int>.unmodifiable(ambiguousLines),
    );
  }

  static String _cleanForInspection(String line) {
    var result = line;
    if (result.startsWith('\uFEFF')) {
      result = result.substring(1);
    }
    if (result.contains('\u00A0')) {
      result = result.replaceAll('\u00A0', ' ');
    }
    return result;
  }

  static bool isChordToken(String token) {
    if (token.isEmpty) return false;
    if (token.contains('|')) {
      final parts = token.split('|');
      return parts.length == 2 &&
          parts[0].isNotEmpty &&
          parts[1].isNotEmpty &&
          _chordTokenRegExp.hasMatch(parts[0]) &&
          _chordTokenRegExp.hasMatch(parts[1]);
    }
    return _chordTokenRegExp.hasMatch(token);
  }

  static bool _isTuningHeaderBeforeTab(List<String> lines, int lineIndex) {
    if (lineIndex + 1 >= lines.length || !_isTablatureLine(lines[lineIndex + 1])) {
      return false;
    }
    final tokens = _tokensRegExp
        .allMatches(_cleanForInspection(lines[lineIndex]).trim())
        .map((m) => m.group(0)!)
        .toList(growable: false);
    if (tokens.length < 4 || tokens.length > 7) return false;
    return tokens.every((t) => _tuningNoteTokenRegExp.hasMatch(t));
  }

  static bool _nextNonBlankIsChordDefinition(List<String> lines, int startIndex) {
    for (var i = startIndex; i < lines.length; i++) {
      final cleaned = _cleanForInspection(lines[i]);
      if (cleaned.trim().isEmpty) continue;
      final defs = _tryParseChordDefinitionLine(cleaned);
      return defs != null && defs.isNotEmpty;
    }
    return false;
  }

  static ({String title, String artist})? _tryParseFirstLineTitleArtist(
    String line,
  ) {
    final trimmed = line.trim();
    if (trimmed.contains('[') || trimmed.contains('{')) {
      return null;
    }
    // Split on the last spaced dash/en-dash/em-dash so titles containing
    // hyphens (e.g. "Rock-a-Bye Baby") or sub-dashes split cleanly.
    final matches = RegExp(r'\s+[-–—]\s+').allMatches(trimmed).toList();
    if (matches.isEmpty) return null;
    final split = matches.last;
    final title = trimmed.substring(0, split.start).trim();
    final artist = trimmed.substring(split.end).trim();
    if (title.length < 2 || artist.length < 2 || artist.length > 80) {
      return null;
    }
    // Guard against hyphenated lyric prose (artist names rarely exceed 6 words
    // or end with clause punctuation like ',' / ';' / '?').
    final artistWords = artist.split(RegExp(r'\s+'));
    if (artistWords.length > 6 || RegExp(r'[,;?]$').hasMatch(artist)) {
      return null;
    }
    if (!_unicodeLetterRegExp.hasMatch(title) ||
        !_unicodeLetterRegExp.hasMatch(artist)) {
      return null;
    }
    final titleTokens = _tokensRegExp.allMatches(title).toList();
    final artistTokens = _tokensRegExp.allMatches(artist).toList();
    if (_isChordOnlyLine(titleTokens) || _isChordOnlyLine(artistTokens)) {
      return null;
    }
    return (title: title, artist: artist);
  }

  static ({String directive, String label})? _tryParseMetadataHeader(
    String line,
  ) {
    final capoNoColon = _colonlessCapoRegExp.firstMatch(line);
    if (capoNoColon != null) {
      return (directive: '{capo: ${capoNoColon.group(1)!}}', label: 'Capo');
    }
    final keyNoColon = _colonlessKeyRegExp.firstMatch(line);
    if (keyNoColon != null) {
      final rawKey = keyNoColon
          .group(1)!
          .replaceAll('♯', '#')
          .replaceAll('♭', 'b');
      return (directive: '{key: $rawKey}', label: 'Key');
    }

    final match = _metadataHeaderRegExp.firstMatch(line);
    if (match == null) return null;
    final rawKey = match.group(1)!.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final value = match.group(2)!.trim();

    switch (rawKey) {
      case 'title':
        return (directive: '{title: $value}', label: 'Title');
      case 'subtitle':
        return (directive: '{subtitle: $value}', label: 'Subtitle');
      case 'artist':
      case 'by':
        return (directive: '{artist: $value}', label: 'Artist');
      case 'composer':
      case 'music':
        return (directive: '{composer: $value}', label: 'Composer');
      case 'lyricist':
      case 'words':
        return (directive: '{lyricist: $value}', label: 'Lyricist');
      case 'album':
        return (directive: '{album: $value}', label: 'Album');
      case 'year':
        return (directive: '{year: $value}', label: 'Year');
      case 'key':
        return (directive: '{key: $value}', label: 'Key');
      case 'capo':
        final digitMatch = RegExp(r'\d+').firstMatch(value);
        final capoValue = digitMatch?.group(0) ?? value;
        return (directive: '{capo: $capoValue}', label: 'Capo');
      case 'tempo':
      case 'bpm':
        final cleanedTempo = value.replaceFirst(
          RegExp(r'\s*bpm$', caseSensitive: false),
          '',
        );
        return (directive: '{tempo: $cleanedTempo}', label: 'Tempo');
      case 'time':
      case 'time signature':
        return (directive: '{time: $value}', label: 'Time');
      case 'tuning':
        return (directive: '{meta: tuning $value}', label: 'Tuning');
    }
    return null;
  }

  static List<_ParsedChordDefinition>? _tryParseChordDefinitionLine(
    String line,
  ) {
    final trimmed = line.trim();
    final single = _parseSingleChordDefinition(trimmed);
    if (single != null) {
      return <_ParsedChordDefinition>[single];
    }

    final chunks = trimmed
        .split(RegExp(r'\s{2,}|[,;]\s*'))
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList(growable: false);
    if (chunks.length < 2) return null;
    final parsed = <_ParsedChordDefinition>[];
    for (final chunk in chunks) {
      final def = _parseSingleChordDefinition(chunk);
      if (def == null) return null;
      parsed.add(def);
    }
    return parsed;
  }

  static _ParsedChordDefinition? _parseSingleChordDefinition(String candidate) {
    final match = _chordDefSingleRegExp.firstMatch(candidate);
    if (match == null) return null;
    final chordName = match.group(1)!.trim();
    if (!isChordToken(chordName)) return null;

    final rawVoicing = match.group(2)!.trim();
    final List<String> rawTokens =
        (!rawVoicing.contains(' ') && !rawVoicing.contains('-'))
        ? rawVoicing.split('')
        : rawVoicing
              .split(RegExp(r'[\s-]+'))
              .where((t) => t.isNotEmpty)
              .toList(growable: false);
    if (rawTokens.length < 4 || rawTokens.length > 7) return null;

    final parsedFrets = <int?>[];
    var digitCount = 0;
    for (final token in rawTokens) {
      final lower = token.toLowerCase();
      if (lower == 'x' || lower == 'n') {
        parsedFrets.add(null);
      } else {
        final fret = int.tryParse(lower);
        if (fret == null || fret < 0 || fret > 24) return null;
        parsedFrets.add(fret);
        digitCount++;
      }
    }
    if (digitCount == 0) return null;

    final positiveFrets = parsedFrets
        .whereType<int>()
        .where((f) => f > 0)
        .toList(growable: false);
    final hasOpen = parsedFrets.any((f) => f == 0);

    var baseFret = 1;
    if (positiveFrets.isNotEmpty) {
      final minFret = positiveFrets.reduce(math.min);
      final maxFret = positiveFrets.reduce(math.max);
      if (maxFret > 4 || (!hasOpen && minFret >= 2 && (maxFret - minFret) <= 4)) {
        baseFret = minFret;
      }
    }

    final relativeFrets = parsedFrets
        .map((fret) {
          if (fret == null) return 'x';
          if (fret == 0) return '0';
          return '${fret - baseFret + 1}';
        })
        .toList(growable: false);

    return _ParsedChordDefinition(
      chordName: chordName,
      baseFret: baseFret,
      relativeFrets: relativeFrets,
    );
  }

  static bool _isTablatureLine(String line) {
    final cleaned = _cleanForInspection(line);
    if (!_tabLineRegExp.hasMatch(cleaned)) return false;
    final pipeIndex = cleaned.indexOf('|');
    final body = cleaned.substring(pipeIndex + 1);
    var dashCount = 0;
    for (var i = 0; i < body.length; i++) {
      if (body.codeUnitAt(i) == 0x2D) dashCount++;
    }
    return dashCount >= 2;
  }

  static int? _detectTablatureBlockEnd(List<String> lines, int startIndex) {
    if (!_isTablatureLine(lines[startIndex])) return null;
    var end = startIndex;
    while (end + 1 < lines.length && _isTablatureLine(lines[end + 1])) {
      end++;
    }
    final count = end - startIndex + 1;
    if (count >= 4 && count <= 7) {
      return end;
    }
    return null;
  }

  static bool _isStructuredGridLine(String line) {
    final trimmed = _cleanForInspection(line).trim();
    if ('|'.allMatches(trimmed).length < 2) return false;
    final hasGridBeatMarker =
        trimmed.contains('.') ||
        trimmed.contains('%') ||
        RegExp(r'(?:^|\s)/(?:\s|$)').hasMatch(trimmed);
    if (!hasGridBeatMarker) return false;

    final withoutPipes = trimmed.replaceAll('|', ' ');
    final tokens = _tokensRegExp
        .allMatches(withoutPipes)
        .map((m) => m.group(0)!)
        .toList(growable: false);
    var hasChord = false;
    for (final token in tokens) {
      if (token == '.' ||
          token == '%' ||
          token == '/' ||
          token == ':' ||
          _barRepeatTokenRegExp.hasMatch(token)) {
        continue;
      }
      if (isChordToken(token)) {
        hasChord = true;
        continue;
      }
      return false;
    }
    return hasChord;
  }

  static int _detectGridBlockEnd(List<String> lines, int startIndex) {
    var end = startIndex;
    while (end + 1 < lines.length && _isStructuredGridLine(lines[end + 1])) {
      end++;
    }
    return end;
  }

  static String? _tryConvertChordBarLine(String line) {
    final cleaned = _cleanForInspection(line);
    final trimmed = cleaned.trim();
    if ('|'.allMatches(trimmed).length < 2) return null;

    final withoutPipes = trimmed.replaceAll('|', ' ');
    final tokens = _tokensRegExp
        .allMatches(withoutPipes)
        .map((m) => m.group(0)!)
        .toList(growable: false);

    final chords = <String>[];
    String? trailingRepeat;
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      if (i == tokens.length - 1 && _barRepeatTokenRegExp.hasMatch(token)) {
        trailingRepeat = token;
        continue;
      }
      if (!isChordToken(token)) return null;
      chords.add('[$token]');
    }
    if (chords.isEmpty) return null;
    final leadingIndent = cleaned.substring(0, cleaned.indexOf(trimmed[0]));
    final joined = chords.join('  ');
    return trailingRepeat == null
        ? '$leadingIndent$joined'
        : '$leadingIndent$joined  $trailingRepeat';
  }

  /// Converts dash/slash/arrow-separated chord progressions such as
  /// `G - D - Em - C` or `Am / F / C / G (x2)` into `[G]  [D]  [Em]  [C]`.
  static String? _tryConvertSeparatorChordLine(String line) {
    final cleaned = _cleanForInspection(line);
    final trimmed = cleaned.trim();
    if (trimmed.isEmpty || trimmed.contains('[')) return null;
    if (!RegExp(r'(?:\s[-–—/]\s|->|[,;])').hasMatch(trimmed)) return null;

    var working = trimmed;
    String? trailingRepeat;
    final repeatMatch = RegExp(
      r'\s+((?:x\d+|\d+x|\(x\d+\)|\(\d+x\)))$',
      caseSensitive: false,
    ).firstMatch(working);
    if (repeatMatch != null) {
      trailingRepeat = repeatMatch.group(1);
      working = working.substring(0, repeatMatch.start).trim();
    }

    final parts = working
        .split(_separatorChordSplitRegExp)
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
    if (parts.length < 2) return null;

    final chords = <String>[];
    var unambiguousCount = 0;
    for (final part in parts) {
      for (final token in part.split(RegExp(r'\s+'))) {
        if (!isChordToken(token)) return null;
        if (!_ambiguousInlineChords.contains(token)) unambiguousCount++;
        chords.add('[$token]');
      }
    }
    if (chords.length < 2 || unambiguousCount == 0) return null;

    final leadingIndent = cleaned.substring(0, cleaned.indexOf(trimmed[0]));
    final joined = chords.join('  ');
    return trailingRepeat == null
        ? '$leadingIndent$joined'
        : '$leadingIndent$joined  $trailingRepeat';
  }

  static bool _isChordOrProgressionText(String text) {
    if (_isStructuredGridLine(text)) return true;
    if (_tryConvertChordBarLine(text) != null) return true;
    if (_tryConvertSeparatorChordLine(text) != null) return true;
    return _isChordOnlyLine(_tokensRegExp.allMatches(text).toList());
  }

  static _ParsedSectionHeading? _tryParseSectionHeading(String line) {
    final trimmed = _cleanForInspection(line).trim();
    if (trimmed.isEmpty) return null;

    String? candidateHeading;
    String? inlineRemainder;
    var hadExplicitDelimiters = false;

    final delimitedMatch = _sectionDelimitedRegExp.firstMatch(trimmed);
    if (delimitedMatch != null) {
      candidateHeading =
          (delimitedMatch.group(1) ?? delimitedMatch.group(2))?.trim();
      final rest = delimitedMatch.group(3)?.trim() ?? '';
      if (rest.isNotEmpty) inlineRemainder = rest;
      hadExplicitDelimiters = true;
    } else {
      final colonMatch = _sectionColonRegExp.firstMatch(trimmed);
      if (colonMatch != null) {
        candidateHeading = colonMatch.group(1)!.trim();
        final rest = colonMatch.group(2)!.trim();
        if (rest.isNotEmpty) inlineRemainder = rest;
        hadExplicitDelimiters = true;
      } else {
        final stripped = trimmed.replaceAll(_decorativeEdgesRegExp, '').trim();
        if (stripped != trimmed && stripped.isNotEmpty) {
          candidateHeading = stripped;
          hadExplicitDelimiters = true;
        } else {
          // Support spaced-dash inline progression headings (e.g. "Intro - G D Em C")
          // only when the right-hand side is clearly chords or a grid/bar progression.
          final dashMatch = _sectionSpacedDashRegExp.firstMatch(trimmed);
          if (dashMatch != null &&
              _isChordOrProgressionText(dashMatch.group(2)!.trim())) {
            candidateHeading = dashMatch.group(1)!.trim();
            inlineRemainder = dashMatch.group(2)!.trim();
            hadExplicitDelimiters = true;
          } else {
            candidateHeading = trimmed;
          }
        }
      }
    }

    if (candidateHeading == null || candidateHeading.isEmpty) return null;
    final cleanLabel = candidateHeading
        .replaceAll(_decorativeEdgesRegExp, '')
        .trim();
    if (cleanLabel.isEmpty) return null;

    final normalizedFull = cleanLabel
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final effectiveBase = hadExplicitDelimiters
        ? normalizedFull
              .replaceFirst(RegExp(r'\s*\([^)]*\)\s*$'), '')
              .replaceFirst(RegExp(r'\s+[-–—]\s+[^0-9].*$'), '')
              .trim()
        : normalizedFull;

    // 1. Explicit repeat chorus markers (e.g. "Repeat Chorus", "Chorus x2").
    if (RegExp(
      r'^(?:repeat\s+)?(?:chorus|refrain)(?:\s*(?:\(?x\s*\d+\)?|\(?\d+\s*x\)?|\(repeat\)))?$',
      caseSensitive: false,
    ).hasMatch(normalizedFull)) {
      final hasRepeat = _repeatSuffixRegExp.hasMatch(normalizedFull);
      final isDefault = normalizedFull == 'chorus';
      return _ParsedSectionHeading(
        kind: 'chorus',
        label: cleanLabel,
        isDefaultLabel: isDefault,
        isExplicitChorusRecall: hasRepeat,
        inlineRemainder: inlineRemainder,
      );
    }

    // 2. Intro / Introduction / Opening
    if (RegExp(
      r'^(?:intro|introduction|opening)(?:[\s#-]*[0-9a-zA-Z]+)?$',
    ).hasMatch(effectiveBase)) {
      return _ParsedSectionHeading(
        kind: 'intro',
        label: cleanLabel,
        isDefaultLabel:
            normalizedFull == 'intro' || normalizedFull == 'introduction',
        inlineRemainder: inlineRemainder,
      );
    }

    // 3. Verse (and delimited shorthand V1 / V2)
    if (RegExp(r'^verse(?:[\s#-]*[0-9a-zA-Z]+)?$').hasMatch(effectiveBase) ||
        (hadExplicitDelimiters && RegExp(r'^v\d+$').hasMatch(effectiveBase))) {
      return _ParsedSectionHeading(
        kind: 'verse',
        label: cleanLabel,
        isDefaultLabel: normalizedFull == 'verse',
        inlineRemainder: inlineRemainder,
      );
    }

    // 4. Pre-Chorus / Post-Chorus / Lift / Build
    if (RegExp(
      r'^(?:pre[-\s]?chorus|post[-\s]?chorus|lift|build(?:[-\s]?up)?)(?:[\s#-]*[0-9a-zA-Z]+)?$',
    ).hasMatch(effectiveBase)) {
      return _ParsedSectionHeading(
        kind: 'part',
        label: cleanLabel,
        isDefaultLabel: false,
        inlineRemainder: inlineRemainder,
      );
    }

    // 5. Chorus / Refrain / Hook
    if (RegExp(
          r'^(?:chorus|refrain|hook)(?:[\s#-]*[0-9a-zA-Z]+)?$',
        ).hasMatch(effectiveBase) ||
        (hadExplicitDelimiters &&
            RegExp(r'^(?:chorus|refrain)\b').hasMatch(effectiveBase))) {
      return _ParsedSectionHeading(
        kind: 'chorus',
        label: cleanLabel,
        isDefaultLabel: normalizedFull == 'chorus',
        isExplicitChorusRecall: _repeatSuffixRegExp.hasMatch(normalizedFull),
        inlineRemainder: inlineRemainder,
      );
    }

    // 6. Bridge / Middle 8 / B-Section
    if (RegExp(
      r'^(?:bridge|middle[-\s]*(?:8|eight)|b[-\s]?section)(?:[\s#-]*[0-9a-zA-Z]+)?$',
    ).hasMatch(effectiveBase)) {
      return _ParsedSectionHeading(
        kind: 'bridge',
        label: cleanLabel,
        isDefaultLabel: normalizedFull == 'bridge',
        inlineRemainder: inlineRemainder,
      );
    }

    // 7. Instrumental / Solo / Break / Interlude / Turnaround / Riff / Breakdown / Vamp
    if (RegExp(
      r'^(?:instrumental(?:\s+(?:break|interlude|solo))?|inst\.?|interlude|turnaround|breakdown|vamp|(?:main\s+)?riff|(?:(?:guitar|lead|acoustic|electric|piano|keyboard|bass|sax|organ|drum|ukulele|mandolin|banjo|violin|fiddle|harmonica)\s+)?(?:solo|break))(?:[\s#-]*[0-9a-zA-Z]+)?$',
    ).hasMatch(effectiveBase)) {
      return _ParsedSectionHeading(
        kind: 'part',
        label: cleanLabel,
        isDefaultLabel: false,
        inlineRemainder: inlineRemainder,
      );
    }

    // 8. Outro / Ending / Coda / Tag / Fade Out / Finale
    if (RegExp(
      r'^(?:outro|ending|coda|tag|fade(?:\s*out)?|finale)(?:[\s#-]*[0-9a-zA-Z]+)?$',
    ).hasMatch(effectiveBase)) {
      return _ParsedSectionHeading(
        kind: 'outro',
        label: cleanLabel,
        isDefaultLabel: normalizedFull == 'outro',
        inlineRemainder: inlineRemainder,
      );
    }

    return null;
  }

  static bool _hasSectionBodyBelow(List<String> lines, int startIndex) {
    for (var i = startIndex; i < lines.length; i++) {
      final cleaned = _cleanForInspection(lines[i]);
      final trimmed = cleaned.trim();
      if (trimmed.isEmpty) continue;
      if (_directiveRegExp.hasMatch(cleaned)) return false;
      if (_tryParseSectionHeading(cleaned) != null) return false;
      return true;
    }
    return false;
  }

  static bool _isChordOnlyLine(List<RegExpMatch> tokens) {
    if (tokens.isEmpty) return false;
    if (!tokens.every((match) => isChordToken(match.group(0)!))) {
      return false;
    }
    if (tokens.length == 1 &&
        _ambiguousInlineChords.contains(tokens.first.group(0))) {
      return false;
    }
    return true;
  }

  static int _visualColumn(String line, int charIndex) {
    var col = 0;
    for (var i = 0; i < charIndex && i < line.length; i++) {
      col += line[i] == '\t' ? 4 : 1;
    }
    return col;
  }

  static int _charIndexForVisualColumn(String line, int targetColumn) {
    var col = 0;
    for (var i = 0; i < line.length; i++) {
      if (col >= targetColumn) return i;
      col += line[i] == '\t' ? 4 : 1;
    }
    return line.length;
  }
}
