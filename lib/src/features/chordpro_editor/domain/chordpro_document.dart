import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_directive_catalog.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_key_transposer.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/text_to_chordpro_converter.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';

class ChordProSongSlice {
  const ChordProSongSlice({
    required this.index,
    required this.title,
    required this.startLine,
    required this.endLine,
  });

  final int index;
  final String title;
  final int startLine;
  final int endLine;
}

class ChordProEntry {
  const ChordProEntry(this.name, this.value, this.line);

  final String name;
  final String? value;
  final int line;

  String get normalizedName => name.toLowerCase();
}

class ChordProSectionRange {
  const ChordProSectionRange(
    this.label,
    this.start,
    this.end, {
    this.isClosed = true,
    this.songIndex = 0,
  });

  final String label;
  final int start;
  final int end;
  final bool isClosed;
  final int songIndex;
}

class ChordProInsertTemplate {
  const ChordProInsertTemplate(
    this.text, {
    int? cursorOffset,
    this.directiveName,
  }) : cursorOffset = cursorOffset ?? text.length;

  final String text;
  final int cursorOffset;
  final String? directiveName;
}

class ChordProConversionResult {
  const ChordProConversionResult({
    required this.document,
    this.ambiguousLines = const <int>[],
    this.summary,
  });

  final ChordProDocument document;
  final List<int> ambiguousLines;
  final TextToChordProConversionSummary? summary;
}

class ChordProDocument {
  ChordProDocument(this.text);

  static Set<String> get supportedDirectives =>
      ChordProDirectiveCatalog.canonicalNames;

  static Set<String> get builtInDirectiveAliases =>
      ChordProDirectiveCatalog.allAliases;

  static final RegExp _lineBreak = RegExp(r'\r+\n|\r|\n');
  static final RegExp _directive = RegExp(
    r'^\s*\{([A-Za-z_][\w-]*!?)(?:(?::\s*|\s+)(.*?))?\}\s*$',
  );
  static final RegExp _inlineChordAnnotation = RegExp(r'\[([^\]]+)\]');
  static final RegExp _labelAttribute = RegExp(
    "label\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|(\\S+))",
    caseSensitive: false,
  );
  static final RegExp _customDirectiveNamePattern = RegExp(
    r'^[a-z][a-z0-9_-]*$',
  );

  final String text;

  String get lineEnding => text.contains('\r\n')
      ? '\r\n'
      : text.contains('\r')
      ? '\r'
      : '\n';

  List<String> get lines => text.split(_lineBreak);

  List<int> get lineStartOffsets {
    final offsets = <int>[0];
    for (final match in _lineBreak.allMatches(text)) {
      offsets.add(match.end);
    }
    return offsets;
  }

  int offsetForLine(int lineIndex) {
    final offsets = lineStartOffsets;
    if (lineIndex <= 0) return 0;
    if (lineIndex >= offsets.length) return text.length;
    return offsets[lineIndex];
  }

  int lineForOffset(int offset) {
    final clamped = offset.clamp(0, text.length);
    final offsets = lineStartOffsets;
    var line = 0;
    for (var i = 0; i < offsets.length; i++) {
      if (offsets[i] <= clamped) {
        line = i;
      } else {
        break;
      }
    }
    return line;
  }

  static String? _delegatedEndDirectiveFor(String baseName) {
    switch (baseName) {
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

  String withLineEnding(String ending) => text.replaceAll(_lineBreak, ending);

  static String normalizeDirectiveName(String raw) {
    return raw.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  static bool isValidCustomDirectiveName(String raw) {
    final normalized = normalizeDirectiveName(raw);
    return _customDirectiveNamePattern.hasMatch(normalized);
  }

  static bool isBuiltInDirective(String raw) {
    final normalized = normalizeDirectiveName(raw);
    return ChordProDirectiveCatalog.isBuiltIn(normalized);
  }

  static ChordProInsertTemplate directiveTemplate(
    String name, {
    String lineEnding = '\n',
  }) {
    final spec = ChordProDirectiveCatalog.lookup(name);
    if (spec != null) {
      return spec.insertTemplate(lineEnding: lineEnding);
    }
    final prefix = '{$name: ';
    return ChordProInsertTemplate('$prefix}', cursorOffset: prefix.length);
  }

  List<ChordProEntry> get directives {
    final result = <ChordProEntry>[];
    final source = lines;
    String? delegatedEnd;
    for (var index = 0; index < source.length; index++) {
      final match = _directive.firstMatch(source[index]);
      if (match == null) continue;
      final base = _stripSelector(match.group(1)!.toLowerCase());
      if (delegatedEnd != null) {
        if (base == delegatedEnd) {
          result.add(ChordProEntry(match.group(1)!, match.group(2), index));
          delegatedEnd = null;
        }
        continue;
      }
      result.add(ChordProEntry(match.group(1)!, match.group(2), index));
      delegatedEnd = _delegatedEndDirectiveFor(base);
    }
    return result;
  }

  static String? _extractKeyFromEntry(ChordProEntry entry) {
    final name = _stripSelector(entry.normalizedName);
    if (name == 'key') {
      final value = entry.value?.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    if (name == 'meta') {
      final raw = entry.value?.trim() ?? '';
      final metaMatch = RegExp(
        r'^key(?::\s*|\s+)(.+)$',
        caseSensitive: false,
      ).firstMatch(raw);
      if (metaMatch != null) {
        final value = metaMatch.group(1)!.trim();
        if (value.isNotEmpty) return value;
      }
    }
    return null;
  }

  String? get key {
    for (final entry in directives) {
      final extracted = _extractKeyFromEntry(entry);
      if (extracted != null) return extracted;
    }
    return null;
  }

  String? keyForOffset(int offset) {
    final slices = songSlices;
    if (slices.length <= 1) return key;
    final line = lineForOffset(offset);
    ChordProSongSlice? activeSlice;
    for (final slice in slices) {
      if (line >= slice.startLine && line <= slice.endLine) {
        activeSlice = slice;
        break;
      }
    }
    if (activeSlice != null) {
      for (final entry in directives) {
        if (entry.line < activeSlice.startLine ||
            entry.line > activeSlice.endLine) {
          continue;
        }
        final extracted = _extractKeyFromEntry(entry);
        if (extracted != null) return extracted;
      }
      return null;
    }
    return key;
  }

  /// Parses the `{key}` directive for the song slice containing [offset]
  /// (or the single song's `{key}`), returning `null` if absent or invalid.
  ChordProKeySpec? parsedKeyForOffset(int offset) =>
      ChordProKeySpec.tryParse(keyForOffset(offset));

  /// Rewrites `{key}` and transposes all inline chords and `{define}`/`{chord}`
  /// directives in the active song slice to [targetKey].
  ChordProKeyTransposeResult transposeToKey({
    required String targetKey,
    int? cursorOffset,
  }) => ChordProKeyTransposer.transposeToKey(
    this,
    targetKey: targetKey,
    cursorOffset: cursorOffset,
  );

  List<String> get usedChords {
    final seen = <String>{};
    final result = <String>[];
    String? delegatedEnd;
    for (final line in lines) {
      final dirMatch = _directive.firstMatch(line);
      if (dirMatch != null) {
        final base = _stripSelector(dirMatch.group(1)!.toLowerCase());
        if (delegatedEnd != null) {
          if (base == delegatedEnd) {
            delegatedEnd = null;
          }
          continue;
        }
        delegatedEnd = _delegatedEndDirectiveFor(base);
        continue;
      }
      if (delegatedEnd != null) continue;
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('#')) continue;
      for (final match in _inlineChordAnnotation.allMatches(line)) {
        final chord = match.group(1)?.trim();
        if (chord != null && chord.isNotEmpty && seen.add(chord)) {
          result.add(chord);
        }
      }
    }
    return result;
  }

  List<ChordProSongSlice> get songSlices {
    final source = lines;
    final splitLines = <int>[0];
    String? delegatedEnd;
    for (var i = 0; i < source.length; i++) {
      final match = _directive.firstMatch(source[i]);
      if (match == null) continue;
      final base = _stripSelector(match.group(1)!.toLowerCase());
      if (delegatedEnd != null) {
        if (base == delegatedEnd) {
          delegatedEnd = null;
        }
        continue;
      }
      delegatedEnd = _delegatedEndDirectiveFor(base);
      if ((base == 'new_song' || base == 'ns') && i > 0) {
        splitLines.add(i);
      }
    }
    final slices = <ChordProSongSlice>[];
    for (var s = 0; s < splitLines.length; s++) {
      final start = splitLines[s];
      final end = (s + 1 < splitLines.length)
          ? splitLines[s + 1] - 1
          : source.length - 1;
      String? title;
      for (var lineIdx = start; lineIdx <= end; lineIdx++) {
        final match = _directive.firstMatch(source[lineIdx]);
        if (match == null) continue;
        final base = _stripSelector(match.group(1)!.toLowerCase());
        if (base == 'title' || base == 't') {
          final v = match.group(2)?.trim();
          if (v != null && v.isNotEmpty) {
            title = v;
            break;
          }
        }
      }
      slices.add(
        ChordProSongSlice(
          index: s,
          title: title ?? 'Song ${s + 1}',
          startLine: start,
          endLine: end,
        ),
      );
    }
    return slices;
  }

  List<ChordProSectionRange> get sections {
    const startAliases = <String, String>{
      'sov': 'verse',
      'soc': 'chorus',
      'sob': 'bridge',
      'sot': 'tab',
      'sog': 'grid',
      'sop': 'part',
    };
    const endAliases = <String, String>{
      'eov': 'verse',
      'eoc': 'chorus',
      'eob': 'bridge',
      'eot': 'tab',
      'eog': 'grid',
      'eop': 'part',
    };

    String? startKindOf(String? rawName) {
      if (rawName == null) return null;
      final base = _stripSelector(rawName.toLowerCase());
      if (base.startsWith('start_of_')) {
        return base.substring('start_of_'.length);
      }
      return startAliases[base];
    }

    String? endKindOf(String? rawName) {
      if (rawName == null) return null;
      final base = _stripSelector(rawName.toLowerCase());
      if (base.startsWith('end_of_')) {
        return base.substring('end_of_'.length);
      }
      return endAliases[base];
    }

    const delegatedKinds = <String>{'abc', 'ly', 'svg'};
    final slices = songSlices;
    int songIndexForLine(int line) {
      for (final slice in slices) {
        if (line >= slice.startLine && line <= slice.endLine) {
          return slice.index;
        }
      }
      return 0;
    }

    final result = <ChordProSectionRange>[];
    final source = lines;
    for (var index = 0; index < source.length; index++) {
      final match = _directive.firstMatch(source[index]);
      final kind = startKindOf(match?.group(1));
      if (kind == null) continue;

      final isDelegated = delegatedKinds.contains(kind);
      final currentSongIndex = songIndexForLine(index);
      int? closedAt;
      int? nextStartAt;
      for (var end = index + 1; end < source.length; end++) {
        final nextMatch = _directive.firstMatch(source[end]);
        final nextName = nextMatch?.group(1);
        if (endKindOf(nextName) == kind) {
          closedAt = end;
          break;
        }
        if (!isDelegated) {
          final nextBase = nextName == null
              ? null
              : _stripSelector(nextName.toLowerCase());
          if (nextBase == 'new_song' ||
              nextBase == 'ns' ||
              startKindOf(nextName) != null) {
            nextStartAt = end;
            break;
          }
        }
      }

      final label = _extractSectionLabel(match?.group(2), kind);
      if (closedAt != null) {
        result.add(
          ChordProSectionRange(
            label,
            index,
            closedAt,
            isClosed: true,
            songIndex: currentSongIndex,
          ),
        );
        index = closedAt;
      } else {
        var endLine = (nextStartAt ?? source.length) - 1;
        while (endLine > index && source[endLine].trim().isEmpty) {
          endLine--;
        }
        result.add(
          ChordProSectionRange(
            label,
            index,
            endLine,
            isClosed: false,
            songIndex: currentSongIndex,
          ),
        );
        index = endLine;
      }
    }
    return result;
  }

  SongFormattingResult get preview => SongFormatter.parse(text);

  int get scrollSpeed {
    for (final entry in directives.reversed) {
      final name = _stripSelector(entry.normalizedName);
      if (name == 'scroll_speed' || name == 'x_scroll_speed') {
        final value = int.tryParse(entry.value?.trim() ?? '');
        return value != null && value >= 1 && value <= 99 ? value : 5;
      }
      if (name == 'meta') {
        final raw = entry.value?.trim() ?? '';
        final metaMatch = RegExp(
          r'^(?:x_)?scroll_speed(?::\s*|\s+)(.+)$',
          caseSensitive: false,
        ).firstMatch(raw);
        if (metaMatch != null) {
          final value = int.tryParse(metaMatch.group(1)!.trim());
          return value != null && value >= 1 && value <= 99 ? value : 5;
        }
      }
    }
    return 5;
  }

  ChordProDocument insert(int offset, String value) {
    final position = offset.clamp(0, text.length);
    return ChordProDocument(text.replaceRange(position, position, value));
  }

  ChordProDocument moveSection(int from, int to) {
    final ranges = sections;
    if (from < 0 ||
        from >= ranges.length ||
        to < 0 ||
        to >= ranges.length ||
        from == to ||
        ranges[from].songIndex != ranges[to].songIndex) {
      return this;
    }

    final source = lines;
    final sectionBlocks = <List<String>>[
      for (final range in ranges) source.sublist(range.start, range.end + 1),
    ];
    final movingBlock = sectionBlocks.removeAt(from);
    sectionBlocks.insert(to, movingBlock);

    final rebuilt = <String>[];
    var cursor = 0;
    for (var i = 0; i < ranges.length; i++) {
      final range = ranges[i];
      if (range.start > cursor) {
        rebuilt.addAll(source.sublist(cursor, range.start));
      }
      rebuilt.addAll(sectionBlocks[i]);
      cursor = range.end + 1;
    }
    if (cursor < source.length) {
      rebuilt.addAll(source.sublist(cursor));
    }

    return ChordProDocument(rebuilt.join(lineEnding));
  }

  static String _stripSelector(String directiveName) {
    final trimmed = directiveName.endsWith('!')
        ? directiveName.substring(0, directiveName.length - 1)
        : directiveName;
    final dashIndex = trimmed.indexOf('-');
    if (dashIndex <= 0) return trimmed;
    final prefix = trimmed.substring(0, dashIndex);
    if (supportedDirectives.contains(prefix) ||
        builtInDirectiveAliases.contains(prefix)) {
      return prefix;
    }
    return trimmed;
  }

  static String _extractSectionLabel(String? rawValue, String kind) {
    final trimmed = rawValue?.trim() ?? '';
    if (trimmed.isEmpty) {
      return kind.isEmpty
          ? ''
          : '${kind[0].toUpperCase()}${kind.substring(1)}';
    }
    final attrMatch = _labelAttribute.firstMatch(trimmed);
    if (attrMatch != null) {
      final value =
          attrMatch.group(1) ?? attrMatch.group(2) ?? attrMatch.group(3) ?? '';
      if (value.trim().isNotEmpty) return value.trim();
    }
    return trimmed.replaceAll('"', '').replaceAll("'", '').trim();
  }

  static ChordProDocument convert(
    String source, {
    TextToChordProOptions options = const TextToChordProOptions(),
  }) => convertDetailed(source, options: options).document;

  static ChordProConversionResult convertDetailed(
    String source, {
    TextToChordProOptions options = const TextToChordProOptions(),
  }) {
    final summary = TextToChordProConverter.convert(source, options: options);
    return ChordProConversionResult(
      document: summary.document,
      ambiguousLines: summary.ambiguousLines,
      summary: summary,
    );
  }
}
