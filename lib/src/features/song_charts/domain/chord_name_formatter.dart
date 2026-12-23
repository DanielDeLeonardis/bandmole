import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';

/// Localizable musical vocabulary used by [ChordNameFormatter].
///
/// Defaults to [ChordNameVocabulary.english]; additional locales can supply a
/// translated instance without duplicating chord harmony logic.
class ChordNameVocabulary {
  const ChordNameVocabulary({
    this.major = 'major',
    this.minor = 'minor',
    this.dominant = 'dominant',
    this.altered = 'altered',
    this.diminished = 'diminished',
    this.halfDiminished = 'half-diminished',
    this.augmented = 'augmented',
    this.powerChordFifth = 'power chord (fifth)',
    this.sixNine = 'six-nine',
    this.sixth = 'sixth',
    this.seventh = 'seventh',
    this.ninth = 'ninth',
    this.eleventh = 'eleventh',
    this.thirteenth = 'thirteenth',
    this.diminishedFifth = 'diminished fifth',
    this.diminishedFifthFlatFive = 'diminished fifth (flat five)',
    this.augmentedFifth = 'augmented fifth',
    this.augmentedFifthSharpFive = 'augmented fifth (sharp five)',
    this.flatNinth = 'flat ninth',
    this.sharpNinth = 'sharp ninth',
    this.sharpEleventh = 'sharp eleventh',
    this.flatEleventh = 'flat eleventh',
    this.flatThirteenth = 'flat thirteenth',
    this.sharpThirteenth = 'sharp thirteenth',
    this.suspendedSecond = 'suspended second',
    this.suspendedFourth = 'suspended fourth',
    this.addedSecond = 'added second',
    this.addedFourth = 'added fourth',
    this.addedNinth = 'added ninth',
    this.addedEleventh = 'added eleventh',
    this.addedThirteenth = 'added thirteenth',
    this.noThird = 'no third',
    this.noFifth = 'no fifth',
    this.firstInversion = '1st inversion',
    this.secondInversion = '2nd inversion',
    this.thirdInversion = '3rd inversion',
    this.bassWord = 'bass',
    this.overWord = 'over',
    this.polychordWord = 'polychord',
  });

  static const ChordNameVocabulary english = ChordNameVocabulary();

  final String major;
  final String minor;
  final String dominant;
  final String altered;
  final String diminished;
  final String halfDiminished;
  final String augmented;
  final String powerChordFifth;
  final String sixNine;
  final String sixth;
  final String seventh;
  final String ninth;
  final String eleventh;
  final String thirteenth;
  final String diminishedFifth;
  final String diminishedFifthFlatFive;
  final String augmentedFifth;
  final String augmentedFifthSharpFive;
  final String flatNinth;
  final String sharpNinth;
  final String sharpEleventh;
  final String flatEleventh;
  final String flatThirteenth;
  final String sharpThirteenth;
  final String suspendedSecond;
  final String suspendedFourth;
  final String addedSecond;
  final String addedFourth;
  final String addedNinth;
  final String addedEleventh;
  final String addedThirteenth;
  final String noThird;
  final String noFifth;
  final String firstInversion;
  final String secondInversion;
  final String thirdInversion;
  final String bassWord;
  final String overWord;
  final String polychordWord;
}

/// Pure-Dart formatter that turns any [ParsedChord] (or chord symbol) into an
/// accurate, plain-English (or [ChordNameVocabulary]-localized) musical name
/// suitable for chart cards, dropdown rows, and performance popovers.
class ChordNameFormatter {
  const ChordNameFormatter._();

  /// Formats [symbol] into its full musical name, or returns an empty string
  /// if [symbol] cannot be parsed as a valid chord.
  static String fullNameForSymbol(
    String symbol, {
    ChordNameVocabulary vocabulary = ChordNameVocabulary.english,
  }) {
    final parsed = ParsedChord.tryParse(symbol);
    if (parsed == null) return '';
    return fullName(parsed, vocabulary: vocabulary);
  }

  /// Formats [chord] into its full musical name using [vocabulary].
  static String fullName(
    ParsedChord chord, {
    ChordNameVocabulary vocabulary = ChordNameVocabulary.english,
  }) {
    if (chord.isPolychord) {
      final upperName = _formatBaseChord(chord.upperChord!, vocabulary);
      final lowerName = _formatBaseChord(chord.lowerChord!, vocabulary);
      return '$upperName ${vocabulary.overWord} $lowerName (${vocabulary.polychordWord})';
    }

    final base = _formatBaseChord(chord, vocabulary);
    if (!chord.isSlashChord || chord.bassName == null) {
      return base;
    }

    final bass = chord.bassName!;
    switch (chord.inversion) {
      case ChordInversion.rootPosition:
        return base;
      case ChordInversion.firstInversion:
        return '$base — ${vocabulary.firstInversion} ($bass ${vocabulary.bassWord})';
      case ChordInversion.secondInversion:
        return '$base — ${vocabulary.secondInversion} ($bass ${vocabulary.bassWord})';
      case ChordInversion.thirdInversion:
        return '$base — ${vocabulary.thirdInversion} ($bass ${vocabulary.bassWord})';
      case ChordInversion.slashNonChordTone:
        return '$base ${vocabulary.overWord} $bass ${vocabulary.bassWord}';
    }
  }

  static String _formatBaseChord(ParsedChord chord, ChordNameVocabulary v) {
    final root = chord.rootName;
    final tokens = chord.qualityTokens;

    if (tokens.isEmpty) {
      return '$root ${v.major}';
    }

    var idx = 0;
    final parts = <String>[root];

    // Check special leading qualities first.
    final first = tokens[0];

    if (first == '5' && tokens.length == 1) {
      return '$root ${v.powerChordFifth}';
    }
    if (first == 'm7b5') {
      parts.add('${v.halfDiminished} ${v.seventh}');
      idx = 1;
    } else if (first == 'dim7') {
      parts.add('${v.diminished} ${v.seventh}');
      idx = 1;
    } else if (first == 'dim') {
      if (tokens.length >= 2 && tokens[1] == 'maj7') {
        parts.add('${v.diminished} ${v.major} ${v.seventh}');
        idx = 2;
      } else {
        parts.add(v.diminished);
        idx = 1;
      }
    } else if (first == 'aug') {
      if (tokens.length >= 2 && _extensionWord(tokens[1], v) != null) {
        parts.add('${v.augmented} ${_extensionWord(tokens[1], v)}');
        idx = 2;
      } else {
        parts.add(v.augmented);
        idx = 1;
      }
    } else if (first == 'mMaj') {
      if (tokens.length >= 2 && _extensionWord(tokens[1], v) != null) {
        parts.add('${v.minor} ${v.major} ${_extensionWord(tokens[1], v)}');
        idx = 2;
      } else {
        parts.add('${v.minor} ${v.major} ${v.seventh}');
        idx = 1;
      }
    } else if (first == 'm') {
      if (tokens.length >= 3 && tokens[1] == '7' && tokens[2] == 'b5') {
        parts.add('${v.halfDiminished} ${v.seventh}');
        idx = 3;
      } else if (tokens.length >= 2 && tokens[1] == '6/9') {
        parts.add('${v.minor} ${v.sixNine}');
        idx = 2;
      } else if (tokens.length >= 2 && tokens[1] == '6') {
        parts.add('${v.minor} ${v.sixth}');
        idx = 2;
      } else if (tokens.length >= 2 && _majExtensionWord(tokens[1], v) != null) {
        parts.add('${v.minor} ${v.major} ${_majExtensionWord(tokens[1], v)}');
        idx = 2;
      } else if (tokens.length >= 2 && _extensionWord(tokens[1], v) != null) {
        parts.add('${v.minor} ${_extensionWord(tokens[1], v)}');
        idx = 2;
      } else {
        parts.add(v.minor);
        idx = 1;
      }
    } else if (first == 'maj') {
      if (tokens.length >= 2 && _extensionWord(tokens[1], v) != null) {
        parts.add('${v.major} ${_extensionWord(tokens[1], v)}');
        idx = 2;
      } else {
        parts.add('${v.major} ${v.seventh}');
        idx = 1;
      }
    } else if (first == '6/9') {
      parts.add('${v.major} ${v.sixNine}');
      idx = 1;
    } else if (first == '6') {
      parts.add('${v.major} ${v.sixth}');
      idx = 1;
    } else if (first == '7' && tokens.contains('alt')) {
      parts.add('${v.altered} ${v.dominant} ${v.seventh}');
      idx = 1;
    } else if (_extensionWord(first, v) != null) {
      parts.add('${v.dominant} ${_extensionWord(first, v)}');
      idx = 1;
    } else if (first == 'sus2') {
      parts.add(v.suspendedSecond);
      idx = 1;
    } else if (first == 'sus4') {
      parts.add(v.suspendedFourth);
      idx = 1;
    } else if (first == 'b5' && tokens.length == 1) {
      return '$root ${v.major} ${v.diminishedFifthFlatFive}';
    } else if (first == '#5' && tokens.length == 1) {
      return '$root ${v.major} ${v.augmentedFifthSharpFive}';
    } else {
      parts.add(v.major);
    }

    // Append remaining modifiers, alterations, additions, and omissions.
    final omissions = <String>[];
    for (var i = idx; i < tokens.length; i++) {
      final token = tokens[i];
      switch (token) {
        case 'alt':
          if (!parts.last.startsWith(v.altered)) {
            parts.add(v.altered);
          }
        case 'b5':
          parts.add(v.diminishedFifth);
        case '#5':
          parts.add(v.augmentedFifth);
        case 'b9':
          parts.add(v.flatNinth);
        case '#9':
          parts.add(v.sharpNinth);
        case '#11':
          parts.add(v.sharpEleventh);
        case 'b11':
          parts.add(v.flatEleventh);
        case 'b13':
          parts.add(v.flatThirteenth);
        case '#13':
          parts.add(v.sharpThirteenth);
        case 'sus2':
          parts.add(v.suspendedSecond);
        case 'sus4':
          parts.add(v.suspendedFourth);
        case 'add2':
          parts.add(v.addedSecond);
        case 'add4':
          parts.add(v.addedFourth);
        case 'add9':
          parts.add(v.addedNinth);
        case 'add11':
          parts.add(v.addedEleventh);
        case 'add13':
          parts.add(v.addedThirteenth);
        case 'maj7':
          parts.add('${v.major} ${v.seventh}');
        case 'maj9':
          parts.add('${v.major} ${v.ninth}');
        case 'maj11':
          parts.add('${v.major} ${v.eleventh}');
        case 'maj13':
          parts.add('${v.major} ${v.thirteenth}');
        case 'no3':
          omissions.add(v.noThird);
        case 'no5':
          omissions.add(v.noFifth);
        default:
          parts.add(token);
      }
    }

    final baseText = parts.join(' ');
    if (omissions.isEmpty) return baseText;
    return '$baseText (${omissions.join(', ')})';
  }

  static String? _extensionWord(String token, ChordNameVocabulary v) {
    switch (token) {
      case '7':
        return v.seventh;
      case '9':
        return v.ninth;
      case '11':
        return v.eleventh;
      case '13':
        return v.thirteenth;
      default:
        return null;
    }
  }

  static String? _majExtensionWord(String token, ChordNameVocabulary v) {
    switch (token) {
      case 'maj7':
        return v.seventh;
      case 'maj9':
        return v.ninth;
      case 'maj11':
        return v.eleventh;
      case 'maj13':
        return v.thirteenth;
      default:
        return null;
    }
  }
}
