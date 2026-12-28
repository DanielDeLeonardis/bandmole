import 'dart:math' as math;

import 'package:bandmole/src/features/data_transfer/domain/archive_path_validator.dart';

enum SongSectionType {
  freeform,
  verse,
  chorus,
  bridge,
  intro,
  outro,
  tab,
  grid,
  part,
  textblock,
  abc,
  lilypond,
  svg,
}

enum SongImageAlignment { left, center, right }

class SongImageSpec {
  const SongImageSpec({
    required this.relativePath,
    this.width,
    this.scale,
    this.alignment = SongImageAlignment.left,
  });

  final String relativePath;
  final double? width;
  final double? scale;
  final SongImageAlignment alignment;
}

enum SongDiagramsPlacement { top, bottom, right, none }

enum SongLineStyle {
  normal,
  comment,
  commentItalic,
  commentBox,
  highlight,
  pageBreak,
  columnBreak,
  image,
}

class SongFontSizeSpec {
  const SongFontSizeSpec({required this.value, this.isPercent = false});

  final double value;
  final bool isPercent;

  double resolve(double baseSize) => isPercent
      ? (baseSize * value / 100.0).clamp(8.0, 96.0)
      : value.clamp(8.0, 96.0);
}

class SongFormattingResult {
  const SongFormattingResult({
    required this.rawText,
    required this.hasRichFormatting,
    required this.sections,
    this.songs = const [],
    this.title,
    this.subtitle,
    this.subtitles = const [],
    this.artist,
    this.artists = const [],
    this.composers = const [],
    this.lyricists = const [],
    this.arrangers = const [],
    this.album,
    this.year,
    this.duration,
    this.tempo,
    this.time,
    this.key,
    this.capo,
    this.tuning,
    this.sortTitle,
    this.sortArtist,
    this.copyright,
    this.tags = const [],
    this.columns,
    this.pageType,
    this.titlesAlignment,
    this.chordDefinitions = const [],
    this.diagramsPlacement = SongDiagramsPlacement.top,
    this.titleFont,
    this.titleSize,
    this.titleColourArgb,
    this.textFont,
    this.textSize,
    this.textColourArgb,
    this.chordFont,
    this.chordSize,
    this.chordColourArgb,
    this.tabFont,
    this.tabSize,
    this.tabColourArgb,
    this.gridFont,
    this.gridSize,
    this.gridColourArgb,
    this.footerFont,
    this.footerSize,
    this.footerColourArgb,
  });

  final String rawText;
  final bool hasRichFormatting;
  final String? title;
  final String? sortTitle;
  final String? subtitle;
  final List<String> subtitles;
  final String? artist;
  final String? sortArtist;
  final List<String> artists;
  final List<String> composers;
  final List<String> lyricists;
  final List<String> arrangers;
  final String? copyright;
  final String? album;
  final String? year;
  final String? duration;
  final String? tempo;
  final String? time;
  final String? key;
  final int? capo;
  final String? tuning;
  final List<String> tags;
  final int? columns;
  final String? pageType;
  final String? titlesAlignment;
  final List<SongSection> sections;
  final List<SongFormattingResult> songs;
  final List<SongChordDefinition> chordDefinitions;

  List<SongFormattingResult> get allSongs =>
      songs.isEmpty ? <SongFormattingResult>[this] : songs;
  final SongDiagramsPlacement diagramsPlacement;
  final String? titleFont;
  final SongFontSizeSpec? titleSize;
  final int? titleColourArgb;
  final String? textFont;
  final SongFontSizeSpec? textSize;
  final int? textColourArgb;
  final String? chordFont;
  final SongFontSizeSpec? chordSize;
  final int? chordColourArgb;
  final String? tabFont;
  final SongFontSizeSpec? tabSize;
  final int? tabColourArgb;
  final String? gridFont;
  final SongFontSizeSpec? gridSize;
  final int? gridColourArgb;
  final String? footerFont;
  final SongFontSizeSpec? footerSize;
  final int? footerColourArgb;
}

class SongSection {
  const SongSection({
    required this.type,
    required this.lines,
    this.label,
    this.isDefaultLabel = false,
  });

  final SongSectionType type;
  final String? label;
  final List<SongLine> lines;
  final bool isDefaultLabel;
}

class SongLine {
  const SongLine({
    required this.segments,
    this.style = SongLineStyle.normal,
    this.inlineChord,
    this.imagePath,
    this.imageSpec,
    this.textFont,
    this.textSize,
    this.textColourArgb,
    this.chordFont,
    this.chordSize,
    this.chordColourArgb,
  });

  final List<SongLineSegment> segments;
  final SongLineStyle style;
  final SongChordDefinition? inlineChord;
  final String? imagePath;
  final SongImageSpec? imageSpec;
  final String? textFont;
  final SongFontSizeSpec? textSize;
  final int? textColourArgb;
  final String? chordFont;
  final SongFontSizeSpec? chordSize;
  final int? chordColourArgb;

  bool get hasChords => segments.any(
    (segment) => segment.chord != null && segment.chord!.isNotEmpty,
  );

  bool get isBlank =>
      !hasChords &&
      inlineChord == null &&
      imagePath == null &&
      style != SongLineStyle.pageBreak &&
      style != SongLineStyle.columnBreak &&
      (segments.isEmpty || segments.every((segment) => segment.lyric.isEmpty));

  String get plainText => segments.map((segment) => segment.lyric).join();
}

class SongLineSegment {
  const SongLineSegment({required this.lyric, this.chord});

  final String? chord;
  final String lyric;
}

class SongChordBarre {
  const SongChordBarre({
    required this.relativeFret,
    required this.startString,
    required this.endString,
  });

  final int relativeFret;
  final int startString;
  final int endString;
}

class SongChordDefinition {
  const SongChordDefinition({
    required this.name,
    required this.baseFret,
    required this.frets,
    required this.diagramEnabled,
    this.displayName,
    this.fingers = const [],
    this.barres = const [],
    this.keys = const [],
  });

  final String name;
  final String? displayName;
  final int baseFret;
  final List<String> frets;
  final List<String> fingers;
  final List<SongChordBarre> barres;
  final List<int> keys;
  final bool diagramEnabled;

  String get label {
    final display = displayName?.trim();
    return display == null || display.isEmpty ? name : display;
  }

  bool get hasDiagram =>
      diagramEnabled && (frets.isNotEmpty || keys.isNotEmpty);
}

typedef TransposedChordDefinitionResolver =
    SongChordDefinition? Function(
      String transposedChordName,
      SongChordDefinition original,
    );

class SongFormatter {
  static const List<String> _sharpNotes = <String>[
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B',
  ];

  static const List<String> _flatNotes = <String>[
    'C',
    'Db',
    'D',
    'Eb',
    'E',
    'F',
    'Gb',
    'G',
    'Ab',
    'A',
    'Bb',
    'B',
  ];

  static const Map<String, int> _namedColours = <String, int>{
    'black': 0xFF000000,
    'white': 0xFFFFFFFF,
    'red': 0xFFD32F2F,
    'green': 0xFF2E7D32,
    'blue': 0xFF1565C0,
    'yellow': 0xFFF9A825,
    'orange': 0xFFEF6C00,
    'purple': 0xFF6A1B9A,
    'magenta': 0xFFC2185B,
    'cyan': 0xFF00838F,
    'teal': 0xFF00695C,
    'navy': 0xFF1A237E,
    'maroon': 0xFF880E4F,
    'gold': 0xFFFFB300,
    'gray': 0xFF757575,
    'grey': 0xFF757575,
  };

  static final RegExp _directiveRegExp = RegExp(
    r'^\{([^:}\s]+)(?:(?::\s*|\s+)(.*))?\}$',
  );
  static final RegExp _chordTokenQuickRegExp = RegExp(r'\[[^\]]+\]');
  static final RegExp _noteRegExp = RegExp(r'^([A-G])([#b]?)(.*)$');
  static final RegExp _defineTokenRegExp = RegExp("\"[^\"]*\"|'[^']*'|\\S+");
  static final RegExp _labelAttributeRegExp = RegExp(
    "label\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|(\\S+))",
    caseSensitive: false,
  );
  static final RegExp _signedIntRegExp = RegExp(r'^-?\d+$');
  static const Set<String> _defineKeywords = <String>{
    'base-fret',
    'base_fret',
    'frets',
    'fingers',
    'keys',
    'diagram',
    'display',
    'copy',
    'copyall',
    'format',
  };

  static SongFormattingResult parse(
    String rawText, {
    int transposeSemitones = 0,
    String? activeInstrument,
    Set<String>? activeSelectors,
    TransposedChordDefinitionResolver? resolveTransposedChordDefinition,
  }) {
    final normalizedText = rawText
        .replaceAll(RegExp(r'\r+\n'), '\n')
        .replaceAll('\r', '\n');
    final allLines = normalizedText.split('\n');
    final songChunks = _splitIntoSongChunks(allLines);
    if (songChunks.length <= 1) {
      return _parseSingleSong(
        normalizedText,
        allLines,
        transposeSemitones: transposeSemitones,
        activeInstrument: activeInstrument,
        activeSelectors: activeSelectors,
        resolveTransposedChordDefinition: resolveTransposedChordDefinition,
      );
    }

    final parsedSongs = songChunks
        .map(
          (chunk) => _parseSingleSong(
            chunk.join('\n'),
            chunk,
            transposeSemitones: transposeSemitones,
            activeInstrument: activeInstrument,
            activeSelectors: activeSelectors,
            resolveTransposedChordDefinition: resolveTransposedChordDefinition,
          ),
        )
        .toList(growable: false);

    final first = parsedSongs.first;
    final combinedSections = <SongSection>[];
    for (var i = 0; i < parsedSongs.length; i++) {
      if (i > 0) {
        combinedSections.add(
          const SongSection(
            type: SongSectionType.freeform,
            lines: <SongLine>[
              SongLine(
                segments: <SongLineSegment>[],
                style: SongLineStyle.pageBreak,
              ),
            ],
          ),
        );
      }
      combinedSections.addAll(parsedSongs[i].sections);
    }

    return SongFormattingResult(
      rawText: normalizedText,
      hasRichFormatting: true,
      title: first.title,
      sortTitle: first.sortTitle,
      subtitle: first.subtitle,
      subtitles: first.subtitles,
      artist: first.artist,
      sortArtist: first.sortArtist,
      artists: first.artists,
      composers: first.composers,
      lyricists: first.lyricists,
      arrangers: first.arrangers,
      copyright: first.copyright,
      album: first.album,
      year: first.year,
      duration: first.duration,
      tempo: first.tempo,
      time: first.time,
      key: first.key,
      capo: first.capo,
      tags: first.tags,
      columns: first.columns,
      pageType: first.pageType,
      titlesAlignment: first.titlesAlignment,
      sections: List<SongSection>.unmodifiable(combinedSections),
      songs: List<SongFormattingResult>.unmodifiable(parsedSongs),
      chordDefinitions: first.chordDefinitions,
      diagramsPlacement: first.diagramsPlacement,
      titleFont: first.titleFont,
      titleSize: first.titleSize,
      titleColourArgb: first.titleColourArgb,
      textFont: first.textFont,
      textSize: first.textSize,
      textColourArgb: first.textColourArgb,
      chordFont: first.chordFont,
      chordSize: first.chordSize,
      chordColourArgb: first.chordColourArgb,
      tabFont: first.tabFont,
      tabSize: first.tabSize,
      tabColourArgb: first.tabColourArgb,
      gridFont: first.gridFont,
      gridSize: first.gridSize,
      gridColourArgb: first.gridColourArgb,
      footerFont: first.footerFont,
      footerSize: first.footerSize,
      footerColourArgb: first.footerColourArgb,
    );
  }

  static List<List<String>> _splitIntoSongChunks(List<String> lines) {
    final chunks = <List<String>>[];
    var current = <String>[];
    var hasSeenContent = false;
    String? delegatedEnd;

    for (final rawLine in lines) {
      final trimmed = rawLine.trim();
      final match = _directiveRegExp.firstMatch(trimmed);
      if (delegatedEnd != null) {
        current.add(rawLine);
        if (match != null) {
          final base = _baseDirectiveName(match.group(1)!.trim().toLowerCase());
          if (base == delegatedEnd) {
            delegatedEnd = null;
          }
        }
        continue;
      }
      if (match != null) {
        final base = _baseDirectiveName(match.group(1)!.trim().toLowerCase());
        if (base == 'start_of_abc') {
          delegatedEnd = 'end_of_abc';
        } else if (base == 'start_of_ly') {
          delegatedEnd = 'end_of_ly';
        } else if (base == 'start_of_svg') {
          delegatedEnd = 'end_of_svg';
        } else if (base == 'new_song' || base == 'ns') {
          if (hasSeenContent) {
            chunks.add(current);
            current = <String>[];
            hasSeenContent = false;
            continue;
          }
          current.add(rawLine);
          continue;
        }
      }
      if (trimmed.isNotEmpty && !trimmed.startsWith('#')) {
        hasSeenContent = true;
      }
      current.add(rawLine);
    }

    if (current.isNotEmpty || chunks.isEmpty) {
      chunks.add(current);
    }
    return chunks;
  }

  static SongFormattingResult _parseSingleSong(
    String normalizedText,
    List<String> lines, {
    int transposeSemitones = 0,
    String? activeInstrument,
    Set<String>? activeSelectors,
    TransposedChordDefinitionResolver? resolveTransposedChordDefinition,
  }) {
    final hasChordProMarkers = lines.any(
      (line) =>
          _directiveRegExp.hasMatch(line.trim()) ||
          _chordTokenQuickRegExp.hasMatch(line),
    );

    final sections = <SongSection>[];
    final builder = _SongSectionBuilder();
    var insideExplicitSection = false;
    String? delegatedEndDirective;
    SongSection? lastChorus;

    String? title;
    String? sortTitle;
    final subtitles = <String>[];
    final artists = <String>[];
    String? sortArtist;
    final composers = <String>[];
    final lyricists = <String>[];
    final arrangers = <String>[];
    String? copyright;
    String? album;
    String? year;
    String? duration;
    String? tempo;
    String? time;
    String? rawKey;
    int? capo;
    String? tuning;
    final tags = <String>[];
    final customMeta = <String, String>{};
    int? columns;
    String? pageType;
    String? titlesAlignment;
    var directiveTranspose = 0;
    var keyDirectiveTranspose = 0;
    var diagramsPlacement = SongDiagramsPlacement.top;
    String? titleFont;
    SongFontSizeSpec? titleSize;
    int? titleColourArgb;
    String? textFont;
    SongFontSizeSpec? textSize;
    int? textColourArgb;
    String? chordFont;
    SongFontSizeSpec? chordSize;
    int? chordColourArgb;
    String? tabFont;
    SongFontSizeSpec? tabSize;
    int? tabColourArgb;
    String? gridFont;
    SongFontSizeSpec? gridSize;
    int? gridColourArgb;
    String? footerFont;
    SongFontSizeSpec? footerSize;
    int? footerColourArgb;

    var hasRichFormatting = false;
    final definedChords = <String, SongChordDefinition>{};
    final definedChordOrder = <String>[];
    final defineDirectiveTranspose = <String, int>{};

    void flushSection() {
      final section = builder.build();
      if (section != null) {
        sections.add(section);
        if (section.type == SongSectionType.chorus) {
          lastChorus = section;
        }
      }
    }

    String interpolateMeta(String input) {
      if (!input.contains('%{')) return input;
      final effectiveKey = rawKey == null
          ? null
          : (transposeSemitones + keyDirectiveTranspose) == 0
          ? rawKey
          : transposeChord(rawKey!, transposeSemitones + keyDirectiveTranspose);
      final metaMap = <String, String?>{
        ...customMeta,
        'title': title,
        'sorttitle': sortTitle,
        'subtitle': subtitles.isEmpty ? null : subtitles.first,
        'artist': artists.isEmpty ? null : artists.join(', '),
        'sortartist': sortArtist,
        'composer': composers.isEmpty ? null : composers.join(', '),
        'lyricist': lyricists.isEmpty ? null : lyricists.join(', '),
        'arranger': arrangers.isEmpty ? null : arrangers.join(', '),
        'copyright': copyright,
        'album': album,
        'year': year,
        'duration': duration,
        'tempo': tempo,
        'time': time,
        'key': effectiveKey,
        'capo': capo?.toString(),
        'tuning': tuning,
        'tag': tags.isEmpty ? null : tags.join(', '),
      };
      return _interpolateBalanced(input, metaMap);
    }

    void applyMetadata(String keyName, String? rawValue) {
      final cleaned = rawValue?.trim();
      final interpolated = cleaned == null || cleaned.isEmpty
          ? null
          : interpolateMeta(cleaned);
      final nonEmpty = interpolated == null || interpolated.isEmpty
          ? null
          : interpolated;
      switch (keyName) {
        case 'title':
        case 't':
          title = nonEmpty;
          break;
        case 'sorttitle':
          sortTitle = nonEmpty;
          break;
        case 'subtitle':
        case 'st':
          if (nonEmpty != null) subtitles.add(nonEmpty);
          break;
        case 'artist':
          if (nonEmpty != null) artists.add(nonEmpty);
          break;
        case 'sortartist':
          sortArtist = nonEmpty;
          break;
        case 'composer':
          if (nonEmpty != null) composers.add(nonEmpty);
          break;
        case 'lyricist':
          if (nonEmpty != null) lyricists.add(nonEmpty);
          break;
        case 'arranger':
          if (nonEmpty != null) arrangers.add(nonEmpty);
          break;
        case 'copyright':
          copyright = nonEmpty;
          break;
        case 'album':
          album = nonEmpty;
          break;
        case 'year':
          year = nonEmpty;
          break;
        case 'duration':
          duration = nonEmpty;
          break;
        case 'tempo':
          tempo = nonEmpty;
          break;
        case 'time':
          time = nonEmpty;
          break;
        case 'key':
          rawKey = nonEmpty;
          keyDirectiveTranspose = directiveTranspose;
          break;
        case 'capo':
          capo = int.tryParse(nonEmpty ?? '');
          break;
        case 'tuning':
          tuning = nonEmpty;
          break;
        case 'tag':
          if (nonEmpty != null) tags.add(nonEmpty);
          break;
        default:
          if (nonEmpty != null) {
            customMeta[keyName] = nonEmpty;
          }
          break;
      }
    }

    for (final rawLine in lines) {
      final line = rawLine.trimRight();

      // Inside delegated environments (ABC, LilyPond, SVG), preserve lines
      // verbatim until the matching {end_of_*} directive.
      if (delegatedEndDirective != null) {
        final dirMatch = _directiveRegExp.firstMatch(line.trim());
        final dirName = dirMatch == null
            ? null
            : _baseDirectiveName(dirMatch.group(1)!.trim().toLowerCase());
        if (dirName == delegatedEndDirective) {
          flushSection();
          builder.reset();
          insideExplicitSection = false;
          delegatedEndDirective = null;
          hasRichFormatting = true;
          continue;
        }
        builder.addLine(
          SongLine(segments: <SongLineSegment>[SongLineSegment(lyric: line)]),
        );
        continue;
      }

      if (hasChordProMarkers && line.trimLeft().startsWith('#')) {
        continue;
      }
      if (line.trim().isEmpty) {
        if (insideExplicitSection) {
          if (builder.hasLines) {
            builder.addLine(const SongLine(segments: <SongLineSegment>[]));
          }
        } else {
          flushSection();
          builder.reset();
        }
        continue;
      }

      final directiveMatch = _directiveRegExp.firstMatch(line.trim());
      if (directiveMatch != null) {
        final rawDirective = directiveMatch.group(1)!.trim().toLowerCase();
        if (!_matchesInstrumentSelector(
          rawDirective,
          activeInstrument,
          activeSelectors: activeSelectors,
        )) {
          hasRichFormatting = true;
          continue;
        }
        final directive = _baseDirectiveName(rawDirective);
        final value = directiveMatch.group(2)?.trim();

        if (directive == 'define') {
          final definition = _parseChordDefinition(value ?? '', definedChords);
          if (definition != null) {
            definedChords[definition.name] = definition;
            defineDirectiveTranspose[definition.name] = directiveTranspose;
            definedChordOrder.remove(definition.name);
            definedChordOrder.add(definition.name);
          }
          hasRichFormatting = true;
          continue;
        }

        if (directive == 'chord') {
          final parsed = _parseChordDefinition(value ?? '', definedChords);
          final resolved = parsed == null
              ? null
              : parsed.frets.isEmpty &&
                    parsed.keys.isEmpty &&
                    definedChords.containsKey(parsed.name)
              ? definedChords[parsed.name]
              : parsed;
          if (resolved != null && resolved.hasDiagram) {
            final effectiveTranspose = transposeSemitones + directiveTranspose;
            final transposedDef = transposeChordDefinition(
              resolved,
              effectiveTranspose,
              resolver: resolveTransposedChordDefinition,
            );
            builder.addLine(
              SongLine(segments: const [], inlineChord: transposedDef),
            );
          }
          hasRichFormatting = true;
          continue;
        }

        switch (directive) {
          case 'new_song':
          case 'ns':
            if (sections.isNotEmpty || builder.hasLines) {
              flushSection();
              builder.reset();
              insideExplicitSection = false;
              builder.addLine(
                const SongLine(
                  segments: <SongLineSegment>[],
                  style: SongLineStyle.pageBreak,
                ),
              );
              flushSection();
              builder.reset();
            }
            hasRichFormatting = true;
            continue;
          case 'title':
          case 't':
          case 'sorttitle':
          case 'subtitle':
          case 'st':
          case 'artist':
          case 'sortartist':
          case 'composer':
          case 'lyricist':
          case 'arranger':
          case 'copyright':
          case 'album':
          case 'year':
          case 'duration':
          case 'tempo':
          case 'time':
          case 'key':
          case 'capo':
          case 'tuning':
          case 'tag':
            applyMetadata(directive, value);
            hasRichFormatting = true;
            continue;
          case 'meta':
            if (value != null && value.isNotEmpty) {
              final metaMatch = RegExp(r'^([^\s:]+)(?:(?::\s*|\s+)(.*))$')
                  .firstMatch(value);
              if (metaMatch != null) {
                applyMetadata(
                  metaMatch.group(1)!.toLowerCase(),
                  metaMatch.group(2),
                );
              }
            }
            hasRichFormatting = true;
            continue;
          case 'transpose':
            final parsedOffset = int.tryParse(value ?? '');
            directiveTranspose = parsedOffset ?? 0;
            if (sections.isEmpty && !builder.hasLines) {
              if (rawKey != null) {
                keyDirectiveTranspose = directiveTranspose;
              }
              for (final name in definedChordOrder) {
                defineDirectiveTranspose[name] = directiveTranspose;
              }
            }
            hasRichFormatting = true;
            continue;
          case 'diagrams':
            diagramsPlacement = _parseDiagramsPlacement(value);
            hasRichFormatting = true;
            continue;
          case 'titlefont':
            titleFont = value == null || value.isEmpty ? null : value;
            hasRichFormatting = true;
            continue;
          case 'titlesize':
            titleSize = _parseFontSize(value);
            hasRichFormatting = true;
            continue;
          case 'titlecolour':
          case 'titlecolor':
            titleColourArgb = _parseColour(value);
            hasRichFormatting = true;
            continue;
          case 'textfont':
          case 'tf':
            textFont = value == null || value.isEmpty ? null : value;
            hasRichFormatting = true;
            continue;
          case 'textsize':
          case 'ts':
            textSize = _parseFontSize(value);
            hasRichFormatting = true;
            continue;
          case 'textcolour':
          case 'textcolor':
          case 'tc':
            textColourArgb = _parseColour(value);
            hasRichFormatting = true;
            continue;
          case 'chordfont':
          case 'cf':
            chordFont = value == null || value.isEmpty ? null : value;
            hasRichFormatting = true;
            continue;
          case 'chordsize':
          case 'cs':
            chordSize = _parseFontSize(value);
            hasRichFormatting = true;
            continue;
          case 'chordcolour':
          case 'chordcolor':
          case 'cc':
            chordColourArgb = _parseColour(value);
            hasRichFormatting = true;
            continue;
          case 'tabfont':
            tabFont = value == null || value.isEmpty ? null : value;
            hasRichFormatting = true;
            continue;
          case 'tabsize':
            tabSize = _parseFontSize(value);
            hasRichFormatting = true;
            continue;
          case 'tabcolour':
          case 'tabcolor':
            tabColourArgb = _parseColour(value);
            hasRichFormatting = true;
            continue;
          case 'gridfont':
            gridFont = value == null || value.isEmpty ? null : value;
            hasRichFormatting = true;
            continue;
          case 'gridsize':
            gridSize = _parseFontSize(value);
            hasRichFormatting = true;
            continue;
          case 'gridcolour':
          case 'gridcolor':
            gridColourArgb = _parseColour(value);
            hasRichFormatting = true;
            continue;
          case 'footerfont':
            footerFont = value == null || value.isEmpty ? null : value;
            hasRichFormatting = true;
            continue;
          case 'footersize':
            footerSize = _parseFontSize(value);
            hasRichFormatting = true;
            continue;
          case 'footercolour':
          case 'footercolor':
            footerColourArgb = _parseColour(value);
            hasRichFormatting = true;
            continue;
          case 'columns':
          case 'col':
            final parsedCols = int.tryParse(value ?? '');
            if (parsedCols != null && parsedCols >= 1 && parsedCols <= 4) {
              columns = parsedCols;
            }
            hasRichFormatting = true;
            continue;
          case 'pagetype':
            pageType = value == null || value.isEmpty ? null : value;
            hasRichFormatting = true;
            continue;
          case 'titles':
            titlesAlignment = value == null || value.isEmpty
                ? null
                : value.toLowerCase();
            hasRichFormatting = true;
            continue;
          case 'new_page':
          case 'np':
          case 'new_physical_page':
          case 'npp':
            builder.addLine(
              const SongLine(
                segments: <SongLineSegment>[],
                style: SongLineStyle.pageBreak,
              ),
            );
            hasRichFormatting = true;
            continue;
          case 'column_break':
          case 'colb':
            builder.addLine(
              const SongLine(
                segments: <SongLineSegment>[],
                style: SongLineStyle.columnBreak,
              ),
            );
            hasRichFormatting = true;
            continue;
          case 'highlight':
            builder.addLine(
              SongLine(
                segments: [
                  SongLineSegment(lyric: interpolateMeta(value ?? '')),
                ],
                style: SongLineStyle.highlight,
              ),
            );
            hasRichFormatting = true;
            continue;
          case 'image':
            final imageSpec = _parseImageSpec(value);
            if (imageSpec != null) {
              builder.addLine(
                SongLine(
                  segments: [SongLineSegment(lyric: imageSpec.relativePath)],
                  style: SongLineStyle.image,
                  imagePath: imageSpec.relativePath,
                  imageSpec: imageSpec,
                ),
              );
            }
            hasRichFormatting = true;
            continue;
          case 'soc':
          case 'start_of_chorus':
            flushSection();
            builder.reset(
              type: SongSectionType.chorus,
              label: _sectionLabel(value, 'Chorus'),
              isDefaultLabel: value == null || value.trim().isEmpty,
            );
            insideExplicitSection = true;
            hasRichFormatting = true;
            continue;
          case 'eoc':
          case 'end_of_chorus':
            flushSection();
            builder.reset();
            insideExplicitSection = false;
            hasRichFormatting = true;
            continue;
          case 'chorus':
            flushSection();
            builder.reset();
            insideExplicitSection = false;
            final hasExplicitLabel = value != null && value.trim().isNotEmpty;
            final recallLabel = _sectionLabel(
              value,
              lastChorus?.label ?? 'Chorus',
            );
            final useDefaultLabel =
                !hasExplicitLabel && (lastChorus?.isDefaultLabel ?? true);
            if (lastChorus != null) {
              sections.add(
                SongSection(
                  type: SongSectionType.chorus,
                  label: recallLabel,
                  isDefaultLabel: useDefaultLabel,
                  lines: lastChorus!.lines,
                ),
              );
            } else {
              sections.add(
                SongSection(
                  type: SongSectionType.chorus,
                  label: recallLabel,
                  isDefaultLabel: useDefaultLabel,
                  lines: [
                    SongLine(
                      segments: [SongLineSegment(lyric: recallLabel)],
                      style: SongLineStyle.commentItalic,
                    ),
                  ],
                ),
              );
            }
            hasRichFormatting = true;
            continue;
          case 'start_of_verse':
          case 'sov':
            flushSection();
            builder.reset(
              type: SongSectionType.verse,
              label: _sectionLabel(value, 'Verse'),
              isDefaultLabel: value == null || value.trim().isEmpty,
            );
            insideExplicitSection = true;
            hasRichFormatting = true;
            continue;
          case 'end_of_verse':
          case 'eov':
            flushSection();
            builder.reset();
            insideExplicitSection = false;
            hasRichFormatting = true;
            continue;
          case 'sob':
          case 'start_of_bridge':
            flushSection();
            builder.reset(
              type: SongSectionType.bridge,
              label: _sectionLabel(value, 'Bridge'),
              isDefaultLabel: value == null || value.trim().isEmpty,
            );
            insideExplicitSection = true;
            hasRichFormatting = true;
            continue;
          case 'eob':
          case 'end_of_bridge':
            flushSection();
            builder.reset();
            insideExplicitSection = false;
            hasRichFormatting = true;
            continue;
          case 'start_of_intro':
            flushSection();
            builder.reset(
              type: SongSectionType.intro,
              label: _sectionLabel(value, 'Intro'),
              isDefaultLabel: value == null || value.trim().isEmpty,
            );
            insideExplicitSection = true;
            hasRichFormatting = true;
            continue;
          case 'end_of_intro':
            flushSection();
            builder.reset();
            insideExplicitSection = false;
            hasRichFormatting = true;
            continue;
          case 'start_of_outro':
            flushSection();
            builder.reset(
              type: SongSectionType.outro,
              label: _sectionLabel(value, 'Outro'),
              isDefaultLabel: value == null || value.trim().isEmpty,
            );
            insideExplicitSection = true;
            hasRichFormatting = true;
            continue;
          case 'end_of_outro':
            flushSection();
            builder.reset();
            insideExplicitSection = false;
            hasRichFormatting = true;
            continue;
          case 'start_of_tab':
          case 'sot':
            flushSection();
            builder.reset(
              type: SongSectionType.tab,
              label: _sectionLabel(value, 'Tab'),
              isDefaultLabel: value == null || value.trim().isEmpty,
            );
            insideExplicitSection = true;
            hasRichFormatting = true;
            continue;
          case 'end_of_tab':
          case 'eot':
            flushSection();
            builder.reset();
            insideExplicitSection = false;
            hasRichFormatting = true;
            continue;
          case 'start_of_grid':
          case 'sog':
            flushSection();
            builder.reset(
              type: SongSectionType.grid,
              label: _sectionLabel(value, 'Grid'),
              isDefaultLabel: value == null || value.trim().isEmpty,
            );
            insideExplicitSection = true;
            hasRichFormatting = true;
            continue;
          case 'end_of_grid':
          case 'eog':
            flushSection();
            builder.reset();
            insideExplicitSection = false;
            hasRichFormatting = true;
            continue;
          case 'start_of_part':
          case 'sop':
            flushSection();
            builder.reset(
              type: SongSectionType.part,
              label: _sectionLabel(value, 'Part'),
              isDefaultLabel: value == null || value.trim().isEmpty,
            );
            insideExplicitSection = true;
            hasRichFormatting = true;
            continue;
          case 'end_of_part':
          case 'eop':
            flushSection();
            builder.reset();
            insideExplicitSection = false;
            hasRichFormatting = true;
            continue;
          case 'start_of_textblock':
            flushSection();
            builder.reset(
              type: SongSectionType.textblock,
              label: value == null || value.trim().isEmpty
                  ? null
                  : _sectionLabel(value, ''),
              isDefaultLabel: false,
            );
            insideExplicitSection = true;
            hasRichFormatting = true;
            continue;
          case 'end_of_textblock':
            flushSection();
            builder.reset();
            insideExplicitSection = false;
            hasRichFormatting = true;
            continue;
          case 'start_of_abc':
            flushSection();
            builder.reset(
              type: SongSectionType.abc,
              label: _sectionLabel(value, 'ABC'),
              isDefaultLabel: value == null || value.trim().isEmpty,
            );
            insideExplicitSection = true;
            delegatedEndDirective = 'end_of_abc';
            hasRichFormatting = true;
            continue;
          case 'start_of_ly':
            flushSection();
            builder.reset(
              type: SongSectionType.lilypond,
              label: _sectionLabel(value, 'LilyPond'),
              isDefaultLabel: value == null || value.trim().isEmpty,
            );
            insideExplicitSection = true;
            delegatedEndDirective = 'end_of_ly';
            hasRichFormatting = true;
            continue;
          case 'start_of_svg':
            flushSection();
            builder.reset(
              type: SongSectionType.svg,
              label: _sectionLabel(value, 'SVG'),
              isDefaultLabel: value == null || value.trim().isEmpty,
            );
            insideExplicitSection = true;
            delegatedEndDirective = 'end_of_svg';
            hasRichFormatting = true;
            continue;
          case 'comment':
          case 'c':
            builder.addLine(
              SongLine(
                segments: [
                  SongLineSegment(lyric: interpolateMeta(value ?? '')),
                ],
                style: SongLineStyle.comment,
              ),
            );
            hasRichFormatting = true;
            continue;
          case 'comment_italic':
          case 'ci':
            builder.addLine(
              SongLine(
                segments: [
                  SongLineSegment(lyric: interpolateMeta(value ?? '')),
                ],
                style: SongLineStyle.commentItalic,
              ),
            );
            hasRichFormatting = true;
            continue;
          case 'comment_box':
          case 'cb':
            builder.addLine(
              SongLine(
                segments: [
                  SongLineSegment(lyric: interpolateMeta(value ?? '')),
                ],
                style: SongLineStyle.commentBox,
              ),
            );
            hasRichFormatting = true;
            continue;
        }
        hasRichFormatting = true;
        continue;
      }

      final effectiveTranspose = transposeSemitones + directiveTranspose;
      final parsedLine = _SongFormatterLineParser.parseLine(
        line,
        transposeSemitones: effectiveTranspose,
      );
      if (parsedLine.hasChords || parsedLine.hasWrappedDirective) {
        hasRichFormatting = true;
      }
      builder.addLine(
        SongLine(
          segments: parsedLine.line.segments,
          style: parsedLine.line.style,
          inlineChord: parsedLine.line.inlineChord,
          textFont: textFont,
          textSize: textSize,
          textColourArgb: textColourArgb,
          chordFont: chordFont,
          chordSize: chordSize,
          chordColourArgb: chordColourArgb,
        ),
      );
    }

    flushSection();

    if (sections.isEmpty) {
      sections.add(
        const SongSection(type: SongSectionType.freeform, lines: <SongLine>[]),
      );
    }

    final totalKeyTranspose = transposeSemitones + keyDirectiveTranspose;
    final resolvedKey = rawKey == null
        ? null
        : totalKeyTranspose == 0
        ? rawKey
        : transposeChord(rawKey!, totalKeyTranspose);

    return SongFormattingResult(
      rawText: normalizedText,
      hasRichFormatting: hasRichFormatting,
      title: title,
      sortTitle: sortTitle,
      subtitle: subtitles.isEmpty ? null : subtitles.first,
      subtitles: List<String>.unmodifiable(subtitles),
      artist: artists.isEmpty ? null : artists.join(', '),
      sortArtist: sortArtist,
      artists: List<String>.unmodifiable(artists),
      composers: List<String>.unmodifiable(composers),
      lyricists: List<String>.unmodifiable(lyricists),
      arrangers: List<String>.unmodifiable(arrangers),
      copyright: copyright,
      album: album,
      year: year,
      duration: duration,
      tempo: tempo,
      time: time,
      key: resolvedKey,
      capo: capo,
      tuning: tuning,
      tags: List<String>.unmodifiable(tags),
      columns: columns,
      pageType: pageType,
      titlesAlignment: titlesAlignment,
      sections: sections,
      chordDefinitions: definedChordOrder
          .map(
            (name) => transposeChordDefinition(
              definedChords[name]!,
              transposeSemitones + (defineDirectiveTranspose[name] ?? 0),
              resolver: resolveTransposedChordDefinition,
            ),
          )
          .toList(growable: false),
      diagramsPlacement: diagramsPlacement,
      titleFont: titleFont,
      titleSize: titleSize,
      titleColourArgb: titleColourArgb,
      textFont: textFont,
      textSize: textSize,
      textColourArgb: textColourArgb,
      chordFont: chordFont,
      chordSize: chordSize,
      chordColourArgb: chordColourArgb,
      tabFont: tabFont,
      tabSize: tabSize,
      tabColourArgb: tabColourArgb,
      gridFont: gridFont,
      gridSize: gridSize,
      gridColourArgb: gridColourArgb,
      footerFont: footerFont,
      footerSize: footerSize,
      footerColourArgb: footerColourArgb,
    );
  }

  static String _interpolateBalanced(
    String input,
    Map<String, String?> metaMap, {
    int depth = 0,
  }) {
    if (depth > 4 || !input.contains('%{')) return input;
    final out = StringBuffer();
    var i = 0;
    while (i < input.length) {
      if (i + 1 < input.length &&
          input.codeUnitAt(i) == 0x25 &&
          input.codeUnitAt(i + 1) == 0x7B) {
        var braceDepth = 1;
        var j = i + 2;
        while (j < input.length && braceDepth > 0) {
          final c = input.codeUnitAt(j);
          if (c == 0x7B) {
            braceDepth++;
          } else if (c == 0x7D) {
            braceDepth--;
          }
          j++;
        }
        if (braceDepth == 0) {
          final expr = input.substring(i + 2, j - 1);
          final parts = _splitTopLevelPipes(expr);
          final keyName = parts.first.trim().toLowerCase();
          final resolved = metaMap[keyName];
          final isPresent = resolved != null && resolved.isNotEmpty;
          if (parts.length == 1) {
            out.write(resolved ?? '');
          } else if (parts.length == 2) {
            if (isPresent) {
              out.write(
                _interpolateBalanced(
                  parts[1].replaceAll('%{.}', resolved),
                  metaMap,
                  depth: depth + 1,
                ),
              );
            }
          } else {
            final branch = isPresent
                ? parts[1].replaceAll('%{.}', resolved)
                : parts.sublist(2).join('|');
            out.write(
              _interpolateBalanced(branch, metaMap, depth: depth + 1),
            );
          }
          i = j;
          continue;
        }
      }
      out.writeCharCode(input.codeUnitAt(i));
      i++;
    }
    return out.toString();
  }

  static List<String> _splitTopLevelPipes(String expr) {
    final parts = <String>[];
    var depth = 0;
    var start = 0;
    for (var i = 0; i < expr.length; i++) {
      final c = expr.codeUnitAt(i);
      if (c == 0x7B) {
        depth++;
      } else if (c == 0x7D && depth > 0) {
        depth--;
      } else if (c == 0x7C && depth == 0) {
        parts.add(expr.substring(start, i));
        start = i + 1;
      }
    }
    parts.add(expr.substring(start));
    return parts;
  }

  static SongImageSpec? _parseImageSpec(String? rawValue) {
    final trimmed = rawValue?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final srcAttr = RegExp(
      "src\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|(\\S+))",
      caseSensitive: false,
    ).firstMatch(trimmed);
    final candidate = srcAttr != null
        ? (srcAttr.group(1) ?? srcAttr.group(2) ?? srcAttr.group(3) ?? '')
        : trimmed
              .split(RegExp(r'\s+'))
              .first
              .replaceAll('"', '')
              .replaceAll("'", '');
    final safePath = ArchivePathValidator.validateRelativeAssetPath(candidate);
    if (safePath == null) return null;

    double? width;
    final widthAttr = RegExp(
      "width\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|(\\S+))",
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (widthAttr != null) {
      final rawW =
          (widthAttr.group(1) ?? widthAttr.group(2) ?? widthAttr.group(3) ?? '')
              .toLowerCase()
              .replaceAll('px', '')
              .trim();
      final parsedW = double.tryParse(rawW);
      if (parsedW != null && parsedW > 0) {
        width = parsedW.clamp(24.0, 1200.0);
      }
    }

    double? scale;
    final scaleAttr = RegExp(
      "scale\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|(\\S+))",
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (scaleAttr != null) {
      final rawS =
          (scaleAttr.group(1) ?? scaleAttr.group(2) ?? scaleAttr.group(3) ?? '')
              .trim();
      final isPercent = rawS.endsWith('%');
      final numPart = isPercent ? rawS.substring(0, rawS.length - 1) : rawS;
      final parsedS = double.tryParse(numPart.trim());
      if (parsedS != null && parsedS > 0) {
        scale = (isPercent ? parsedS / 100.0 : parsedS).clamp(0.1, 4.0);
      }
    }

    var alignment = SongImageAlignment.left;
    final alignAttr = RegExp(
      "align\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|(\\S+))",
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (alignAttr != null) {
      final rawAlign =
          (alignAttr.group(1) ?? alignAttr.group(2) ?? alignAttr.group(3) ?? '')
              .trim()
              .toLowerCase();
      if (rawAlign == 'center' || rawAlign == 'centre') {
        alignment = SongImageAlignment.center;
      } else if (rawAlign == 'right') {
        alignment = SongImageAlignment.right;
      }
    }

    return SongImageSpec(
      relativePath: safePath,
      width: width,
      scale: scale,
      alignment: alignment,
    );
  }

  static String _baseDirectiveName(String rawDirective) {
    final trimmed = rawDirective.endsWith('!')
        ? rawDirective.substring(0, rawDirective.length - 1)
        : rawDirective;
    final dashIndex = trimmed.indexOf('-');
    if (dashIndex <= 0) return trimmed;
    return trimmed.substring(0, dashIndex);
  }

  static String _normalizeSelectorToken(String selector) {
    final cleaned = selector.trim().toLowerCase();
    switch (cleaned) {
      case 'guitar6':
        return 'guitar';
      case '7-string':
      case '7_string':
      case 'guitar_7':
      case 'guitar-7':
        return 'guitar7';
      case 'bass_guitar':
      case 'bass-guitar':
        return 'bass';
      case '5-string-bass':
      case '5_string_bass':
      case 'bass_5':
      case 'bass-5':
        return 'bass5';
      case 'uke':
        return 'ukulele';
      case 'baritone-uke':
      case 'baritone_uke':
      case 'baritone-ukulele':
        return 'baritone_ukulele';
      case 'mando':
        return 'mandolin';
      case '5-string-banjo':
      case '5_string_banjo':
      case 'banjo-5':
      case 'banjo_5':
        return 'banjo5';
      case 'tenor-banjo':
      case 'tenor_banjo':
      case 'banjo-tenor':
        return 'banjo_tenor';
      case 'cavaco':
        return 'cavaquinho';
      case 'irish-bouzouki':
      case 'irish_bouzouki':
        return 'bouzouki';
      case 'piano':
      case 'keys':
        return 'keyboard';
      default:
        return cleaned;
    }
  }

  static const Set<String> _knownSelectableDirectiveBases = <String>{
    'new_song',
    'ns',
    'title',
    't',
    'sorttitle',
    'subtitle',
    'st',
    'artist',
    'sortartist',
    'composer',
    'lyricist',
    'arranger',
    'copyright',
    'album',
    'year',
    'duration',
    'tempo',
    'time',
    'key',
    'capo',
    'tag',
    'meta',
    'define',
    'chord',
    'diagrams',
    'transpose',
    'titlefont',
    'titlesize',
    'titlecolour',
    'titlecolor',
    'textfont',
    'tf',
    'textsize',
    'ts',
    'textcolour',
    'textcolor',
    'tc',
    'chordfont',
    'cf',
    'chordsize',
    'cs',
    'chordcolour',
    'chordcolor',
    'cc',
    'tabfont',
    'tabsize',
    'tabcolour',
    'tabcolor',
    'gridfont',
    'gridsize',
    'gridcolour',
    'gridcolor',
    'footerfont',
    'footersize',
    'footercolour',
    'footercolor',
    'columns',
    'col',
    'pagetype',
    'titles',
    'new_page',
    'np',
    'new_physical_page',
    'npp',
    'column_break',
    'colb',
    'highlight',
    'image',
    'soc',
    'start_of_chorus',
    'eoc',
    'end_of_chorus',
    'chorus',
    'sov',
    'start_of_verse',
    'eov',
    'end_of_verse',
    'sob',
    'start_of_bridge',
    'eob',
    'end_of_bridge',
    'start_of_intro',
    'end_of_intro',
    'start_of_outro',
    'end_of_outro',
    'sot',
    'start_of_tab',
    'eot',
    'end_of_tab',
    'sog',
    'start_of_grid',
    'eog',
    'end_of_grid',
    'sop',
    'start_of_part',
    'eop',
    'end_of_part',
    'start_of_textblock',
    'end_of_textblock',
    'start_of_abc',
    'end_of_abc',
    'start_of_ly',
    'end_of_ly',
    'start_of_svg',
    'end_of_svg',
    'comment',
    'c',
    'comment_italic',
    'ci',
    'comment_box',
    'cb',
  };

  static bool _matchesInstrumentSelector(
    String rawDirective,
    String? activeInstrument, {
    Set<String>? activeSelectors,
  }) {
    final activeSet = <String>{
      if (activeInstrument != null && activeInstrument.trim().isNotEmpty)
        _normalizeSelectorToken(activeInstrument),
      if (activeSelectors != null)
        for (final s in activeSelectors)
          if (s.trim().isNotEmpty) _normalizeSelectorToken(s),
    };
    if (activeSet.isEmpty) {
      return true;
    }

    final dashIndex = rawDirective.indexOf('-');
    if (dashIndex <= 0 || dashIndex == rawDirective.length - 1) return true;

    final base = rawDirective.substring(0, dashIndex);
    if (!_knownSelectableDirectiveBases.contains(base)) return true;

    var selector = rawDirective.substring(dashIndex + 1);
    var negated = false;
    if (selector.endsWith('!')) {
      negated = true;
      selector = selector.substring(0, selector.length - 1);
    } else if (selector.startsWith('!')) {
      negated = true;
      selector = selector.substring(1);
    }
    if (selector.isEmpty) return true;

    final normalizedSelector = _normalizeSelectorToken(selector);
    final matches = activeSet.contains(normalizedSelector);
    return negated ? !matches : matches;
  }

  static SongDiagramsPlacement _parseDiagramsPlacement(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'off':
      case 'none':
      case 'false':
      case '0':
        return SongDiagramsPlacement.none;
      case 'bottom':
        return SongDiagramsPlacement.bottom;
      case 'right':
        return SongDiagramsPlacement.right;
      default:
        return SongDiagramsPlacement.top;
    }
  }

  static SongFontSizeSpec? parseFontSizeValue(String? raw) =>
      _parseFontSize(raw);

  static int? parseColourValue(String? raw) => _parseColour(raw);

  static SongFontSizeSpec? _parseFontSize(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    if (value.endsWith('%')) {
      final parsed = double.tryParse(
        value.substring(0, value.length - 1).trim(),
      );
      if (parsed == null || parsed <= 0) return null;
      return SongFontSizeSpec(value: parsed, isPercent: true);
    }
    final cleaned = value.toLowerCase().endsWith('pt')
        ? value.substring(0, value.length - 2).trim()
        : value;
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed <= 0) return null;
    return SongFontSizeSpec(value: parsed);
  }

  static int? _parseColour(String? raw) {
    final value = raw?.trim().toLowerCase();
    if (value == null || value.isEmpty) return null;
    final named = _namedColours[value];
    if (named != null) return named;
    if (value.startsWith('#')) {
      final hex = value.substring(1);
      if (hex.length == 3) {
        final expanded = hex.split('').map((c) => '$c$c').join();
        return int.tryParse('FF$expanded', radix: 16);
      }
      if (hex.length == 6) {
        return int.tryParse('FF$hex', radix: 16);
      }
      if (hex.length == 8) {
        return int.tryParse(hex, radix: 16);
      }
    }
    return null;
  }

  static String _sectionLabel(String? value, String fallback) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return fallback;
    final attrMatch = _labelAttributeRegExp.firstMatch(trimmed);
    if (attrMatch != null) {
      final extracted =
          attrMatch.group(1) ?? attrMatch.group(2) ?? attrMatch.group(3) ?? '';
      if (extracted.trim().isNotEmpty) return extracted.trim();
    }
    return trimmed.replaceAll('"', '').replaceAll("'", '').trim();
  }

  static SongChordDefinition? _parseChordDefinition(
    String value,
    Map<String, SongChordDefinition> knownDefinitions,
  ) {
    final tokens = _defineTokenRegExp
        .allMatches(value)
        .map((match) => _stripDefineToken(match.group(0)!))
        .where((token) => token.isNotEmpty)
        .toList(growable: false);
    if (tokens.isEmpty) {
      return null;
    }

    final name = _stripDefineToken(tokens.first);
    var baseFret = 1;
    var diagramEnabled = true;
    String? displayName;
    final frets = <String>[];
    final fingers = <String>[];
    final keys = <int>[];

    var index = 1;
    while (index < tokens.length) {
      final keyword = tokens[index++].toLowerCase();
      switch (keyword) {
        case 'base-fret':
        case 'base_fret':
          if (index < tokens.length) {
            baseFret = int.tryParse(tokens[index++]) ?? baseFret;
          }
          break;
        case 'frets':
          frets.clear();
          index = _collectDefineValues(tokens, index, frets);
          break;
        case 'fingers':
          fingers.clear();
          index = _collectDefineValues(tokens, index, fingers);
          break;
        case 'keys':
          keys.clear();
          while (index < tokens.length &&
              !_defineKeywords.contains(tokens[index].toLowerCase())) {
            final key = int.tryParse(tokens[index++]);
            if (key != null) keys.add(key);
          }
          break;
        case 'copy':
        case 'copyall':
          if (index < tokens.length) {
            final source = knownDefinitions[_stripDefineToken(tokens[index++])];
            if (source != null) {
              baseFret = source.baseFret;
              diagramEnabled = source.diagramEnabled;
              frets
                ..clear()
                ..addAll(source.frets);
              fingers
                ..clear()
                ..addAll(source.fingers);
              keys
                ..clear()
                ..addAll(source.keys);
              if (keyword == 'copyall') {
                displayName = source.displayName;
              }
            }
          }
          break;
        case 'diagram':
          if (index < tokens.length) {
            diagramEnabled = tokens[index++].toLowerCase() != 'off';
          }
          break;
        case 'display':
          if (index < tokens.length) {
            displayName = tokens[index++];
          }
          break;
        case 'format':
          index = tokens.length;
          break;
      }
    }

    return SongChordDefinition(
      name: name,
      displayName: displayName,
      baseFret: baseFret,
      frets: List<String>.unmodifiable(frets),
      fingers: List<String>.unmodifiable(fingers),
      keys: List<int>.unmodifiable(keys),
      diagramEnabled: diagramEnabled,
    );
  }

  static int _collectDefineValues(
    List<String> tokens,
    int index,
    List<String> values,
  ) {
    while (index < tokens.length &&
        !_defineKeywords.contains(tokens[index].toLowerCase())) {
      values.addAll(_splitDefineValue(tokens[index++]));
    }
    return index;
  }

  static List<String> _splitDefineValue(String token) {
    if (!token.contains('-') || _signedIntRegExp.hasMatch(token)) {
      return <String>[token];
    }
    return token
        .split('-')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
  }

  static String _stripDefineToken(String token) {
    if (token.length >= 2 &&
        ((token.startsWith('"') && token.endsWith('"')) ||
            (token.startsWith('\'') && token.endsWith('\'')) ||
            (token.startsWith('[') && token.endsWith(']')))) {
      return token.substring(1, token.length - 1);
    }
    return token;
  }

  static SongChordDefinition transposeChordDefinition(
    SongChordDefinition definition,
    int semitones, {
    TransposedChordDefinitionResolver? resolver,
  }) {
    if (semitones % 12 == 0) {
      return definition;
    }

    final transposedName = transposeChord(definition.name, semitones);
    final transposedDisplayName = definition.displayName == null
        ? null
        : transposeChord(definition.displayName!, semitones);

    if (definition.frets.isEmpty && definition.keys.isNotEmpty) {
      final rawShifted = definition.keys
          .map((key) => key + semitones)
          .toList(growable: false);
      final minKey = rawShifted.reduce(math.min);
      final octaveShift = (minKey / 12).floor() * 12;
      final shiftedKeys = rawShifted
          .map((key) => key - octaveShift)
          .toList(growable: false);
      return SongChordDefinition(
        name: transposedName,
        displayName: transposedDisplayName,
        baseFret: definition.baseFret,
        frets: const <String>[],
        fingers: const <String>[],
        keys: List<int>.unmodifiable(shiftedKeys),
        diagramEnabled: definition.diagramEnabled,
      );
    }

    if (definition.frets.isNotEmpty) {
      if (resolver != null) {
        final resolved = resolver(transposedName, definition);
        if (resolved != null && resolved.hasDiagram) {
          return SongChordDefinition(
            name: transposedName,
            displayName: transposedDisplayName,
            baseFret: resolved.baseFret,
            frets: resolved.frets,
            fingers: resolved.fingers,
            barres: resolved.barres,
            keys: resolved.keys,
            diagramEnabled: definition.diagramEnabled,
          );
        }
      }

      final absFrets = definition.frets
          .map((raw) {
            final value = raw.trim().toLowerCase();
            if (value.isEmpty || value == 'x' || value == 'n' || value == '-1') {
              return null;
            }
            final parsed = int.tryParse(value);
            if (parsed == null || parsed < 0) return null;
            if (parsed == 0) return 0;
            return (definition.baseFret - 1) + parsed;
          })
          .toList(growable: false);

      final nonMuted = absFrets.whereType<int>().toList(growable: false);
      if (nonMuted.isNotEmpty) {
        final minAbs = nonMuted.reduce(math.min);
        final int shift;
        if (semitones < 0 && minAbs + semitones >= 0) {
          shift = semitones;
        } else {
          shift = ((semitones % 12) + 12) % 12;
        }
        final hadOpenShifted =
            shift != 0 && nonMuted.any((fret) => fret == 0);
        final shiftedAbs = absFrets
            .map((fret) => fret == null ? null : fret + shift)
            .toList(growable: false);
        final positiveFrets = shiftedAbs
            .whereType<int>()
            .where((fret) => fret > 0)
            .toList(growable: false);
        final maxAbs = positiveFrets.isEmpty
            ? 0
            : positiveFrets.reduce(math.max);
        final newBaseFret = maxAbs <= 4 ? 1 : positiveFrets.reduce(math.min);
        final newFrets = shiftedAbs
            .map((fret) {
              if (fret == null) return 'x';
              if (fret == 0) return '0';
              return '${fret - newBaseFret + 1}';
            })
            .toList(growable: false);
        final newBarres = definition.barres
            .map((barre) {
              final absBarre = definition.baseFret + barre.relativeFret - 1 + shift;
              return SongChordBarre(
                relativeFret: absBarre - newBaseFret + 1,
                startString: barre.startString,
                endString: barre.endString,
              );
            })
            .where((barre) => barre.relativeFret >= 1)
            .toList(growable: false);
        return SongChordDefinition(
          name: transposedName,
          displayName: transposedDisplayName,
          baseFret: newBaseFret,
          frets: List<String>.unmodifiable(newFrets),
          fingers: hadOpenShifted ? const <String>[] : definition.fingers,
          barres: List<SongChordBarre>.unmodifiable(newBarres),
          keys: definition.keys,
          diagramEnabled: definition.diagramEnabled,
        );
      }
    }

    return SongChordDefinition(
      name: transposedName,
      displayName: transposedDisplayName,
      baseFret: definition.baseFret,
      frets: definition.frets,
      fingers: definition.fingers,
      barres: definition.barres,
      keys: definition.keys,
      diagramEnabled: definition.diagramEnabled,
    );
  }

  static String transposeChord(
    String chord,
    int semitones, {
    bool? preferFlats,
  }) {
    if (semitones % 12 == 0 && preferFlats == null) {
      return chord;
    }

    final trimmed = chord.trim();

    // Polychord syntax: Upper|Lower (transpose both components independently).
    if (trimmed.contains('|')) {
      final parts = trimmed.split('|');
      if (parts.length == 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
        return '${transposeChord(parts[0], semitones, preferFlats: preferFlats)}|${transposeChord(parts[1], semitones, preferFlats: preferFlats)}';
      }
      return chord;
    }

    // Detect slash bass with lastIndexOf('/') while preserving 6/9 chords.
    var rootPart = trimmed;
    String? bassPart;
    final slashIndex = trimmed.lastIndexOf('/');
    if (slashIndex > 0) {
      final isSixNineSlash =
          trimmed[slashIndex - 1] == '6' &&
          trimmed.substring(slashIndex + 1).startsWith('9');
      if (!isSixNineSlash) {
        rootPart = trimmed.substring(0, slashIndex);
        bassPart = trimmed.substring(slashIndex + 1);
      }
    }

    // Disambiguate Cb5 / Fb5 ("C/F major flat-5") from flat-root power chords.
    var disambiguatedFlatFive = false;
    var effectiveRootPart = rootPart;
    if (rootPart.length >= 3 &&
        (rootPart[0] == 'C' ||
            rootPart[0] == 'c' ||
            rootPart[0] == 'F' ||
            rootPart[0] == 'f') &&
        (rootPart[1] == 'b' || rootPart[1] == '♭') &&
        rootPart[2] == '5') {
      disambiguatedFlatFive = true;
      effectiveRootPart = '${rootPart[0]}(b${rootPart.substring(2)})';
    }

    final transposedRoot = _transposeChordRoot(
      effectiveRootPart,
      semitones,
      preferFlats: preferFlats,
    );
    if (transposedRoot == null) {
      return chord;
    }

    final transposedBass = bassPart == null
        ? null
        : _transposeChordRoot(
            bassPart,
            semitones,
            preferFlats: preferFlats,
          );
    var suffix = effectiveRootPart.substring(_rootLength(effectiveRootPart));
    if (disambiguatedFlatFive &&
        (transposedRoot == 'C' || transposedRoot == 'F') &&
        suffix.startsWith('(b5)')) {
      suffix = 'b5${suffix.substring(4)}';
    }

    if (bassPart == null || transposedBass == null) {
      return '$transposedRoot$suffix';
    }

    return '$transposedRoot$suffix/$transposedBass';
  }

  /// Transposes the payload of a `{define: ...}` or `{chord: ...}` directive,
  /// updating the chord name, `display`/`copy`/`copyall` chord names, and
  /// shifting any `base-fret`/`frets` or `keys` definitions consistently.
  static String transposeChordDirectiveValue(
    String value,
    int semitones, {
    bool? preferFlats,
  }) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return value;
    if (semitones % 12 == 0 && preferFlats == null) return value;

    final rawTokens = _defineTokenRegExp
        .allMatches(trimmed)
        .map((m) => m.group(0)!)
        .toList(growable: false);
    if (rawTokens.isEmpty) return value;

    String rewriteChordToken(String raw) {
      final inner = _stripDefineToken(raw);
      if (inner.isEmpty) return raw;
      final transposed = transposeChord(
        inner,
        semitones,
        preferFlats: preferFlats,
      );
      if (raw.length >= 2 &&
          ((raw.startsWith('"') && raw.endsWith('"')) ||
              (raw.startsWith("'") && raw.endsWith("'")))) {
        return '${raw[0]}$transposed${raw[raw.length - 1]}';
      }
      return transposed;
    }

    final parsed = _parseChordDefinition(trimmed, const {});
    final transposedDef = parsed != null && semitones % 12 != 0
        ? transposeChordDefinition(parsed, semitones)
        : parsed;

    final out = <String>[rewriteChordToken(rawTokens.first)];
    var index = 1;
    var wroteBaseFret = false;

    while (index < rawTokens.length) {
      final rawKeyword = rawTokens[index++];
      final keyword = rawKeyword.toLowerCase();
      switch (keyword) {
        case 'base-fret':
        case 'base_fret':
          if (index < rawTokens.length) {
            final originalVal = rawTokens[index++];
            out
              ..add(rawKeyword)
              ..add(transposedDef != null ? '${transposedDef.baseFret}' : originalVal);
            wroteBaseFret = true;
          } else {
            out.add(rawKeyword);
          }
        case 'frets':
          final consumed = <String>[];
          while (index < rawTokens.length &&
              !_defineKeywords.contains(rawTokens[index].toLowerCase())) {
            consumed.add(rawTokens[index++]);
          }
          if (transposedDef != null && transposedDef.frets.isNotEmpty) {
            if (!wroteBaseFret && transposedDef.baseFret > 1) {
              out
                ..add('base-fret')
                ..add('${transposedDef.baseFret}');
              wroteBaseFret = true;
            }
            out
              ..add(rawKeyword)
              ..addAll(transposedDef.frets);
          } else {
            out
              ..add(rawKeyword)
              ..addAll(consumed);
          }
        case 'fingers':
          final consumed = <String>[];
          while (index < rawTokens.length &&
              !_defineKeywords.contains(rawTokens[index].toLowerCase())) {
            consumed.add(rawTokens[index++]);
          }
          if (transposedDef != null &&
              parsed != null &&
              parsed.fingers.isNotEmpty &&
              transposedDef.fingers.isEmpty) {
            // Open strings shifted — omit stale finger numbers.
            break;
          }
          out
            ..add(rawKeyword)
            ..addAll(consumed);
        case 'keys':
          final consumed = <String>[];
          while (index < rawTokens.length &&
              !_defineKeywords.contains(rawTokens[index].toLowerCase())) {
            consumed.add(rawTokens[index++]);
          }
          if (transposedDef != null && transposedDef.keys.isNotEmpty) {
            out
              ..add(rawKeyword)
              ..addAll(transposedDef.keys.map((k) => '$k'));
          } else {
            out
              ..add(rawKeyword)
              ..addAll(consumed);
          }
        case 'display':
        case 'copy':
        case 'copyall':
          out.add(rawKeyword);
          if (index < rawTokens.length) {
            out.add(rewriteChordToken(rawTokens[index++]));
          }
        default:
          out.add(rawKeyword);
      }
    }
    return out.join(' ');
  }

  static String? _transposeChordRoot(
    String note,
    int semitones, {
    bool? preferFlats,
  }) {
    final parsed = _noteRegExp.firstMatch(note);
    if (parsed == null) {
      return null;
    }

    final base = '${parsed.group(1)!}${parsed.group(2) ?? ''}';
    final noteIndex = _noteIndex(base);
    if (noteIndex == null) {
      return null;
    }

    final useFlats = preferFlats ?? base.contains('b');
    final transposedIndex = (noteIndex + semitones) % 12;
    final normalizedIndex = transposedIndex < 0
        ? transposedIndex + 12
        : transposedIndex;
    return useFlats
        ? _flatNotes[normalizedIndex]
        : _sharpNotes[normalizedIndex];
  }

  static int _rootLength(String chord) {
    final parsed = _noteRegExp.firstMatch(chord);
    if (parsed == null) {
      return 0;
    }

    return '${parsed.group(1)!}${parsed.group(2) ?? ''}'.length;
  }

  static int? _noteIndex(String note) {
    final sharpIndex = _sharpNotes.indexOf(note);
    if (sharpIndex != -1) {
      return sharpIndex;
    }

    final flatIndex = _flatNotes.indexOf(note);
    if (flatIndex != -1) {
      return flatIndex;
    }
    return switch (note) {
      'Cb' => 11,
      'Fb' => 4,
      'E#' => 5,
      'B#' => 0,
      _ => null,
    };
  }
}

class _SongSectionBuilder {
  _SongSectionBuilder()
    : _label = null,
      _type = SongSectionType.freeform,
      _isDefaultLabel = false;

  SongSectionType _type;
  String? _label;
  bool _isDefaultLabel;
  final List<SongLine> _lines = <SongLine>[];

  bool get hasLines => _lines.isNotEmpty;

  void reset({
    SongSectionType type = SongSectionType.freeform,
    String? label,
    bool isDefaultLabel = false,
  }) {
    _type = type;
    _label = label;
    _isDefaultLabel = isDefaultLabel;
    _lines.clear();
  }

  void addLine(SongLine line) {
    _lines.add(line);
  }

  SongSection? build() {
    while (_lines.isNotEmpty && _lines.last.isBlank) {
      _lines.removeLast();
    }
    if (_lines.isEmpty) {
      return null;
    }

    return SongSection(
      type: _type,
      label: _label,
      isDefaultLabel: _isDefaultLabel,
      lines: List<SongLine>.unmodifiable(_lines),
    );
  }
}

class _SongFormatterLineParser {
  static final RegExp _chordTokenRegExp = RegExp(r'\[([^\]]+)\]');

  static _ParsedLine parseLine(
    String rawLine, {
    required int transposeSemitones,
  }) {
    final matches = _chordTokenRegExp
        .allMatches(rawLine)
        .toList(growable: false);
    if (matches.isEmpty) {
      return parsePlainText(rawLine);
    }

    final segments = <SongLineSegment>[];
    var cursor = 0;

    for (var index = 0; index < matches.length; index++) {
      final match = matches[index];
      final chord = match.group(1)?.trim();
      if (chord == null || chord.isEmpty) {
        continue;
      }

      final lyricEnd = index + 1 < matches.length
          ? matches[index + 1].start
          : rawLine.length;
      final leadingText = rawLine.substring(cursor, match.start);
      final lyricText = rawLine.substring(match.end, lyricEnd);

      if (segments.isEmpty && leadingText.isNotEmpty) {
        segments.add(SongLineSegment(lyric: leadingText));
      }

      segments.add(
        SongLineSegment(
          chord: SongFormatter.transposeChord(chord, transposeSemitones),
          lyric: lyricText,
        ),
      );

      cursor = lyricEnd;
    }

    if (segments.isEmpty) {
      return parsePlainText(rawLine);
    }

    if (cursor < rawLine.length) {
      final trailingText = rawLine.substring(cursor);
      if (trailingText.isNotEmpty) {
        final lastSegment = segments.removeLast();
        segments.add(
          SongLineSegment(
            chord: lastSegment.chord,
            lyric: '${lastSegment.lyric}$trailingText',
          ),
        );
      }
    }

    return _ParsedLine(
      line: SongLine(segments: List<SongLineSegment>.unmodifiable(segments)),
      hasChords: segments.any((segment) => segment.chord != null),
      hasWrappedDirective: false,
    );
  }

  static _ParsedLine parsePlainText(String rawLine) {
    return _ParsedLine(
      line: SongLine(
        segments: List<SongLineSegment>.unmodifiable(<SongLineSegment>[
          SongLineSegment(lyric: rawLine),
        ]),
      ),
      hasChords: false,
      hasWrappedDirective: false,
    );
  }
}

class _ParsedLine {
  const _ParsedLine({
    required this.line,
    required this.hasChords,
    required this.hasWrappedDirective,
  });

  final SongLine line;
  final bool hasChords;
  final bool hasWrappedDirective;
}
