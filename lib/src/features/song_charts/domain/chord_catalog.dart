import 'package:bandmole/src/features/song_charts/domain/chord_name_formatter.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';

/// Semantic categories for the chord catalog and shorthand reference dialog.
enum ChordCategory {
  triads('triads'),
  diminished('diminished'),
  augmentedAndAlteredFifths('augmented_altered_fifths'),
  seventhsAndSixths('sevenths_sixths'),
  extended('extended'),
  suspendedAndAdded('suspended_added'),
  inversionsAndSlash('inversions_slash'),
  polychords('polychords');

  const ChordCategory(this.id);

  final String id;
}

/// A searchable entry in the structured chord catalog.
class ChordCatalogEntry {
  const ChordCatalogEntry({
    required this.symbol,
    required this.fullName,
    required this.intervalFormula,
    required this.category,
    this.aliases = const <String>[],
  });

  final String symbol;
  final String fullName;
  final String intervalFormula;
  final ChordCategory category;
  final List<String> aliases;

  String get _symbolLower => symbol.toLowerCase();
  String get _fullNameLower => fullName.toLowerCase();
}

/// Reference row rendered in the Chord Notation & Shorthand Help dialog.
class ChordShorthandEntry {
  const ChordShorthandEntry({
    required this.category,
    required this.fullName,
    required this.primaryShorthand,
    required this.acceptedAliases,
    required this.example,
    required this.intervals,
  });

  final ChordCategory category;
  final String fullName;
  final String primaryShorthand;
  final List<String> acceptedAliases;
  final String example;
  final String intervals;
}

class _QualitySpec {
  const _QualitySpec({
    required this.suffix,
    required this.category,
    this.aliases = const <String>[],
  });

  final String suffix;
  final ChordCategory category;
  final List<String> aliases;
}

/// Structured catalog of roots × chord qualities, inversions, and polychords
/// powering instant searchable chord suggestions and the shorthand help sheet.
class ChordCatalog {
  const ChordCatalog._();

  static const List<String> _roots = <String>[
    'C',
    'C#',
    'Db',
    'D',
    'D#',
    'Eb',
    'E',
    'F',
    'F#',
    'Gb',
    'G',
    'G#',
    'Ab',
    'A',
    'A#',
    'Bb',
    'B',
  ];

  static const List<_QualitySpec> _qualitySpecs = <_QualitySpec>[
    // Triads
    _QualitySpec(
      suffix: '',
      category: ChordCategory.triads,
      aliases: <String>['maj', 'M'],
    ),
    _QualitySpec(
      suffix: 'm',
      category: ChordCategory.triads,
      aliases: <String>['min', '-'],
    ),
    _QualitySpec(
      suffix: '5',
      category: ChordCategory.triads,
      aliases: <String>['power'],
    ),
    _QualitySpec(
      suffix: '(no3)',
      category: ChordCategory.triads,
      aliases: <String>['no3'],
    ),
    _QualitySpec(
      suffix: '(no5)',
      category: ChordCategory.triads,
      aliases: <String>['no5'],
    ),

    // Diminished & Half-Diminished
    _QualitySpec(
      suffix: 'dim',
      category: ChordCategory.diminished,
      aliases: <String>['°', 'o'],
    ),
    _QualitySpec(
      suffix: 'dim7',
      category: ChordCategory.diminished,
      aliases: <String>['°7', 'o7'],
    ),
    _QualitySpec(
      suffix: 'dim(maj7)',
      category: ChordCategory.diminished,
      aliases: <String>['°maj7', 'dimmaj7'],
    ),
    _QualitySpec(
      suffix: 'm7b5',
      category: ChordCategory.diminished,
      aliases: <String>['ø', 'ø7', 'm7-5'],
    ),

    // Augmented & Altered 5ths
    _QualitySpec(
      suffix: '(b5)',
      category: ChordCategory.augmentedAndAlteredFifths,
      aliases: <String>['b5', '-5', 'dim5'],
    ),
    _QualitySpec(
      suffix: '7b5',
      category: ChordCategory.augmentedAndAlteredFifths,
      aliases: <String>['7-5', '7dim5'],
    ),
    _QualitySpec(
      suffix: '9b5',
      category: ChordCategory.augmentedAndAlteredFifths,
      aliases: <String>['9-5', '9dim5'],
    ),
    _QualitySpec(
      suffix: 'maj7b5',
      category: ChordCategory.augmentedAndAlteredFifths,
      aliases: <String>['maj7-5', 'Δ7b5'],
    ),
    _QualitySpec(
      suffix: 'aug',
      category: ChordCategory.augmentedAndAlteredFifths,
      aliases: <String>['+'],
    ),
    _QualitySpec(
      suffix: '7#5',
      category: ChordCategory.augmentedAndAlteredFifths,
      aliases: <String>['7+5', 'aug7', '+7'],
    ),
    _QualitySpec(
      suffix: 'maj7#5',
      category: ChordCategory.augmentedAndAlteredFifths,
      aliases: <String>['maj7+5', 'Δ7#5'],
    ),
    _QualitySpec(
      suffix: '9#5',
      category: ChordCategory.augmentedAndAlteredFifths,
      aliases: <String>['9+5'],
    ),
    _QualitySpec(
      suffix: '7#5#9',
      category: ChordCategory.augmentedAndAlteredFifths,
      aliases: <String>['7+5+9'],
    ),
    _QualitySpec(
      suffix: '7#5b9',
      category: ChordCategory.augmentedAndAlteredFifths,
      aliases: <String>['7+5-9'],
    ),

    // Sevenths & Sixths
    _QualitySpec(
      suffix: '7',
      category: ChordCategory.seventhsAndSixths,
      aliases: <String>['dom7'],
    ),
    _QualitySpec(
      suffix: 'm7',
      category: ChordCategory.seventhsAndSixths,
      aliases: <String>['min7', '-7'],
    ),
    _QualitySpec(
      suffix: 'maj7',
      category: ChordCategory.seventhsAndSixths,
      aliases: <String>['Δ7', 'M7'],
    ),
    _QualitySpec(
      suffix: 'mMaj7',
      category: ChordCategory.seventhsAndSixths,
      aliases: <String>['m(maj7)', 'minmaj7', 'mΔ7'],
    ),
    _QualitySpec(
      suffix: '6',
      category: ChordCategory.seventhsAndSixths,
      aliases: <String>['maj6'],
    ),
    _QualitySpec(
      suffix: 'm6',
      category: ChordCategory.seventhsAndSixths,
      aliases: <String>['min6'],
    ),
    _QualitySpec(
      suffix: '6/9',
      category: ChordCategory.seventhsAndSixths,
      aliases: <String>['69'],
    ),
    _QualitySpec(
      suffix: 'm6/9',
      category: ChordCategory.seventhsAndSixths,
      aliases: <String>['min6/9'],
    ),
    _QualitySpec(
      suffix: '6add9',
      category: ChordCategory.seventhsAndSixths,
      aliases: <String>['6ad9'],
    ),
    _QualitySpec(
      suffix: 'm6add9',
      category: ChordCategory.seventhsAndSixths,
      aliases: <String>['m6ad9'],
    ),

    // Extended (9, 11, 13 & Altered Dominants)
    _QualitySpec(suffix: '9', category: ChordCategory.extended),
    _QualitySpec(
      suffix: 'm9',
      category: ChordCategory.extended,
      aliases: <String>['min9', '-9'],
    ),
    _QualitySpec(
      suffix: 'maj9',
      category: ChordCategory.extended,
      aliases: <String>['Δ9', 'M9'],
    ),
    _QualitySpec(suffix: '11', category: ChordCategory.extended),
    _QualitySpec(
      suffix: 'm11',
      category: ChordCategory.extended,
      aliases: <String>['min11'],
    ),
    _QualitySpec(
      suffix: 'maj11',
      category: ChordCategory.extended,
      aliases: <String>['Δ11'],
    ),
    _QualitySpec(suffix: '13', category: ChordCategory.extended),
    _QualitySpec(
      suffix: 'm13',
      category: ChordCategory.extended,
      aliases: <String>['min13'],
    ),
    _QualitySpec(
      suffix: 'maj13',
      category: ChordCategory.extended,
      aliases: <String>['Δ13'],
    ),
    _QualitySpec(suffix: '7alt', category: ChordCategory.extended),
    _QualitySpec(
      suffix: '7b9',
      category: ChordCategory.extended,
      aliases: <String>['7-9'],
    ),
    _QualitySpec(
      suffix: '7#9',
      category: ChordCategory.extended,
      aliases: <String>['7+9'],
    ),
    _QualitySpec(
      suffix: '7#11',
      category: ChordCategory.extended,
      aliases: <String>['7+11'],
    ),
    _QualitySpec(
      suffix: 'maj7#11',
      category: ChordCategory.extended,
      aliases: <String>['Δ7#11'],
    ),
    _QualitySpec(
      suffix: '7b13',
      category: ChordCategory.extended,
      aliases: <String>['7-13'],
    ),
    _QualitySpec(suffix: '7b5b9', category: ChordCategory.extended),
    _QualitySpec(suffix: '9#11', category: ChordCategory.extended),
    _QualitySpec(suffix: 'maj9#11', category: ChordCategory.extended),

    // Suspended & Added
    _QualitySpec(
      suffix: 'sus2',
      category: ChordCategory.suspendedAndAdded,
      aliases: <String>['2'],
    ),
    _QualitySpec(
      suffix: 'sus4',
      category: ChordCategory.suspendedAndAdded,
      aliases: <String>['sus', '4'],
    ),
    _QualitySpec(
      suffix: '7sus4',
      category: ChordCategory.suspendedAndAdded,
      aliases: <String>['7sus'],
    ),
    _QualitySpec(suffix: '9sus4', category: ChordCategory.suspendedAndAdded),
    _QualitySpec(suffix: '13sus4', category: ChordCategory.suspendedAndAdded),
    _QualitySpec(
      suffix: 'add2',
      category: ChordCategory.suspendedAndAdded,
      aliases: <String>['ad2'],
    ),
    _QualitySpec(
      suffix: 'add4',
      category: ChordCategory.suspendedAndAdded,
      aliases: <String>['ad4'],
    ),
    _QualitySpec(
      suffix: 'add9',
      category: ChordCategory.suspendedAndAdded,
      aliases: <String>['ad9'],
    ),
    _QualitySpec(
      suffix: 'madd9',
      category: ChordCategory.suspendedAndAdded,
      aliases: <String>['mad9'],
    ),
    _QualitySpec(
      suffix: 'add11',
      category: ChordCategory.suspendedAndAdded,
      aliases: <String>['ad11'],
    ),
    _QualitySpec(
      suffix: 'add13',
      category: ChordCategory.suspendedAndAdded,
      aliases: <String>['ad13'],
    ),
  ];

  static const List<String> _featuredInversions = <String>[
    'C/E',
    'C/G',
    'D/F#',
    'G/B',
    'G7/B',
    'G7/D',
    'G7/F',
    'F/A',
    'F/C',
    'Am/C',
    'Am/E',
    'Am/G',
    'Dm/F',
    'Em/G',
    'E/G#',
  ];

  static const List<String> _featuredPolychords = <String>[
    'D|C',
    'F#m|G',
    'Eb|C7',
    'G|F',
    'E|D',
    'Bm|C',
    'Dm|C',
    'A|G',
  ];

  static const List<String> _defaultSuggestions = <String>[
    'C',
    'G',
    'D',
    'Am',
    'Em',
    'F',
    'A7',
    'Dm7',
    'Cmaj7',
    'Bm7b5',
    'F6add9',
    'G7b5',
    'C/E',
    'D|C',
  ];

  static List<ChordCatalogEntry>? _cachedEntries;

  /// Full pre-built catalog (> 950 chord combinations plus curated inversions
  /// and polychords).
  static List<ChordCatalogEntry> get entries {
    final existing = _cachedEntries;
    if (existing != null) return existing;

    final list = <ChordCatalogEntry>[];
    for (final root in _roots) {
      for (final spec in _qualitySpecs) {
        final raw = '$root${spec.suffix}';
        final parsed = ParsedChord.tryParse(raw);
        if (parsed == null) continue;
        final aliases = spec.aliases
            .map((a) => '$root$a')
            .toList(growable: false);
        list.add(
          ChordCatalogEntry(
            symbol: parsed.canonicalName,
            fullName: ChordNameFormatter.fullName(parsed),
            intervalFormula: parsed.intervalFormula,
            category: spec.category,
            aliases: aliases,
          ),
        );
      }
    }

    for (final slash in _featuredInversions) {
      final parsed = ParsedChord.tryParse(slash);
      if (parsed == null) continue;
      list.add(
        ChordCatalogEntry(
          symbol: parsed.canonicalName,
          fullName: ChordNameFormatter.fullName(parsed),
          intervalFormula: parsed.intervalFormula,
          category: ChordCategory.inversionsAndSlash,
        ),
      );
    }

    for (final poly in _featuredPolychords) {
      final parsed = ParsedChord.tryParse(poly);
      if (parsed == null) continue;
      list.add(
        ChordCatalogEntry(
          symbol: parsed.canonicalName,
          fullName: ChordNameFormatter.fullName(parsed),
          intervalFormula: parsed.intervalFormula,
          category: ChordCategory.polychords,
        ),
      );
    }

    _cachedEntries = List<ChordCatalogEntry>.unmodifiable(list);
    return _cachedEntries!;
  }

  /// Searches the structured chord catalog by symbol, shorthand alias, or full
  /// English name, and dynamically surfaces valid parsed slash chords or
  /// polychords even when not pre-enumerated.
  static List<ChordCatalogEntry> search(String query, {int limit = 25}) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      final defaults = <ChordCatalogEntry>[];
      for (final sym in _defaultSuggestions) {
        final entry = _dynamicEntryFor(sym);
        if (entry != null) defaults.add(entry);
        if (defaults.length >= limit) break;
      }
      return defaults;
    }

    final lower = trimmed.toLowerCase();
    final compact = lower.replaceAll(RegExp(r'\s+'), '');
    final queryWords = lower
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList(growable: false);

    final results = <ChordCatalogEntry>[];
    final seenSymbols = <String>{};

    // 1. Dynamic exact parse (handles aliases like F6ad9 -> F6add9, C° -> Cdim,
    // Bø -> Bm7b5, arbitrary slash chords like Ebmaj7/G, and polychords like F#m|G).
    final parsedExact = ParsedChord.tryParse(trimmed);
    if (parsedExact != null) {
      final dynamicEntry = _entryFromParsed(parsedExact);
      if (seenSymbols.add(dynamicEntry.symbol)) {
        results.add(dynamicEntry);
      }
    }

    // 2. Score catalog entries by relevance.
    final scored = <({ChordCatalogEntry entry, int score})>[];
    for (final entry in entries) {
      if (seenSymbols.contains(entry.symbol)) continue;

      final symLower = entry._symbolLower;
      final nameLower = entry._fullNameLower;

      int? score;
      if (symLower == compact) {
        score = 100;
      } else if (entry.aliases.any((a) => a.toLowerCase() == compact)) {
        score = 95;
      } else if (symLower.startsWith(compact)) {
        score = 85 - (symLower.length - compact.length).clamp(0, 20);
      } else if (entry.aliases.any((a) => a.toLowerCase().startsWith(compact))) {
        score = 75;
      } else if (nameLower == lower) {
        score = 90;
      } else if (nameLower.startsWith(lower)) {
        score = 70;
      } else if (nameLower.contains(lower)) {
        score = 60;
      } else if (queryWords.length > 1 &&
          queryWords.every((word) => nameLower.contains(word))) {
        score = 50;
      } else if (symLower.contains(compact)) {
        score = 40;
      }

      if (score != null) {
        // Slightly prefer natural-letter roots (C, D, E, F, G, A, B) on ties.
        final isNaturalRoot =
            entry.symbol.length == 1 ||
            (entry.symbol.length > 1 &&
                entry.symbol[1] != '#' &&
                entry.symbol[1] != 'b');
        scored.add((entry: entry, score: score + (isNaturalRoot ? 2 : 0)));
      }
    }

    scored.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      return a.entry.symbol.length.compareTo(b.entry.symbol.length);
    });

    for (final item in scored) {
      if (results.length >= limit) break;
      if (seenSymbols.add(item.entry.symbol)) {
        results.add(item.entry);
      }
    }

    return List<ChordCatalogEntry>.unmodifiable(results);
  }

  static ChordCatalogEntry? _dynamicEntryFor(String symbol) {
    final parsed = ParsedChord.tryParse(symbol);
    if (parsed == null) return null;
    return _entryFromParsed(parsed);
  }

  static ChordCatalogEntry _entryFromParsed(ParsedChord parsed) {
    final category = _categoryForParsed(parsed);
    return ChordCatalogEntry(
      symbol: parsed.canonicalName,
      fullName: ChordNameFormatter.fullName(parsed),
      intervalFormula: parsed.intervalFormula,
      category: category,
    );
  }

  static ChordCategory _categoryForParsed(ParsedChord parsed) {
    if (parsed.isPolychord) return ChordCategory.polychords;
    if (parsed.isSlashChord) return ChordCategory.inversionsAndSlash;
    final suffix = parsed.qualitySuffix.toLowerCase();
    if (suffix.contains('dim') || suffix.contains('m7b5')) {
      return ChordCategory.diminished;
    }
    if (suffix.contains('aug') ||
        suffix.contains('b5') ||
        suffix.contains('#5')) {
      return ChordCategory.augmentedAndAlteredFifths;
    }
    if (suffix.contains('sus') || suffix.contains('add')) {
      return ChordCategory.suspendedAndAdded;
    }
    if (suffix.contains('9') ||
        suffix.contains('11') ||
        suffix.contains('13') ||
        suffix.contains('alt')) {
      return ChordCategory.extended;
    }
    if (suffix.contains('7') || suffix.contains('6')) {
      return ChordCategory.seventhsAndSixths;
    }
    return ChordCategory.triads;
  }

  /// Categorized shorthand reference table for the Chord Notation Help dialog.
  static const List<ChordShorthandEntry> shorthandReference =
      <ChordShorthandEntry>[
        // Triads
        ChordShorthandEntry(
          category: ChordCategory.triads,
          fullName: 'Major triad',
          primaryShorthand: '(root)',
          acceptedAliases: <String>['maj', 'M'],
          example: 'C',
          intervals: '1 3 5',
        ),
        ChordShorthandEntry(
          category: ChordCategory.triads,
          fullName: 'Minor triad',
          primaryShorthand: 'm',
          acceptedAliases: <String>['min', '-'],
          example: 'Am',
          intervals: '1 b3 5',
        ),
        ChordShorthandEntry(
          category: ChordCategory.triads,
          fullName: 'Power chord (fifth)',
          primaryShorthand: '5',
          acceptedAliases: <String>['(no3)'],
          example: 'E5',
          intervals: '1 5',
        ),
        ChordShorthandEntry(
          category: ChordCategory.triads,
          fullName: 'Omit third / fifth',
          primaryShorthand: '(no3) / (no5)',
          acceptedAliases: <String>['no3', 'no5'],
          example: 'C(no5)',
          intervals: '1 3',
        ),

        // Diminished & Half-Diminished
        ChordShorthandEntry(
          category: ChordCategory.diminished,
          fullName: 'Diminished triad',
          primaryShorthand: 'dim',
          acceptedAliases: <String>['°', 'o'],
          example: 'Cdim',
          intervals: '1 b3 b5',
        ),
        ChordShorthandEntry(
          category: ChordCategory.diminished,
          fullName: 'Diminished seventh',
          primaryShorthand: 'dim7',
          acceptedAliases: <String>['°7', 'o7'],
          example: 'Cdim7',
          intervals: '1 b3 b5 bb7',
        ),
        ChordShorthandEntry(
          category: ChordCategory.diminished,
          fullName: 'Diminished major seventh',
          primaryShorthand: 'dim(maj7)',
          acceptedAliases: <String>['°maj7', 'dimmaj7'],
          example: 'Cdim(maj7)',
          intervals: '1 b3 b5 7',
        ),
        ChordShorthandEntry(
          category: ChordCategory.diminished,
          fullName: 'Half-diminished seventh',
          primaryShorthand: 'm7b5',
          acceptedAliases: <String>['ø', 'ø7', 'm7-5'],
          example: 'Bm7b5',
          intervals: '1 b3 b5 b7',
        ),

        // Augmented & Altered 5ths
        ChordShorthandEntry(
          category: ChordCategory.augmentedAndAlteredFifths,
          fullName: 'Major diminished fifth (flat five)',
          primaryShorthand: 'b5',
          acceptedAliases: <String>['-5', 'dim5', '(b5)'],
          example: 'Cb5',
          intervals: '1 3 b5',
        ),
        ChordShorthandEntry(
          category: ChordCategory.augmentedAndAlteredFifths,
          fullName: 'Dominant seventh diminished fifth',
          primaryShorthand: '7b5',
          acceptedAliases: <String>['7-5', '7dim5'],
          example: 'G7b5',
          intervals: '1 3 b5 b7',
        ),
        ChordShorthandEntry(
          category: ChordCategory.augmentedAndAlteredFifths,
          fullName: 'Dominant ninth diminished fifth',
          primaryShorthand: '9b5',
          acceptedAliases: <String>['9-5', '9dim5'],
          example: 'D9b5',
          intervals: '1 3 b5 b7 9',
        ),
        ChordShorthandEntry(
          category: ChordCategory.augmentedAndAlteredFifths,
          fullName: 'Major seventh diminished fifth',
          primaryShorthand: 'maj7b5',
          acceptedAliases: <String>['maj7-5', 'Δ7b5'],
          example: 'Cmaj7b5',
          intervals: '1 3 b5 7',
        ),
        ChordShorthandEntry(
          category: ChordCategory.augmentedAndAlteredFifths,
          fullName: 'Augmented triad',
          primaryShorthand: 'aug',
          acceptedAliases: <String>['+'],
          example: 'Gaug',
          intervals: '1 3 #5',
        ),
        ChordShorthandEntry(
          category: ChordCategory.augmentedAndAlteredFifths,
          fullName: 'Dominant seventh augmented fifth',
          primaryShorthand: '7#5',
          acceptedAliases: <String>['7+5', 'aug7', '+7'],
          example: 'C7#5',
          intervals: '1 3 #5 b7',
        ),
        ChordShorthandEntry(
          category: ChordCategory.augmentedAndAlteredFifths,
          fullName: 'Major seventh augmented fifth',
          primaryShorthand: 'maj7#5',
          acceptedAliases: <String>['maj7+5', 'Δ7#5'],
          example: 'Cmaj7#5',
          intervals: '1 3 #5 7',
        ),
        ChordShorthandEntry(
          category: ChordCategory.augmentedAndAlteredFifths,
          fullName: 'Dominant ninth augmented fifth',
          primaryShorthand: '9#5',
          acceptedAliases: <String>['9+5'],
          example: 'C9#5',
          intervals: '1 3 #5 b7 9',
        ),
        ChordShorthandEntry(
          category: ChordCategory.augmentedAndAlteredFifths,
          fullName: 'Seventh sharp fifth sharp ninth',
          primaryShorthand: '7#5#9',
          acceptedAliases: <String>['7+5+9', '7(#5,#9)'],
          example: 'E7#5#9',
          intervals: '1 3 #5 b7 #9',
        ),
        ChordShorthandEntry(
          category: ChordCategory.augmentedAndAlteredFifths,
          fullName: 'Seventh sharp fifth flat ninth',
          primaryShorthand: '7#5b9',
          acceptedAliases: <String>['7+5-9', '7(#5,b9)'],
          example: 'G7#5b9',
          intervals: '1 3 #5 b7 b9',
        ),

        // Sevenths & Sixths
        ChordShorthandEntry(
          category: ChordCategory.seventhsAndSixths,
          fullName: 'Dominant seventh',
          primaryShorthand: '7',
          acceptedAliases: <String>[],
          example: 'G7',
          intervals: '1 3 5 b7',
        ),
        ChordShorthandEntry(
          category: ChordCategory.seventhsAndSixths,
          fullName: 'Minor seventh',
          primaryShorthand: 'm7',
          acceptedAliases: <String>['min7', '-7'],
          example: 'Dm7',
          intervals: '1 b3 5 b7',
        ),
        ChordShorthandEntry(
          category: ChordCategory.seventhsAndSixths,
          fullName: 'Major seventh',
          primaryShorthand: 'maj7',
          acceptedAliases: <String>['Δ7', 'M7'],
          example: 'Cmaj7',
          intervals: '1 3 5 7',
        ),
        ChordShorthandEntry(
          category: ChordCategory.seventhsAndSixths,
          fullName: 'Minor major seventh',
          primaryShorthand: 'mMaj7',
          acceptedAliases: <String>['m(maj7)', 'minmaj7'],
          example: 'CmMaj7',
          intervals: '1 b3 5 7',
        ),
        ChordShorthandEntry(
          category: ChordCategory.seventhsAndSixths,
          fullName: 'Major sixth',
          primaryShorthand: '6',
          acceptedAliases: <String>[],
          example: 'G6',
          intervals: '1 3 5 6',
        ),
        ChordShorthandEntry(
          category: ChordCategory.seventhsAndSixths,
          fullName: 'Minor sixth',
          primaryShorthand: 'm6',
          acceptedAliases: <String>['min6'],
          example: 'Am6',
          intervals: '1 b3 5 6',
        ),
        ChordShorthandEntry(
          category: ChordCategory.seventhsAndSixths,
          fullName: 'Major sixth added ninth',
          primaryShorthand: '6add9',
          acceptedAliases: <String>['6ad9', '6/9'],
          example: 'F6add9',
          intervals: '1 3 5 6 9',
        ),
        ChordShorthandEntry(
          category: ChordCategory.seventhsAndSixths,
          fullName: 'Minor six-nine',
          primaryShorthand: 'm6/9',
          acceptedAliases: <String>['m6add9', 'm6ad9'],
          example: 'Dm6/9',
          intervals: '1 b3 5 6 9',
        ),

        // Extended (9, 11, 13)
        ChordShorthandEntry(
          category: ChordCategory.extended,
          fullName: 'Dominant ninth',
          primaryShorthand: '9',
          acceptedAliases: <String>[],
          example: 'A9',
          intervals: '1 3 5 b7 9',
        ),
        ChordShorthandEntry(
          category: ChordCategory.extended,
          fullName: 'Minor ninth / Major ninth',
          primaryShorthand: 'm9 / maj9',
          acceptedAliases: <String>['min9', 'Δ9'],
          example: 'Cmaj9',
          intervals: '1 3 5 7 9',
        ),
        ChordShorthandEntry(
          category: ChordCategory.extended,
          fullName: 'Eleventh (dom / min / maj)',
          primaryShorthand: '11 / m11 / maj11',
          acceptedAliases: <String>['min11', 'Δ11'],
          example: 'Dm11',
          intervals: '1 b3 5 b7 9 11',
        ),
        ChordShorthandEntry(
          category: ChordCategory.extended,
          fullName: 'Thirteenth (dom / min / maj)',
          primaryShorthand: '13 / m13 / maj13',
          acceptedAliases: <String>['min13', 'Δ13'],
          example: 'G13',
          intervals: '1 3 5 b7 9 11 13',
        ),
        ChordShorthandEntry(
          category: ChordCategory.extended,
          fullName: 'Altered dominant seventh',
          primaryShorthand: '7alt',
          acceptedAliases: <String>['7(#9,b13)'],
          example: 'G7alt',
          intervals: '1 3 b7 b9 #9 #11 b13',
        ),
        ChordShorthandEntry(
          category: ChordCategory.extended,
          fullName: 'Dominant seventh flat / sharp ninth',
          primaryShorthand: '7b9 / 7#9',
          acceptedAliases: <String>['7-9', '7+9'],
          example: 'E7#9',
          intervals: '1 3 5 b7 #9',
        ),
        ChordShorthandEntry(
          category: ChordCategory.extended,
          fullName: 'Lydian dominant / Major 7th #11',
          primaryShorthand: '7#11 / maj7#11',
          acceptedAliases: <String>['7+11', 'Δ7#11'],
          example: 'Cmaj7#11',
          intervals: '1 3 5 7 #11',
        ),
        ChordShorthandEntry(
          category: ChordCategory.extended,
          fullName: 'Dominant seventh flat thirteenth',
          primaryShorthand: '7b13',
          acceptedAliases: <String>['7-13'],
          example: 'G7b13',
          intervals: '1 3 5 b7 b13',
        ),

        // Suspended & Added
        ChordShorthandEntry(
          category: ChordCategory.suspendedAndAdded,
          fullName: 'Suspended second',
          primaryShorthand: 'sus2',
          acceptedAliases: <String>['2'],
          example: 'Dsus2',
          intervals: '1 2 5',
        ),
        ChordShorthandEntry(
          category: ChordCategory.suspendedAndAdded,
          fullName: 'Suspended fourth',
          primaryShorthand: 'sus4',
          acceptedAliases: <String>['sus', '4'],
          example: 'Asus4',
          intervals: '1 4 5',
        ),
        ChordShorthandEntry(
          category: ChordCategory.suspendedAndAdded,
          fullName: 'Dominant suspended fourth (7 / 9 / 13)',
          primaryShorthand: '7sus4 / 9sus4 / 13sus4',
          acceptedAliases: <String>['7sus'],
          example: 'G7sus4',
          intervals: '1 4 5 b7',
        ),
        ChordShorthandEntry(
          category: ChordCategory.suspendedAndAdded,
          fullName: 'Added ninth (or 2, 4, 11, 13)',
          primaryShorthand: 'add9',
          acceptedAliases: <String>['ad9', 'add2', 'add4', 'add11', 'add13'],
          example: 'Cadd9',
          intervals: '1 3 5 9',
        ),

        // Inversions & Slash
        ChordShorthandEntry(
          category: ChordCategory.inversionsAndSlash,
          fullName: 'First inversion (3rd in bass)',
          primaryShorthand: '/(3rd)',
          acceptedAliases: <String>[],
          example: 'C/E',
          intervals: '1 3 5 (E bass)',
        ),
        ChordShorthandEntry(
          category: ChordCategory.inversionsAndSlash,
          fullName: 'Second inversion (5th in bass)',
          primaryShorthand: '/(5th)',
          acceptedAliases: <String>[],
          example: 'C/G',
          intervals: '1 3 5 (G bass)',
        ),
        ChordShorthandEntry(
          category: ChordCategory.inversionsAndSlash,
          fullName: 'Third inversion (7th in bass)',
          primaryShorthand: '/(7th)',
          acceptedAliases: <String>[],
          example: 'G7/F',
          intervals: '1 3 5 b7 (F bass)',
        ),
        ChordShorthandEntry(
          category: ChordCategory.inversionsAndSlash,
          fullName: 'Slash chord (non-chord bass note)',
          primaryShorthand: 'Chord/Bass',
          acceptedAliases: <String>[],
          example: 'D/F#',
          intervals: '1 3 5 (F# bass)',
        ),

        // Polychords
        ChordShorthandEntry(
          category: ChordCategory.polychords,
          fullName: 'Major over major polychord',
          primaryShorthand: 'Upper|Lower',
          acceptedAliases: <String>[],
          example: 'D|C',
          intervals: '1 3 5 | 1 3 5',
        ),
        ChordShorthandEntry(
          category: ChordCategory.polychords,
          fullName: 'Minor over major polychord',
          primaryShorthand: 'Upper|Lower',
          acceptedAliases: <String>[],
          example: 'F#m|G',
          intervals: '1 b3 5 | 1 3 5',
        ),
        ChordShorthandEntry(
          category: ChordCategory.polychords,
          fullName: 'Triad over seventh polychord',
          primaryShorthand: 'Upper|Lower',
          acceptedAliases: <String>[],
          example: 'Eb|C7',
          intervals: '1 3 5 | 1 3 5 b7',
        ),
      ];
}
