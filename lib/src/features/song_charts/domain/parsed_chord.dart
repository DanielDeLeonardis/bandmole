import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';

/// Harmonic inversion classification of a parsed chord.
enum ChordInversion {
  rootPosition('root'),
  firstInversion('first'),
  secondInversion('second'),
  thirdInversion('third'),
  slashNonChordTone('slash_non_chord_tone');

  const ChordInversion(this.id);

  final String id;
}

/// Interactive filter for viewing specific chord inversions in Song Charts.
enum ChordInversionFilter {
  all('all'),
  root('root'),
  first('first'),
  second('second'),
  third('third');

  const ChordInversionFilter(this.id);

  final String id;
}

class ParsedChord {
  const ParsedChord({
    required this.rawInput,
    required this.canonicalName,
    required this.normalizedKey,
    required this.rootPitchClass,
    required this.rootName,
    required this.bassPitchClass,
    required this.bassName,
    required this.preferFlats,
    required this.intervals,
    required this.requiredIntervals,
    required this.optionalIntervals,
    required this.qualitySuffix,
    this.qualityTokens = const <String>[],
    this.thirdInterval,
    this.fifthInterval,
    this.seventhOrSixthInterval,
    this.upperChord,
    this.lowerChord,
  });

  final String rawInput;
  final String canonicalName;
  final String normalizedKey;
  final int rootPitchClass;
  final String rootName;
  final int bassPitchClass;
  final String? bassName;
  final bool preferFlats;
  final Set<int> intervals;
  final Set<int> requiredIntervals;
  final Set<int> optionalIntervals;
  final String qualitySuffix;
  final List<String> qualityTokens;

  /// Interval of the 3rd (or suspended 2nd/4th) relative to root, if present.
  final int? thirdInterval;

  /// Interval of the 5th (5, b5, or #5) relative to root, if present.
  final int? fifthInterval;

  /// Interval of the 7th (or 6th on 6th chords) relative to root, if present.
  final int? seventhOrSixthInterval;

  /// Upper component when this chord is a pipe-delimited polychord (`Upper|Lower`).
  final ParsedChord? upperChord;

  /// Lower component when this chord is a pipe-delimited polychord (`Upper|Lower`).
  final ParsedChord? lowerChord;

  bool get isSlashChord => bassName != null && !isPolychord;

  bool get isPolychord => upperChord != null && lowerChord != null;

  Set<int> get pitchClasses =>
      intervals.map((interval) => (rootPitchClass + interval) % 12).toSet();

  Set<int> get requiredPitchClasses => requiredIntervals
      .map((interval) => (rootPitchClass + interval) % 12)
      .toSet();

  /// Computes the harmonic inversion of this chord based on its bass note.
  ChordInversion get inversion {
    if (isPolychord || !isSlashChord || bassPitchClass == rootPitchClass) {
      return ChordInversion.rootPosition;
    }
    final bassInterval = (bassPitchClass - rootPitchClass + 12) % 12;
    if (bassInterval == 0) return ChordInversion.rootPosition;
    if (thirdInterval != null && bassInterval == thirdInterval) {
      return ChordInversion.firstInversion;
    }
    if (fifthInterval != null && bassInterval == fifthInterval) {
      return ChordInversion.secondInversion;
    }
    if (seventhOrSixthInterval != null &&
        bassInterval == seventhOrSixthInterval) {
      return ChordInversion.thirdInversion;
    }
    return ChordInversion.slashNonChordTone;
  }

  /// Returns the target bass pitch class for [filter], or `null` when [filter]
  /// is [ChordInversionFilter.all] or inapplicable for this chord.
  int? bassPitchClassForInversion(ChordInversionFilter filter) {
    switch (filter) {
      case ChordInversionFilter.all:
        return null;
      case ChordInversionFilter.root:
        return rootPitchClass;
      case ChordInversionFilter.first:
        return thirdInterval == null
            ? null
            : (rootPitchClass + thirdInterval!) % 12;
      case ChordInversionFilter.second:
        return fifthInterval == null
            ? null
            : (rootPitchClass + fifthInterval!) % 12;
      case ChordInversionFilter.third:
        return seventhOrSixthInterval == null
            ? null
            : (rootPitchClass + seventhOrSixthInterval!) % 12;
    }
  }

  /// Returns the inversion filters applicable to this chord.
  List<ChordInversionFilter> get availableInversionFilters {
    if (isPolychord || isSlashChord) {
      return const <ChordInversionFilter>[ChordInversionFilter.all];
    }
    return <ChordInversionFilter>[
      ChordInversionFilter.all,
      ChordInversionFilter.root,
      if (thirdInterval != null) ChordInversionFilter.first,
      if (fifthInterval != null) ChordInversionFilter.second,
      if (seventhOrSixthInterval != null) ChordInversionFilter.third,
    ];
  }

  /// Human-readable interval formula in harmonic stacking order
  /// (e.g. `1 3 5 6 9`, `1 3 b5 b7`).
  String get intervalFormula {
    if (isPolychord) {
      return '${upperChord!.intervalFormula} | ${lowerChord!.intervalFormula}';
    }

    final hasMaj3 = intervals.contains(4);
    final hasMin3 = intervals.contains(3) && !hasMaj3;
    final hasAny3 = hasMaj3 || hasMin3;
    final hasFifth = fifthInterval != null;
    final hasPerf5 = fifthInterval == 7;
    final hasSeventh = intervals.contains(10) || intervals.contains(11);
    final isDimTriad = hasMin3 && fifthInterval == 6;

    final labels = <String>['1'];
    final used = <int>{0};

    // 1. 3rd or suspension
    if (hasMin3) {
      labels.add('b3');
      used.add(3);
    } else if (hasMaj3) {
      labels.add('3');
      used.add(4);
    } else if (intervals.contains(2)) {
      labels.add('2');
      used.add(2);
    } else if (intervals.contains(5)) {
      labels.add('4');
      used.add(5);
    }

    // 2. 5th (diminished, perfect, or augmented)
    if (hasFifth) {
      final f = fifthInterval!;
      if (f == 6) {
        labels.add('b5');
      } else if (f == 8) {
        labels.add('#5');
      } else {
        labels.add('5');
      }
      used.add(f);
    }

    // 3. 6th / 7th
    if (intervals.contains(9) && !hasSeventh) {
      labels.add(isDimTriad ? 'bb7' : '6');
      used.add(9);
    }
    if (intervals.contains(10)) {
      labels.add('b7');
      used.add(10);
    }
    if (intervals.contains(11)) {
      labels.add('7');
      used.add(11);
    }

    // 4. Upper extensions & alterations in natural order (b9, 9, #9, 11, #11, b13, 13)
    void addIfPresent(int semitone, String label) {
      if (intervals.contains(semitone) && !used.contains(semitone)) {
        labels.add(label);
        used.add(semitone);
      }
    }

    addIfPresent(1, 'b9');
    addIfPresent(2, hasAny3 ? '9' : '2');
    addIfPresent(3, hasMaj3 ? '#9' : 'b3');
    addIfPresent(5, hasAny3 ? '11' : '4');
    addIfPresent(6, hasPerf5 || !hasFifth ? '#11' : 'b5');
    addIfPresent(8, hasPerf5 || !hasFifth ? 'b13' : '#5');
    addIfPresent(9, hasSeventh ? '13' : '6');

    final formula = labels.join(' ');
    if (isSlashChord && bassName != null) {
      return '$formula ($bassName bass)';
    }
    return formula;
  }

  static const Map<String, int> _letterToPitchClass = <String, int>{
    'C': 0,
    'D': 2,
    'E': 4,
    'F': 5,
    'G': 7,
    'A': 9,
    'B': 11,
  };

  static final RegExp _rootPattern = RegExp(r'^([A-Ga-g])([#b♯♭]?)(.*)$');
  static final RegExp _bassPattern = RegExp(r'^([A-Ga-g])([#b♯♭]?)$');

  static int? _parseNotePitchClass(String letter, String accidental) {
    final base = _letterToPitchClass[letter.toUpperCase()];
    if (base == null) return null;
    if (accidental == '#' || accidental == '♯') return (base + 1) % 12;
    if (accidental == 'b' || accidental == '♭') return (base + 11) % 12;
    return base;
  }

  static String _canonicalNoteName(String letter, String accidental) {
    final upper = letter.toUpperCase();
    if (accidental == '#' || accidental == '♯') return '$upper#';
    if (accidental == 'b' || accidental == '♭') return '${upper}b';
    return upper;
  }

  static String intervalLabel(int semitones, {Set<int>? chordIntervals}) {
    final interval = ((semitones % 12) + 12) % 12;
    switch (interval) {
      case 0:
        return 'R';
      case 1:
        return 'b9';
      case 2:
        if (chordIntervals != null &&
            !chordIntervals.contains(3) &&
            !chordIntervals.contains(4)) {
          return '2';
        }
        return '9';
      case 3:
        if (chordIntervals != null && chordIntervals.contains(4)) {
          return '#9';
        }
        return 'b3';
      case 4:
        return '3';
      case 5:
        if (chordIntervals != null &&
            !chordIntervals.contains(3) &&
            !chordIntervals.contains(4)) {
          return '4';
        }
        return '11';
      case 6:
        if (chordIntervals != null && chordIntervals.contains(7)) {
          return '#11';
        }
        return 'b5';
      case 7:
        return '5';
      case 8:
        if (chordIntervals != null && chordIntervals.contains(7)) {
          return 'b13';
        }
        return '#5';
      case 9:
        if (chordIntervals != null &&
            (chordIntervals.contains(10) || chordIntervals.contains(11))) {
          return '13';
        }
        if (chordIntervals != null &&
            chordIntervals.contains(3) &&
            chordIntervals.contains(6)) {
          return 'bb7';
        }
        return '6';
      case 10:
        return 'b7';
      case 11:
        return '7';
      default:
        return '$interval';
    }
  }

  static String normalizeChordKey(String input) {
    final parsed = tryParse(input);
    if (parsed != null) return parsed.normalizedKey;
    return input.trim().replaceAll(RegExp(r'\s+'), '').toLowerCase();
  }

  static ParsedChord? tryParse(String rawInput) {
    final trimmed = rawInput.trim().replaceAll(RegExp(r'\s+'), '');
    if (trimmed.isEmpty) return null;

    // Polychord syntax: Upper|Lower (e.g. D|C, F#m|G, Eb|C7)
    if (trimmed.contains('|')) {
      return _tryParsePolychord(rawInput.trim(), trimmed);
    }

    var mainPart = trimmed;
    int? bassPitchClass;
    String? bassName;

    // Detect slash bass (avoiding 6/9)
    final slashIndex = trimmed.lastIndexOf('/');
    if (slashIndex > 0) {
      final candidateBass = trimmed.substring(slashIndex + 1);
      final bassMatch = _bassPattern.firstMatch(candidateBass);
      if (bassMatch != null) {
        bassPitchClass = _parseNotePitchClass(
          bassMatch.group(1)!,
          bassMatch.group(2)!,
        );
        bassName = _canonicalNoteName(bassMatch.group(1)!, bassMatch.group(2)!);
        mainPart = trimmed.substring(0, slashIndex);
      }
    }

    final rootMatch = _rootPattern.firstMatch(mainPart);
    if (rootMatch == null) return null;

    var rootLetter = rootMatch.group(1)!;
    var rootAccidental = rootMatch.group(2)!;
    var rest = rootMatch.group(3)!;

    // Disambiguate Cb5 / Fb5 ("C major flat-5" / "F major flat-5") from
    // enharmonic power chords; Db5/Eb5/Gb5/Ab5/Bb5 remain flat-root power chords
    // while D(b5)/D-5/Ddim5 represent diminished fifth.
    if ((rootLetter == 'C' ||
            rootLetter == 'c' ||
            rootLetter == 'F' ||
            rootLetter == 'f') &&
        (rootAccidental == 'b' || rootAccidental == '♭') &&
        rest.startsWith('5')) {
      rest = 'b$rest';
      rootAccidental = '';
    }

    final rootPitchClass = _parseNotePitchClass(rootLetter, rootAccidental);
    if (rootPitchClass == null) return null;

    final rootName = _canonicalNoteName(rootLetter, rootAccidental);
    final preferFlats =
        rootAccidental == 'b' ||
        rootAccidental == '♭' ||
        rootName == 'F' ||
        (bassName != null && bassName.endsWith('b'));

    // Normalize unicode symbols and shorthand glyphs before tokenization.
    // Replace ø7 before ø so Bø7 parses cleanly as Bm7b5.
    rest = rest
        .replaceAll('♯', '#')
        .replaceAll('♭', 'b')
        .replaceAll('−', '-')
        .replaceAll('Δ', 'maj')
        .replaceAll('ø7', 'm7b5')
        .replaceAll('ø', 'm7b5')
        .replaceAll('°', 'dim');

    final intervals = <int>{0};
    final required = <int>{0};
    final optional = <int>{};

    var hasThird = true;
    var third = 4; // major 3rd default
    var hasFifth = true;
    var fifth = 7; // perfect 5th default
    int? seventh;
    int? sixth;
    int? suspendedInterval;
    var isDim7 = false;
    var isPower = false;

    final qualityTokens = <String>[];
    var cursor = 0;

    bool consume(String literal, {bool caseSensitive = false}) {
      if (cursor + literal.length > rest.length) return false;
      final slice = rest.substring(cursor, cursor + literal.length);
      final matches = caseSensitive
          ? slice == literal
          : slice.toLowerCase() == literal.toLowerCase();
      if (!matches) return false;
      cursor += literal.length;
      return true;
    }

    bool startsWithIgnoreCase(String literal) {
      if (cursor + literal.length > rest.length) return false;
      return rest.substring(cursor, cursor + literal.length).toLowerCase() ==
          literal.toLowerCase();
    }

    // 1. Base triad quality
    if (consume('m7b5') || consume('m7-5') || consume('m7dim5')) {
      third = 3;
      fifth = 6;
      seventh = 10;
      qualityTokens.add('m7b5');
    } else if (consume('dim5')) {
      // Cdim5 = major 3rd + diminished 5th (flat five), distinct from Cdim triad.
      third = 4;
      fifth = 6;
      qualityTokens.add('b5');
    } else if (consume('dim7') ||
        (startsWithIgnoreCase('o7') && cursor == 0 && consume('o7'))) {
      third = 3;
      fifth = 6;
      seventh = 9;
      isDim7 = true;
      qualityTokens.add('dim7');
    } else if (consume('dim')) {
      third = 3;
      fifth = 6;
      qualityTokens.add('dim');
    } else if (cursor == 0 &&
        rest.isNotEmpty &&
        (rest[0] == 'o' || rest[0] == 'O') &&
        (rest.length == 1 ||
            rest[1] == '(' ||
            rest.substring(1).toLowerCase().startsWith('maj'))) {
      cursor += 1;
      third = 3;
      fifth = 6;
      qualityTokens.add('dim');
    } else if (consume('aug5')) {
      third = 4;
      fifth = 8;
      qualityTokens.add('#5');
    } else if (consume('aug')) {
      third = 4;
      fifth = 8;
      qualityTokens.add('aug');
    } else if (cursor < rest.length &&
        rest[cursor] == '+' &&
        !rest.substring(cursor).startsWith('+5')) {
      cursor += 1;
      third = 4;
      fifth = 8;
      qualityTokens.add('aug');
    } else if (consume('mmaj', caseSensitive: false) ||
        consume('minmaj', caseSensitive: false) ||
        consume('mM', caseSensitive: true)) {
      third = 3;
      seventh = 11;
      qualityTokens.add('mMaj');
    } else if (consume('min', caseSensitive: false)) {
      third = 3;
      qualityTokens.add('m');
    } else if (cursor < rest.length &&
        rest[cursor] == '-' &&
        !rest.substring(cursor).startsWith('-5')) {
      cursor += 1;
      third = 3;
      qualityTokens.add('m');
    } else if (cursor < rest.length &&
        rest[cursor] == 'm' &&
        !rest.substring(cursor).toLowerCase().startsWith('maj')) {
      cursor += 1;
      third = 3;
      qualityTokens.add('m');
    } else if (consume('maj', caseSensitive: false) ||
        consume('M', caseSensitive: true)) {
      third = 4;
      if (cursor < rest.length &&
          RegExp(r'^(7|9|11|13)').hasMatch(rest.substring(cursor))) {
        seventh = 11;
        qualityTokens.add('maj');
      } else if (cursor == rest.length) {
        // Plain "Cmaj" -> major triad
      } else {
        // e.g. Cmaj#11 -> treat as maj7 with alteration
        seventh = 11;
        qualityTokens.add('maj');
      }
    }

    // 2. Primary numeric extension (5, 6/9, 6, 7, 9, 11, 13)
    if (cursor < rest.length) {
      final remaining = rest.substring(cursor);
      if (remaining.startsWith('6/9') || remaining.startsWith('69')) {
        cursor += remaining.startsWith('6/9') ? 3 : 2;
        sixth = 9;
        intervals.addAll(<int>[9, 2]);
        required.addAll(<int>[9, 2]);
        qualityTokens.add('6/9');
      } else if (remaining.startsWith('13')) {
        cursor += 2;
        seventh ??= 10;
        intervals.addAll(<int>[2, 5, 9]);
        required.add(9);
        optional.addAll(<int>[2, 5]);
        qualityTokens.add('13');
      } else if (remaining.startsWith('11')) {
        cursor += 2;
        seventh ??= 10;
        intervals.addAll(<int>[2, 5]);
        required.add(5);
        optional.add(2);
        qualityTokens.add('11');
      } else if (remaining.startsWith('9')) {
        cursor += 1;
        seventh ??= 10;
        intervals.add(2);
        required.add(2);
        qualityTokens.add('9');
      } else if (remaining.startsWith('7')) {
        cursor += 1;
        if (!isDim7) {
          seventh ??= 10;
        }
        qualityTokens.add('7');
      } else if (remaining.startsWith('6')) {
        cursor += 1;
        sixth = 9;
        intervals.add(9);
        required.add(9);
        qualityTokens.add('6');
      } else if (remaining.startsWith('5') && qualityTokens.isEmpty) {
        cursor += 1;
        hasThird = false;
        isPower = true;
        qualityTokens.add('5');
      } else if (remaining.startsWith('2') && qualityTokens.isEmpty) {
        cursor += 1;
        hasThird = false;
        suspendedInterval = 2;
        intervals.add(2);
        required.add(2);
        qualityTokens.add('sus2');
      } else if (remaining.startsWith('4') && qualityTokens.isEmpty) {
        cursor += 1;
        hasThird = false;
        suspendedInterval = 5;
        intervals.add(5);
        required.add(5);
        qualityTokens.add('sus4');
      }
    }

    // 3. Modifiers, suspensions, additions, alterations, omissions
    final modRegex = RegExp(
      r'^(?:sus4|sus2|sus|add13|add11|add9|add4|add2|ad13|ad11|ad9|ad4|ad2|dim5|aug5|no5|no3|alt|maj7|maj9|maj11|maj13|[#b+\-](?:5|9|11|13))',
      caseSensitive: false,
    );

    while (cursor < rest.length) {
      final ch = rest[cursor];
      if (ch == '(' || ch == ')' || ch == ',' || ch == '/') {
        cursor++;
        continue;
      }
      final remaining = rest.substring(cursor);
      final match = modRegex.firstMatch(remaining);
      if (match == null) {
        return null; // Unrecognized token in chord symbol
      }
      final token = match.group(0)!;
      final lower = token.toLowerCase();
      cursor += token.length;

      switch (lower) {
        case 'sus4':
        case 'sus':
          hasThird = false;
          suspendedInterval = 5;
          intervals.add(5);
          required.add(5);
          qualityTokens.add('sus4');
        case 'sus2':
          hasThird = false;
          suspendedInterval = 2;
          intervals.add(2);
          required.add(2);
          qualityTokens.add('sus2');
        case 'add2':
        case 'ad2':
          intervals.add(2);
          required.add(2);
          qualityTokens.add('add2');
        case 'add9':
        case 'ad9':
          intervals.add(2);
          required.add(2);
          qualityTokens.add('add9');
        case 'add4':
        case 'ad4':
          intervals.add(5);
          required.add(5);
          qualityTokens.add('add4');
        case 'add11':
        case 'ad11':
          intervals.add(5);
          required.add(5);
          qualityTokens.add('add11');
        case 'add13':
        case 'ad13':
          intervals.add(9);
          required.add(9);
          qualityTokens.add('add13');
        case 'no5':
          hasFifth = false;
          qualityTokens.add('no5');
        case 'no3':
          hasThird = false;
          qualityTokens.add('no3');
        case 'b5':
        case '-5':
        case 'dim5':
          fifth = 6;
          hasFifth = true;
          required.add(6);
          qualityTokens.add('b5');
        case '#5':
        case '+5':
        case 'aug5':
          fifth = 8;
          hasFifth = true;
          required.add(8);
          qualityTokens.add('#5');
        case 'b9':
        case '-9':
          intervals.add(1);
          required.add(1);
          qualityTokens.add('b9');
        case '#9':
        case '+9':
          intervals.add(3);
          required.add(3);
          qualityTokens.add('#9');
        case '#11':
        case '+11':
          intervals.add(6);
          required.add(6);
          qualityTokens.add('#11');
        case 'b11':
        case '-11':
          intervals.add(4);
          required.add(4);
          qualityTokens.add('b11');
        case 'b13':
        case '-13':
          intervals.add(8);
          required.add(8);
          qualityTokens.add('b13');
        case '#13':
        case '+13':
          intervals.add(10);
          required.add(10);
          qualityTokens.add('#13');
        case 'alt':
          seventh ??= 10;
          hasFifth = false;
          intervals.addAll(<int>[1, 3, 6, 8]);
          required.addAll(<int>[3, 8]);
          optional.addAll(<int>[1, 6]);
          qualityTokens.add('alt');
        case 'maj7':
          seventh = 11;
          qualityTokens.add('maj7');
        case 'maj9':
          seventh = 11;
          intervals.add(2);
          required.add(2);
          qualityTokens.add('maj9');
        case 'maj11':
          seventh = 11;
          intervals.addAll(<int>[2, 5]);
          required.add(5);
          optional.add(2);
          qualityTokens.add('maj11');
        case 'maj13':
          seventh = 11;
          intervals.addAll(<int>[2, 5, 9]);
          required.add(9);
          optional.addAll(<int>[2, 5]);
          qualityTokens.add('maj13');
      }
    }

    if (hasThird) {
      intervals.add(third);
      required.add(third);
    }
    if (hasFifth) {
      intervals.add(fifth);
      // Altered 5ths (dim/aug/b5/#5) and power chords always require the 5th;
      // natural 5th is optional on 4+-note extended chords for 4-string instruments.
      final isAlteredFifth = fifth != 7;
      if (isPower ||
          isAlteredFifth ||
          (seventh == null && intervals.length <= 3)) {
        required.add(fifth);
      } else {
        optional.add(fifth);
      }
    }
    if (seventh != null) {
      intervals.add(seventh);
      required.add(seventh);
    }

    // If slash bass is outside the chord tones, include it as an allowed bass tone
    final effectiveBass = bassPitchClass ?? rootPitchClass;
    if (bassPitchClass != null) {
      final bassInterval = (bassPitchClass - rootPitchClass + 12) % 12;
      intervals.add(bassInterval);
    }

    final qualitySuffix = _formatQualitySuffix(
      qualityTokens,
      rootName: rootName,
    );
    final canonicalName =
        '$rootName$qualitySuffix${bassName != null ? '/$bassName' : ''}';
    final normalizedKey =
        '${ChordInstrument.pitchClassName(rootPitchClass)}$qualitySuffix'
                '${bassPitchClass != null ? '/${ChordInstrument.pitchClassName(bassPitchClass)}' : ''}'
            .toLowerCase();

    return ParsedChord(
      rawInput: rawInput.trim(),
      canonicalName: canonicalName,
      normalizedKey: normalizedKey,
      rootPitchClass: rootPitchClass,
      rootName: rootName,
      bassPitchClass: effectiveBass,
      bassName: bassName,
      preferFlats: preferFlats,
      intervals: Set<int>.unmodifiable(intervals),
      requiredIntervals: Set<int>.unmodifiable(required),
      optionalIntervals: Set<int>.unmodifiable(optional),
      qualitySuffix: qualitySuffix,
      qualityTokens: List<String>.unmodifiable(qualityTokens),
      thirdInterval: hasThird ? third : suspendedInterval,
      fifthInterval: hasFifth ? fifth : null,
      seventhOrSixthInterval: seventh ?? sixth,
    );
  }

  static ParsedChord? _tryParsePolychord(String rawTrimmed, String compact) {
    final parts = compact.split('|');
    if (parts.length != 2 || parts[0].isEmpty || parts[1].isEmpty) return null;

    final upper = tryParse(parts[0]);
    final lower = tryParse(parts[1]);
    if (upper == null ||
        lower == null ||
        upper.isPolychord ||
        lower.isPolychord) {
      return null;
    }

    final rootPc = lower.rootPitchClass;
    final combinedPcs = <int>{...lower.pitchClasses, ...upper.pitchClasses};
    final combinedIntervals = combinedPcs
        .map((pc) => (pc - rootPc + 12) % 12)
        .toSet();
    final combinedRequiredPcs = <int>{
      ...lower.requiredPitchClasses,
      ...upper.requiredPitchClasses,
    };
    final combinedRequired = combinedRequiredPcs
        .map((pc) => (pc - rootPc + 12) % 12)
        .toSet();
    final combinedOptional = combinedIntervals.difference(combinedRequired);

    return ParsedChord(
      rawInput: rawTrimmed,
      canonicalName: '${upper.canonicalName}|${lower.canonicalName}',
      normalizedKey: '${upper.normalizedKey}|${lower.normalizedKey}',
      rootPitchClass: rootPc,
      rootName: lower.rootName,
      bassPitchClass: lower.bassPitchClass,
      bassName: lower.bassName,
      preferFlats: upper.preferFlats || lower.preferFlats,
      intervals: Set<int>.unmodifiable(combinedIntervals),
      requiredIntervals: Set<int>.unmodifiable(combinedRequired),
      optionalIntervals: Set<int>.unmodifiable(combinedOptional),
      qualitySuffix: '${upper.canonicalName}|${lower.canonicalName}',
      upperChord: upper,
      lowerChord: lower,
    );
  }

  static String _formatQualitySuffix(
    List<String> tokens, {
    required String rootName,
  }) {
    if (tokens.isEmpty) return '';
    // Keep Cdim(maj7) readable instead of Cdimmaj7.
    if (tokens.length >= 2 && tokens[0] == 'dim' && tokens[1] == 'maj7') {
      return 'dim(maj7)${tokens.sublist(2).join()}';
    }
    // Disambiguate leading b5/#5 on natural roots that form power chords
    // (e.g. D(b5) vs Db5, C(#5) vs C#5) while keeping Cb5/Fb5 concise.
    final isNaturalRoot = rootName.length == 1;
    if (isNaturalRoot &&
        tokens.first == 'b5' &&
        rootName != 'C' &&
        rootName != 'F') {
      return '(b5)${tokens.sublist(1).join()}';
    }
    if (isNaturalRoot && tokens.first == '#5') {
      return '(#5)${tokens.sublist(1).join()}';
    }
    return tokens.join();
  }
}
