import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';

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

  bool get isSlashChord => bassName != null;

  Set<int> get pitchClasses =>
      intervals.map((interval) => (rootPitchClass + interval) % 12).toSet();

  Set<int> get requiredPitchClasses => requiredIntervals
      .map((interval) => (rootPitchClass + interval) % 12)
      .toSet();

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

    final rootLetter = rootMatch.group(1)!;
    final rootAccidental = rootMatch.group(2)!;
    final rootPitchClass = _parseNotePitchClass(rootLetter, rootAccidental);
    if (rootPitchClass == null) return null;

    final rootName = _canonicalNoteName(rootLetter, rootAccidental);
    final preferFlats =
        rootAccidental == 'b' ||
        rootAccidental == '♭' ||
        rootName == 'F' ||
        (bassName != null && bassName.endsWith('b'));

    var rest = rootMatch.group(3)!;
    // Normalize unicode symbols and remove outer parentheses/commas around alterations
    rest = rest
        .replaceAll('♯', '#')
        .replaceAll('♭', 'b')
        .replaceAll('Δ', 'maj')
        .replaceAll('°', 'dim')
        .replaceAll('ø', 'm7b5');

    final intervals = <int>{0};
    final required = <int>{0};
    final optional = <int>{};

    var hasThird = true;
    var third = 4; // major 3rd default
    var hasFifth = true;
    var fifth = 7; // perfect 5th default
    int? seventh;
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

    // 1. Base triad quality
    if (consume('m7b5')) {
      third = 3;
      fifth = 6;
      seventh = 10;
      qualityTokens.add('m7b5');
    } else if (consume('dim7')) {
      third = 3;
      fifth = 6;
      seventh = 9;
      isDim7 = true;
      qualityTokens.add('dim7');
    } else if (consume('dim')) {
      third = 3;
      fifth = 6;
      qualityTokens.add('dim');
    } else if (consume('aug') || consume('+')) {
      third = 4;
      fifth = 8;
      qualityTokens.add('aug');
    } else if (consume('mmaj', caseSensitive: false) ||
        consume('minmaj', caseSensitive: false) ||
        consume('mM', caseSensitive: true)) {
      third = 3;
      seventh = 11;
      qualityTokens.add('mMaj');
    } else if (consume('min', caseSensitive: false) ||
        consume('-', caseSensitive: true)) {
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
        intervals.add(2);
        required.add(2);
        qualityTokens.add('sus2');
      } else if (remaining.startsWith('4') && qualityTokens.isEmpty) {
        cursor += 1;
        hasThird = false;
        intervals.add(5);
        required.add(5);
        qualityTokens.add('sus4');
      }
    }

    // 3. Modifiers, suspensions, additions, alterations, omissions
    final modRegex = RegExp(
      r'^(?:sus4|sus2|sus|add13|add11|add9|add4|add2|no5|no3|alt|maj7|maj9|maj11|maj13|[#b](?:5|9|11|13))',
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
          intervals.add(5);
          required.add(5);
          qualityTokens.add('sus4');
        case 'sus2':
          hasThird = false;
          intervals.add(2);
          required.add(2);
          qualityTokens.add('sus2');
        case 'add2':
        case 'add9':
          intervals.add(2);
          required.add(2);
          qualityTokens.add(lower == 'add2' ? 'add2' : 'add9');
        case 'add4':
        case 'add11':
          intervals.add(5);
          required.add(5);
          qualityTokens.add(lower == 'add4' ? 'add4' : 'add11');
        case 'add13':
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
          fifth = 6;
          hasFifth = true;
          required.add(6);
          qualityTokens.add('b5');
        case '#5':
          fifth = 8;
          hasFifth = true;
          required.add(8);
          qualityTokens.add('#5');
        case 'b9':
          intervals.add(1);
          required.add(1);
          qualityTokens.add('b9');
        case '#9':
          intervals.add(3);
          required.add(3);
          qualityTokens.add('#9');
        case '#11':
          intervals.add(6);
          required.add(6);
          qualityTokens.add('#11');
        case 'b11':
          intervals.add(4);
          required.add(4);
          qualityTokens.add('b11');
        case 'b13':
          intervals.add(8);
          required.add(8);
          qualityTokens.add('b13');
        case '#13':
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
      if (isPower || isAlteredFifth || (seventh == null && intervals.length <= 3)) {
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

    final qualitySuffix = qualityTokens.join();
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
    );
  }
}
