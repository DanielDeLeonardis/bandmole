import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';

/// Parsed representation of a ChordPro `{key: ...}` value.
class ChordProKeySpec {
  const ChordProKeySpec({
    required this.root,
    required this.pitchClass,
    required this.isMinor,
    required this.preferFlats,
  });

  final String root;
  final int pitchClass;
  final bool isMinor;
  final bool preferFlats;

  /// Canonical ChordPro key string, e.g. `Bb`, `G`, `F#m`, `Am`.
  String get canonicalName => isMinor ? '${root}m' : root;

  /// Shortest signed semitone distance from `this` key to [target] in `-5..+6`.
  int signedSemitonesTo(ChordProKeySpec target) {
    final diff = (target.pitchClass - pitchClass) % 12;
    final positive = diff < 0 ? diff + 12 : diff;
    return positive > 6 ? positive - 12 : positive;
  }

  static const List<String> majorKeyOptions = <String>[
    'C',
    'C#',
    'Db',
    'D',
    'Eb',
    'E',
    'F',
    'F#',
    'Gb',
    'G',
    'Ab',
    'A',
    'Bb',
    'B',
    'Cb',
  ];

  static const List<String> minorKeyOptions = <String>[
    'Cm',
    'C#m',
    'Dm',
    'D#m',
    'Ebm',
    'Em',
    'Fm',
    'F#m',
    'Gm',
    'G#m',
    'Abm',
    'Am',
    'Bbm',
    'Bm',
  ];

  static const Map<String, int> _pitchClasses = <String, int>{
    'C': 0,
    'B#': 0,
    'C#': 1,
    'Db': 1,
    'D': 2,
    'D#': 3,
    'Eb': 3,
    'E': 4,
    'Fb': 4,
    'F': 5,
    'E#': 5,
    'F#': 6,
    'Gb': 6,
    'G': 7,
    'G#': 8,
    'Ab': 8,
    'A': 9,
    'A#': 10,
    'Bb': 10,
    'B': 11,
    'Cb': 11,
  };

  static const Set<String> _majorFlatKeys = <String>{
    'F',
    'Bb',
    'Eb',
    'Ab',
    'Db',
    'Gb',
    'Cb',
  };

  static const Set<String> _minorFlatKeys = <String>{
    'Dm',
    'Gm',
    'Cm',
    'Fm',
    'Bbm',
    'Ebm',
    'Abm',
  };

  static final RegExp _keyPattern = RegExp(
    r'^\s*([A-Ga-g])([#b♯♭]?)(?:\s*(m|min|minor|maj|major))?\s*$',
    caseSensitive: false,
  );

  /// Parses [raw] (e.g. `Bb`, `F#m`, `A minor`, `Eb major`, `B♭`) into a
  /// [ChordProKeySpec], or returns `null` if [raw] is empty or not a valid key.
  static ChordProKeySpec? tryParse(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final match = _keyPattern.firstMatch(trimmed);
    if (match == null) return null;

    final letter = match.group(1)!.toUpperCase();
    final rawAcc = match.group(2) ?? '';
    final accidental = switch (rawAcc) {
      '#' || '♯' => '#',
      'b' || '♭' => 'b',
      _ => '',
    };
    final root = '$letter$accidental';
    final pitchClass = _pitchClasses[root];
    if (pitchClass == null) return null;

    final quality = (match.group(3) ?? '').toLowerCase();
    final isMinor =
        quality == 'm' || quality == 'min' || quality == 'minor';
    final canonical = isMinor ? '${root}m' : root;
    final preferFlats = isMinor
        ? _minorFlatKeys.contains(canonical) || accidental == 'b'
        : _majorFlatKeys.contains(canonical) || accidental == 'b';

    return ChordProKeySpec(
      root: root,
      pitchClass: pitchClass,
      isMinor: isMinor,
      preferFlats: preferFlats,
    );
  }
}

/// Result of transposing a ChordPro document (or active `{new_song}` slice)
/// to a target key.
class ChordProKeyTransposeResult {
  const ChordProKeyTransposeResult({
    required this.document,
    required this.fromKey,
    required this.toKey,
    required this.semitones,
    required this.transposedChordCount,
    required this.transposedDefineCount,
  });

  final ChordProDocument document;
  final String fromKey;
  final String toKey;
  final int semitones;
  final int transposedChordCount;
  final int transposedDefineCount;
}

/// Permanently changes a ChordPro song's `{key}` directive and transposes all
/// inline chords and `{define}`/`{chord}` directives within the active song
/// slice while preserving comments, unknown directives, tablature/delegated
/// blocks, whitespace, and original line endings.
class ChordProKeyTransposer {
  const ChordProKeyTransposer._();

  static final RegExp _directiveLine = RegExp(
    r'^(\s*\{)([A-Za-z_][\w-]*!?)(?:(:?\s*)(.*?))?(\}\s*)$',
  );
  static final RegExp _metaKeyValue = RegExp(
    r'^(key)(:\s*|\s+)(.+)$',
    caseSensitive: false,
  );
  static final RegExp _inlineChordToken = RegExp(r'\[([^\]]+)\]');

  static const Set<String> _tabStartNames = <String>{'start_of_tab', 'sot'};
  static const Set<String> _tabEndNames = <String>{'end_of_tab', 'eot'};

  /// Transposes [document] (scoped to the `{new_song}` slice containing
  /// [cursorOffset], if any) from its current `{key}` directive to [targetKey].
  ///
  /// Throws [ArgumentError] if the active song slice does not declare a valid
  /// `{key}` directive or if [targetKey] is not a valid key.
  static ChordProKeyTransposeResult transposeToKey(
    ChordProDocument document, {
    required String targetKey,
    int? cursorOffset,
  }) {
    final targetSpec = ChordProKeySpec.tryParse(targetKey);
    if (targetSpec == null) {
      throw ArgumentError.value(targetKey, 'targetKey', 'Invalid target key.');
    }

    final rawSourceKey = cursorOffset != null
        ? document.keyForOffset(cursorOffset)
        : document.key;
    final sourceSpec = ChordProKeySpec.tryParse(rawSourceKey);
    if (sourceSpec == null) {
      throw StateError(
        'Cannot change key without a valid {key: ...} directive.',
      );
    }

    final semitones = sourceSpec.signedSemitonesTo(targetSpec);
    final preferFlats = targetSpec.preferFlats;
    final sliceBounds = _activeSliceBounds(document, cursorOffset);

    final lines = document.lines;
    final updatedLines = List<String>.from(lines);
    var transposedChordCount = 0;
    var transposedDefineCount = 0;

    String? delegatedEnd;
    var insideTab = false;

    for (var i = sliceBounds.startLine; i <= sliceBounds.endLine; i++) {
      final rawLine = lines[i];
      final hasLeadingBom = i == 0 && rawLine.startsWith('\uFEFF');
      final bomPrefix = hasLeadingBom ? '\uFEFF' : '';
      final line = hasLeadingBom ? rawLine.substring(1) : rawLine;
      final trimmed = line.trim();

      if (trimmed.startsWith('#')) {
        continue;
      }

      final dirMatch = _directiveLine.firstMatch(line);
      if (delegatedEnd != null) {
        if (dirMatch != null) {
          final base = _stripSelector(dirMatch.group(2)!.toLowerCase());
          if (base == delegatedEnd) {
            delegatedEnd = null;
          }
        }
        continue;
      }

      if (insideTab) {
        if (dirMatch != null) {
          final base = _stripSelector(dirMatch.group(2)!.toLowerCase());
          if (_tabEndNames.contains(base)) {
            insideTab = false;
          }
        }
        continue;
      }

      if (dirMatch != null) {
        final open = dirMatch.group(1)!;
        final rawName = dirMatch.group(2)!;
        final sep = dirMatch.group(3) ?? '';
        final rawValue = dirMatch.group(4) ?? '';
        final close = dirMatch.group(5)!;
        final base = _stripSelector(rawName.toLowerCase());

        final maybeDelegatedEnd = _delegatedEndFor(base);
        if (maybeDelegatedEnd != null) {
          delegatedEnd = maybeDelegatedEnd;
          continue;
        }
        if (_tabStartNames.contains(base)) {
          insideTab = true;
          continue;
        }

        if (base == 'key') {
          final effectiveSep = sep.isEmpty ? ': ' : sep;
          final trimmedVal = rawValue.trim();
          final trailingSpaces = rawValue.substring(
            rawValue.lastIndexOf(trimmedVal) + trimmedVal.length,
          );
          updatedLines[i] =
              '$bomPrefix$open$rawName$effectiveSep${targetSpec.canonicalName}$trailingSpaces$close';
          continue;
        }

        if (base == 'meta') {
          final metaMatch = _metaKeyValue.firstMatch(rawValue.trim());
          if (metaMatch != null) {
            final keyWord = metaMatch.group(1)!;
            final metaSep = metaMatch.group(2)!;
            final effectiveSep = sep.isEmpty ? ': ' : sep;
            updatedLines[i] =
                '$bomPrefix$open$rawName$effectiveSep$keyWord$metaSep${targetSpec.canonicalName}$close';
            continue;
          }
        }

        if (base == 'define' || base == 'chord') {
          final trimmedVal = rawValue.trim();
          if (trimmedVal.isNotEmpty) {
            final rewritten = SongFormatter.transposeChordDirectiveValue(
              trimmedVal,
              semitones,
              preferFlats: preferFlats,
            );
            final effectiveSep = sep.isEmpty ? ': ' : sep;
            updatedLines[i] = '$bomPrefix$open$rawName$effectiveSep$rewritten$close';
            transposedDefineCount++;
          }
          continue;
        }

        continue;
      }

      // Non-directive line: transpose inline `[Chord]` tokens while preserving
      // ChordPro `[*annotation]` markers and surrounding lyrics verbatim.
      if (!line.contains('[')) continue;
      final rewrittenLine = line.replaceAllMapped(_inlineChordToken, (match) {
        final rawInner = match.group(1)!;
        final trimmedInner = rawInner.trim();
        if (trimmedInner.isEmpty || trimmedInner.startsWith('*')) {
          return match.group(0)!;
        }
        final leadingWsLen = rawInner.length - rawInner.trimLeft().length;
        final trailingWsLen = rawInner.length - rawInner.trimRight().length;
        final leadingWs = rawInner.substring(0, leadingWsLen);
        final trailingWs = trailingWsLen > 0
            ? rawInner.substring(rawInner.length - trailingWsLen)
            : '';
        final transposed = SongFormatter.transposeChord(
          trimmedInner,
          semitones,
          preferFlats: preferFlats,
        );
        if (transposed != trimmedInner || semitones != 0) {
          transposedChordCount++;
        }
        return '[$leadingWs$transposed$trailingWs]';
      });
      updatedLines[i] = '$bomPrefix$rewrittenLine';
    }

    final rebuilt = updatedLines.join(document.lineEnding);
    return ChordProKeyTransposeResult(
      document: ChordProDocument(rebuilt),
      fromKey: sourceSpec.canonicalName,
      toKey: targetSpec.canonicalName,
      semitones: semitones,
      transposedChordCount: transposedChordCount,
      transposedDefineCount: transposedDefineCount,
    );
  }

  static ({int startLine, int endLine}) _activeSliceBounds(
    ChordProDocument document,
    int? cursorOffset,
  ) {
    final slices = document.songSlices;
    if (slices.length <= 1) {
      return (startLine: 0, endLine: document.lines.length - 1);
    }
    final line = cursorOffset == null ? 0 : document.lineForOffset(cursorOffset);
    for (final slice in slices) {
      if (line >= slice.startLine && line <= slice.endLine) {
        return (startLine: slice.startLine, endLine: slice.endLine);
      }
    }
    return (startLine: slices.first.startLine, endLine: slices.first.endLine);
  }

  static String? _delegatedEndFor(String base) {
    switch (base) {
      case 'start_of_abc':
        return 'end_of_abc';
      case 'start_of_ly':
        return 'end_of_ly';
      case 'start_of_svg':
        return 'end_of_svg';
      default:
        return null;
    }
  }

  static String _stripSelector(String directiveName) {
    final trimmed = directiveName.endsWith('!')
        ? directiveName.substring(0, directiveName.length - 1)
        : directiveName;
    final dashIndex = trimmed.indexOf('-');
    if (dashIndex <= 0) return trimmed;
    final prefix = trimmed.substring(0, dashIndex);
    if (ChordProDocument.supportedDirectives.contains(prefix) ||
        ChordProDocument.builtInDirectiveAliases.contains(prefix)) {
      return prefix;
    }
    return trimmed;
  }
}
