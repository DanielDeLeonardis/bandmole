import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';

enum ChordProDirectiveCategory {
  metadata,
  sections,
  formatting,
  chordsAndDiagrams,
  stylingAndLayout,
  delegated,
  custom,
}

class ChordProDirectiveSpec {
  const ChordProDirectiveSpec({
    required this.name,
    required this.category,
    required this.description,
    this.aliases = const <String>[],
    this.closingName,
    this.defaultValue,
    this.takesValue = true,
  });

  final String name;
  final List<String> aliases;
  final ChordProDirectiveCategory category;
  final String description;
  final String? closingName;
  final String? defaultValue;
  final bool takesValue;

  bool get isPaired => closingName != null;

  ChordProInsertTemplate insertTemplate({String lineEnding = '\n'}) {
    if (closingName != null) {
      final open = '{$name}$lineEnding';
      return ChordProInsertTemplate(
        '$open$lineEnding{$closingName}',
        cursorOffset: open.length,
        directiveName: name,
      );
    }
    if (!takesValue) {
      return ChordProInsertTemplate('{$name}', directiveName: name);
    }
    if (defaultValue != null) {
      final prefix = '{$name: ';
      return ChordProInsertTemplate(
        '$prefix$defaultValue}',
        cursorOffset: prefix.length,
        directiveName: name,
      );
    }
    final prefix = '{$name: ';
    return ChordProInsertTemplate(
      '$prefix}',
      cursorOffset: prefix.length,
      directiveName: name,
    );
  }

  String tooltipText() {
    final aliasSuffix = aliases.isEmpty ? '' : ' (${aliases.join(', ')})';
    final templatePreview = insertTemplate().text.replaceAll('\n', ' ');
    return '$name$aliasSuffix — $description\n$templatePreview';
  }

  bool matchesQuery(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (name.contains(q)) return true;
    if (aliases.any((a) => a.contains(q))) return true;
    if (description.toLowerCase().contains(q)) return true;
    return false;
  }
}

/// Complete ChordPro 6.101 directive catalog with category metadata, aliases,
/// descriptions, smart insertion templates, and diatonic key-chord helpers.
class ChordProDirectiveCatalog {
  const ChordProDirectiveCatalog._();

  static const List<ChordProDirectiveSpec> builtInSpecs =
      <ChordProDirectiveSpec>[
        // Preamble & Sections
        ChordProDirectiveSpec(
          name: 'new_song',
          aliases: ['ns'],
          category: ChordProDirectiveCategory.sections,
          description: 'Start a new song within a multi-song ChordPro file',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'start_of_verse',
          aliases: ['sov'],
          category: ChordProDirectiveCategory.sections,
          description: 'Begin a verse section block',
          closingName: 'end_of_verse',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_verse',
          aliases: ['eov'],
          category: ChordProDirectiveCategory.sections,
          description: 'Close the current verse section',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'start_of_chorus',
          aliases: ['soc'],
          category: ChordProDirectiveCategory.sections,
          description: 'Begin a chorus section block',
          closingName: 'end_of_chorus',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_chorus',
          aliases: ['eoc'],
          category: ChordProDirectiveCategory.sections,
          description: 'Close the current chorus section',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'chorus',
          category: ChordProDirectiveCategory.sections,
          description: 'Recall the most recently defined chorus',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'start_of_bridge',
          aliases: ['sob'],
          category: ChordProDirectiveCategory.sections,
          description: 'Begin a bridge section block',
          closingName: 'end_of_bridge',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_bridge',
          aliases: ['eob'],
          category: ChordProDirectiveCategory.sections,
          description: 'Close the current bridge section',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'start_of_intro',
          category: ChordProDirectiveCategory.sections,
          description: 'Begin an intro section block',
          closingName: 'end_of_intro',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_intro',
          category: ChordProDirectiveCategory.sections,
          description: 'Close the current intro section',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'start_of_outro',
          category: ChordProDirectiveCategory.sections,
          description: 'Begin an outro section block',
          closingName: 'end_of_outro',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_outro',
          category: ChordProDirectiveCategory.sections,
          description: 'Close the current outro section',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'start_of_part',
          aliases: ['sop'],
          category: ChordProDirectiveCategory.sections,
          description: 'Begin a named song part (e.g. Solo, Pre-Chorus)',
          closingName: 'end_of_part',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_part',
          aliases: ['eop'],
          category: ChordProDirectiveCategory.sections,
          description: 'Close the current named song part',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'start_of_tab',
          aliases: ['sot'],
          category: ChordProDirectiveCategory.sections,
          description: 'Begin a monospace tablature block',
          closingName: 'end_of_tab',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_tab',
          aliases: ['eot'],
          category: ChordProDirectiveCategory.sections,
          description: 'Close the current tablature block',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'start_of_grid',
          aliases: ['sog'],
          category: ChordProDirectiveCategory.sections,
          description: 'Begin a chord grid section',
          closingName: 'end_of_grid',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_grid',
          aliases: ['eog'],
          category: ChordProDirectiveCategory.sections,
          description: 'Close the current chord grid section',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'start_of_textblock',
          category: ChordProDirectiveCategory.sections,
          description: 'Begin a formatted plain text block',
          closingName: 'end_of_textblock',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_textblock',
          category: ChordProDirectiveCategory.sections,
          description: 'Close the current text block',
          takesValue: false,
        ),

        // Metadata
        ChordProDirectiveSpec(
          name: 'title',
          aliases: ['t'],
          category: ChordProDirectiveCategory.metadata,
          description: 'Song title',
        ),
        ChordProDirectiveSpec(
          name: 'sorttitle',
          category: ChordProDirectiveCategory.metadata,
          description: 'Alternate song title used for alphabetical sorting',
        ),
        ChordProDirectiveSpec(
          name: 'subtitle',
          aliases: ['st'],
          category: ChordProDirectiveCategory.metadata,
          description: 'Song subtitle or secondary heading',
        ),
        ChordProDirectiveSpec(
          name: 'artist',
          category: ChordProDirectiveCategory.metadata,
          description: 'Performing artist or band',
        ),
        ChordProDirectiveSpec(
          name: 'sortartist',
          category: ChordProDirectiveCategory.metadata,
          description: 'Alternate artist name used for sorting',
        ),
        ChordProDirectiveSpec(
          name: 'composer',
          category: ChordProDirectiveCategory.metadata,
          description: 'Music composer (repeatable)',
        ),
        ChordProDirectiveSpec(
          name: 'lyricist',
          category: ChordProDirectiveCategory.metadata,
          description: 'Lyrics author (repeatable)',
        ),
        ChordProDirectiveSpec(
          name: 'arranger',
          category: ChordProDirectiveCategory.metadata,
          description: 'Song arranger',
        ),
        ChordProDirectiveSpec(
          name: 'copyright',
          category: ChordProDirectiveCategory.metadata,
          description: 'Copyright or publisher notice',
        ),
        ChordProDirectiveSpec(
          name: 'album',
          category: ChordProDirectiveCategory.metadata,
          description: 'Album or release title',
        ),
        ChordProDirectiveSpec(
          name: 'year',
          category: ChordProDirectiveCategory.metadata,
          description: 'Release year',
        ),
        ChordProDirectiveSpec(
          name: 'key',
          category: ChordProDirectiveCategory.metadata,
          description: 'Musical key of the song (e.g. G, Am)',
        ),
        ChordProDirectiveSpec(
          name: 'time',
          category: ChordProDirectiveCategory.metadata,
          description: 'Time signature (e.g. 4/4, 6/8)',
          defaultValue: '4/4',
        ),
        ChordProDirectiveSpec(
          name: 'tempo',
          category: ChordProDirectiveCategory.metadata,
          description: 'Tempo in beats per minute (BPM)',
        ),
        ChordProDirectiveSpec(
          name: 'duration',
          category: ChordProDirectiveCategory.metadata,
          description: 'Song length (e.g. 3:45)',
        ),
        ChordProDirectiveSpec(
          name: 'capo',
          category: ChordProDirectiveCategory.metadata,
          description: 'Capo fret position',
        ),
        ChordProDirectiveSpec(
          name: 'tag',
          category: ChordProDirectiveCategory.metadata,
          description: 'Searchable tag or category label',
        ),
        ChordProDirectiveSpec(
          name: 'meta',
          category: ChordProDirectiveCategory.metadata,
          description: 'Define arbitrary metadata key/value for %{key} interpolation',
          defaultValue: 'key value',
        ),

        // Formatting & Page Flow
        ChordProDirectiveSpec(
          name: 'comment',
          aliases: ['c'],
          category: ChordProDirectiveCategory.formatting,
          description: 'Insert a highlighted performance note or cue',
        ),
        ChordProDirectiveSpec(
          name: 'comment_italic',
          aliases: ['ci'],
          category: ChordProDirectiveCategory.formatting,
          description: 'Insert an italic comment note',
        ),
        ChordProDirectiveSpec(
          name: 'comment_box',
          aliases: ['cb'],
          category: ChordProDirectiveCategory.formatting,
          description: 'Insert a boxed callout comment',
        ),
        ChordProDirectiveSpec(
          name: 'highlight',
          category: ChordProDirectiveCategory.formatting,
          description: 'Insert an emphasized callout line',
        ),
        ChordProDirectiveSpec(
          name: 'image',
          category: ChordProDirectiveCategory.formatting,
          description: 'Embed a relative-path image from inside your song library',
          defaultValue: 'src="diagram.png"',
        ),
        ChordProDirectiveSpec(
          name: 'new_page',
          aliases: ['np'],
          category: ChordProDirectiveCategory.formatting,
          description: 'Insert a logical page break divider',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'new_physical_page',
          aliases: ['npp'],
          category: ChordProDirectiveCategory.formatting,
          description: 'Insert a physical page break divider',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'column_break',
          aliases: ['colb'],
          category: ChordProDirectiveCategory.formatting,
          description: 'Insert a column break divider',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'columns',
          aliases: ['col'],
          category: ChordProDirectiveCategory.formatting,
          description: 'Request number of layout columns',
          defaultValue: '2',
        ),
        ChordProDirectiveSpec(
          name: 'pagetype',
          category: ChordProDirectiveCategory.formatting,
          description: 'Set target paper size (e.g. a4, letter)',
          defaultValue: 'a4',
        ),
        ChordProDirectiveSpec(
          name: 'titles',
          category: ChordProDirectiveCategory.formatting,
          description: 'Align song titles (left, center, flush)',
          defaultValue: 'left',
        ),

        // Chords, Diagrams & Transposition
        ChordProDirectiveSpec(
          name: 'define',
          category: ChordProDirectiveCategory.chordsAndDiagrams,
          description: 'Define custom chord fingering, frets, fingers, or keys',
          defaultValue: 'C base-fret 1 frets x 3 2 0 1 0',
        ),
        ChordProDirectiveSpec(
          name: 'chord',
          category: ChordProDirectiveCategory.chordsAndDiagrams,
          description: 'Render an inline chord diagram',
          defaultValue: 'C base-fret 1 frets x 3 2 0 1 0',
        ),
        ChordProDirectiveSpec(
          name: 'diagrams',
          category: ChordProDirectiveCategory.chordsAndDiagrams,
          description: 'Control chord diagram placement (top, bottom, right, off)',
          defaultValue: 'top',
        ),
        ChordProDirectiveSpec(
          name: 'transpose',
          category: ChordProDirectiveCategory.chordsAndDiagrams,
          description: 'Transpose following chords by semitones',
          defaultValue: '2',
        ),

        // Styling & Layout (Fonts, Sizes, Colours)
        ChordProDirectiveSpec(
          name: 'textfont',
          aliases: ['tf'],
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set lyric body font family',
        ),
        ChordProDirectiveSpec(
          name: 'textsize',
          aliases: ['ts'],
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set lyric body font size (pt or %)',
          defaultValue: '100%',
        ),
        ChordProDirectiveSpec(
          name: 'textcolour',
          aliases: ['tc', 'textcolor'],
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set lyric body text colour',
          defaultValue: '#ffffff',
        ),
        ChordProDirectiveSpec(
          name: 'chordfont',
          aliases: ['cf'],
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set chord label font family',
        ),
        ChordProDirectiveSpec(
          name: 'chordsize',
          aliases: ['cs'],
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set chord label font size (pt or %)',
          defaultValue: '100%',
        ),
        ChordProDirectiveSpec(
          name: 'chordcolour',
          aliases: ['cc', 'chordcolor'],
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set chord label colour',
          defaultValue: '#1565c0',
        ),
        ChordProDirectiveSpec(
          name: 'titlefont',
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set song title font family',
        ),
        ChordProDirectiveSpec(
          name: 'titlesize',
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set song title font size',
          defaultValue: '28',
        ),
        ChordProDirectiveSpec(
          name: 'titlecolour',
          aliases: ['titlecolor'],
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set song title colour',
          defaultValue: '#ffffff',
        ),
        ChordProDirectiveSpec(
          name: 'tabfont',
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set tablature section font family',
        ),
        ChordProDirectiveSpec(
          name: 'tabsize',
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set tablature section font size',
          defaultValue: '90%',
        ),
        ChordProDirectiveSpec(
          name: 'tabcolour',
          aliases: ['tabcolor'],
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set tablature section colour',
        ),
        ChordProDirectiveSpec(
          name: 'gridfont',
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set chord grid section font family',
        ),
        ChordProDirectiveSpec(
          name: 'gridsize',
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set chord grid section font size',
          defaultValue: '100%',
        ),
        ChordProDirectiveSpec(
          name: 'gridcolour',
          aliases: ['gridcolor'],
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set chord grid section colour',
        ),
        ChordProDirectiveSpec(
          name: 'footerfont',
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set footer/copyright font family',
        ),
        ChordProDirectiveSpec(
          name: 'footersize',
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set footer/copyright font size',
          defaultValue: '80%',
        ),
        ChordProDirectiveSpec(
          name: 'footercolour',
          aliases: ['footercolor'],
          category: ChordProDirectiveCategory.stylingAndLayout,
          description: 'Set footer/copyright colour',
        ),

        // Delegated Environments
        ChordProDirectiveSpec(
          name: 'start_of_abc',
          category: ChordProDirectiveCategory.delegated,
          description: 'Begin an offline ABC music notation block',
          closingName: 'end_of_abc',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_abc',
          category: ChordProDirectiveCategory.delegated,
          description: 'Close the current ABC notation block',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'start_of_ly',
          category: ChordProDirectiveCategory.delegated,
          description: 'Begin an offline LilyPond notation block',
          closingName: 'end_of_ly',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_ly',
          category: ChordProDirectiveCategory.delegated,
          description: 'Close the current LilyPond block',
          takesValue: false,
        ),
        ChordProDirectiveSpec(
          name: 'start_of_svg',
          category: ChordProDirectiveCategory.delegated,
          description: 'Begin an inline offline SVG graphic block',
          closingName: 'end_of_svg',
        ),
        ChordProDirectiveSpec(
          name: 'end_of_svg',
          category: ChordProDirectiveCategory.delegated,
          description: 'Close the current SVG block',
          takesValue: false,
        ),

        // BandMole Custom Directives
        ChordProDirectiveSpec(
          name: 'scroll_speed',
          aliases: ['x_scroll_speed'],
          category: ChordProDirectiveCategory.custom,
          description: 'BandMole auto-scroll speed (1–99)',
          defaultValue: '5',
        ),
      ];

  static const List<String> defaultPinnedDirectives = <String>[
    'title',
    'key',
    'start_of_verse',
    'start_of_chorus',
    'comment',
    'scroll_speed',
  ];

  static final Map<String, ChordProDirectiveSpec> _byNameOrAlias = () {
    final map = <String, ChordProDirectiveSpec>{};
    for (final spec in builtInSpecs) {
      map[spec.name] = spec;
      for (final alias in spec.aliases) {
        map[alias] = spec;
      }
    }
    return Map<String, ChordProDirectiveSpec>.unmodifiable(map);
  }();

  static final Set<String> canonicalNames = Set<String>.unmodifiable(
    builtInSpecs.map((spec) => spec.name),
  );

  static final Set<String> allAliases = Set<String>.unmodifiable(
    builtInSpecs.expand((spec) => spec.aliases),
  );

  static ChordProDirectiveSpec? lookup(String rawName) {
    return _byNameOrAlias[rawName.trim().toLowerCase()];
  }

  static bool isBuiltIn(String rawName) {
    return _byNameOrAlias.containsKey(rawName.trim().toLowerCase());
  }

  static List<ChordProDirectiveSpec> specsForCategory(
    ChordProDirectiveCategory category, {
    Iterable<String> customNames = const <String>[],
  }) {
    final builtIns = builtInSpecs
        .where((spec) => spec.category == category)
        .toList();
    if (category != ChordProDirectiveCategory.custom) {
      return builtIns;
    }
    final seen = builtIns.map((spec) => spec.name).toSet();
    for (final custom in customNames) {
      final normalized = custom.trim().toLowerCase();
      if (normalized.isNotEmpty && seen.add(normalized)) {
        builtIns.add(
          ChordProDirectiveSpec(
            name: normalized,
            category: ChordProDirectiveCategory.custom,
            description: 'Custom ChordPro directive',
          ),
        );
      }
    }
    return builtIns;
  }

  static List<ChordProDirectiveSpec> allSpecs({
    Iterable<String> customNames = const <String>[],
  }) {
    final result = List<ChordProDirectiveSpec>.from(builtInSpecs);
    final seen = result.map((s) => s.name).toSet();
    for (final custom in customNames) {
      final normalized = custom.trim().toLowerCase();
      if (normalized.isNotEmpty && seen.add(normalized)) {
        result.add(
          ChordProDirectiveSpec(
            name: normalized,
            category: ChordProDirectiveCategory.custom,
            description: 'Custom ChordPro directive',
          ),
        );
      }
    }
    return result;
  }

  static const List<String> _diatonicLetters = <String>[
    'C',
    'D',
    'E',
    'F',
    'G',
    'A',
    'B',
  ];

  static const List<int> _naturalPitches = <int>[0, 2, 4, 5, 7, 9, 11];

  /// Returns the 7 enharmonically spelled diatonic triads for [rawKey]
  /// (e.g. `G` -> `[G, Am, Bm, C, D, Em, F#dim]`,
  /// `F#` -> `[F#, G#m, A#m, B, C#, D#m, E#dim]`,
  /// `Gb` -> `[Gb, Abm, Bbm, Cb, Db, Ebm, Fdim]`,
  /// `Am` -> `[Am, Bdim, C, Dm, Em, F, G]`).
  static List<String> diatonicChordsForKey(String? rawKey) {
    final trimmed = rawKey?.trim();
    if (trimmed == null || trimmed.isEmpty) return const <String>[];
    final match = RegExp(
      r'^([A-Ga-g])([#b♯♭]?)(m|min|minor|maj|major)?$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (match == null) return const <String>[];

    final letter = match.group(1)!.toUpperCase();
    final rootLetterIndex = _diatonicLetters.indexOf(letter);
    if (rootLetterIndex < 0) return const <String>[];

    final accRaw = match.group(2) ?? '';
    final rootAccDelta = (accRaw == '#' || accRaw == '♯')
        ? 1
        : (accRaw == 'b' || accRaw == '♭')
        ? -1
        : 0;
    final rootPitch =
        (_naturalPitches[rootLetterIndex] + rootAccDelta + 12) % 12;

    final quality = (match.group(3) ?? '').toLowerCase();
    final isMinor = quality == 'm' || quality == 'min' || quality == 'minor';

    final intervals = isMinor
        ? const <int>[0, 2, 3, 5, 7, 8, 10]
        : const <int>[0, 2, 4, 5, 7, 9, 11];
    final suffixes = isMinor
        ? const <String>['m', 'dim', '', 'm', 'm', '', '']
        : const <String>['', 'm', 'm', '', '', 'm', 'dim'];

    return List<String>.generate(7, (i) {
      final letterIdx = (rootLetterIndex + i) % 7;
      final targetPitch = (rootPitch + intervals[i]) % 12;
      final rawDiff = (targetPitch - _naturalPitches[letterIdx] + 12) % 12;
      final signedDiff = rawDiff > 6 ? rawDiff - 12 : rawDiff;
      final accidental = switch (signedDiff) {
        1 => '#',
        2 => '##',
        -1 => 'b',
        -2 => 'bb',
        _ => '',
      };
      return '${_diatonicLetters[letterIdx]}$accidental${suffixes[i]}';
    }, growable: false);
  }
}
