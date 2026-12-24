import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_charts/domain/scale_library.dart';

/// Stable role identifier for closely related modulation keys.
enum CircleRelatedKeyRole {
  dominant('dominant'),
  subdominant('subdominant'),
  relative('relative'),
  parallel('parallel');

  const CircleRelatedKeyRole(this.id);
  final String id;
}

/// A closely related key target on the Circle of Fifths.
class CircleRelatedKey {
  const CircleRelatedKey({
    required this.role,
    required this.keyLabel,
    required this.sectorIndex,
    required this.isMinor,
    this.useEnharmonic = false,
  });

  final CircleRelatedKeyRole role;
  final String keyLabel;
  final int sectorIndex;
  final bool isMinor;
  final bool useEnharmonic;
}

/// Stable identifier for common harmonic progressions so UI layers can
/// localize progression names cleanly.
enum CircleProgressionId {
  popAxis,
  jazzTurnaround,
  classicRockFolk,
  dooWop,
  andalusianMinor,
  minorCadence,
  minorJazzTurnaround,
  rockMinor,
}

/// One of the 12 clockwise sectors around the Circle of Fifths.
class CircleOfFifthsSector {
  const CircleOfFifthsSector({
    required this.index,
    required this.majorPitchClass,
    required this.majorLabel,
    required this.majorPrimaryKey,
    required this.minorPitchClass,
    required this.minorLabel,
    required this.minorPrimaryKey,
    required this.sharps,
    required this.flats,
    required this.preferFlats,
    this.enharmonicMajorKey,
    this.enharmonicMinorKey,
    this.enharmonicSharps = 0,
    this.enharmonicFlats = 0,
  });

  /// Clockwise sector index (`0` = C/Am at 12 o'clock, `1` = G/Em, ..., `11` = F/Dm).
  final int index;
  final int majorPitchClass;
  final String majorLabel;
  final String majorPrimaryKey;
  final int minorPitchClass;
  final String minorLabel;
  final String minorPrimaryKey;
  final int sharps;
  final int flats;
  final bool preferFlats;
  final String? enharmonicMajorKey;
  final String? enharmonicMinorKey;
  final int enharmonicSharps;
  final int enharmonicFlats;

  bool get hasEnharmonic => enharmonicMajorKey != null;

  int sharpsFor({bool useEnharmonic = false}) =>
      useEnharmonic && hasEnharmonic ? enharmonicSharps : sharps;

  int flatsFor({bool useEnharmonic = false}) =>
      useEnharmonic && hasEnharmonic ? enharmonicFlats : flats;

  bool preferFlatsFor({bool useEnharmonic = false}) =>
      flatsFor(useEnharmonic: useEnharmonic) > 0;

  String majorKeyFor({bool useEnharmonic = false}) =>
      useEnharmonic && enharmonicMajorKey != null
      ? enharmonicMajorKey!
      : majorPrimaryKey;

  String minorKeyFor({bool useEnharmonic = false}) =>
      useEnharmonic && enharmonicMinorKey != null
      ? enharmonicMinorKey!
      : minorPrimaryKey;

  List<String> accidentalsFor({bool useEnharmonic = false}) {
    final s = sharpsFor(useEnharmonic: useEnharmonic);
    final f = flatsFor(useEnharmonic: useEnharmonic);
    if (s > 0) return CircleOfFifths.sharpOrder.sublist(0, s);
    if (f > 0) return CircleOfFifths.flatOrder.sublist(0, f);
    return const <String>[];
  }

  List<String> get accidentals => accidentalsFor();

  String get signatureSummary {
    if (sharps == 0 && flats == 0) return '0 sharps / 0 flats';
    if (sharps > 0) return '$sharps sharp${sharps == 1 ? '' : 's'}';
    return '$flats flat${flats == 1 ? '' : 's'}';
  }
}

/// A common chord progression realized in the active key.
class KeyProgression {
  const KeyProgression({
    required this.id,
    required this.name,
    required this.romanNumerals,
    required this.chords,
  });

  final CircleProgressionId id;
  final String name;
  final String romanNumerals;
  final List<String> chords;
}

/// Active selection state and computed harmonic detail on the Circle of Fifths.
class CircleOfFifthsDetail {
  const CircleOfFifthsDetail({
    required this.sector,
    required this.isMinor,
    required this.useEnharmonic,
    required this.primaryKeyLabel,
    required this.sharps,
    required this.flats,
    required this.accidentals,
    required this.keyName,
    required this.diatonicChords,
    required this.dominantSectorIndex,
    required this.subdominantSectorIndex,
    required this.parallelSectorIndex,
    required this.relatedKeys,
    required this.relatedKeyList,
    required this.progressions,
  });

  final CircleOfFifthsSector sector;
  final bool isMinor;
  final bool useEnharmonic;
  final String primaryKeyLabel;
  final int sharps;
  final int flats;
  final List<String> accidentals;
  final String keyName;
  final List<ScaleDiatonicChord> diatonicChords;
  final int dominantSectorIndex;
  final int subdominantSectorIndex;
  final int parallelSectorIndex;
  final Map<String, String> relatedKeys;
  final List<CircleRelatedKey> relatedKeyList;
  final List<KeyProgression> progressions;
}

/// Pure-Dart Circle of Fifths theory model covering key signatures, relative
/// and parallel modulations, diatonic harmony, common progressions, and song
/// `{key}` synchronization.
class CircleOfFifths {
  const CircleOfFifths._();

  static const List<String> sharpOrder = <String>[
    'F#',
    'C#',
    'G#',
    'D#',
    'A#',
    'E#',
    'B#',
  ];

  static const List<String> flatOrder = <String>[
    'Bb',
    'Eb',
    'Ab',
    'Db',
    'Gb',
    'Cb',
    'Fb',
  ];

  /// Staff step positions from the bottom line (`0` = bottom line, `8` = top line)
  /// for vector treble-clef key signature glyphs.
  static const List<double> trebleSharpSteps = <double>[
    8.0,
    5.0,
    9.0,
    6.0,
    3.0,
    7.0,
    4.0,
  ];

  static const List<double> trebleFlatSteps = <double>[
    4.0,
    7.0,
    3.0,
    6.0,
    2.0,
    5.0,
    1.0,
  ];

  static const List<CircleOfFifthsSector> sectors = <CircleOfFifthsSector>[
    CircleOfFifthsSector(
      index: 0,
      majorPitchClass: 0,
      majorLabel: 'C',
      majorPrimaryKey: 'C',
      minorPitchClass: 9,
      minorLabel: 'Am',
      minorPrimaryKey: 'Am',
      sharps: 0,
      flats: 0,
      preferFlats: false,
    ),
    CircleOfFifthsSector(
      index: 1,
      majorPitchClass: 7,
      majorLabel: 'G',
      majorPrimaryKey: 'G',
      minorPitchClass: 4,
      minorLabel: 'Em',
      minorPrimaryKey: 'Em',
      sharps: 1,
      flats: 0,
      preferFlats: false,
    ),
    CircleOfFifthsSector(
      index: 2,
      majorPitchClass: 2,
      majorLabel: 'D',
      majorPrimaryKey: 'D',
      minorPitchClass: 11,
      minorLabel: 'Bm',
      minorPrimaryKey: 'Bm',
      sharps: 2,
      flats: 0,
      preferFlats: false,
    ),
    CircleOfFifthsSector(
      index: 3,
      majorPitchClass: 9,
      majorLabel: 'A',
      majorPrimaryKey: 'A',
      minorPitchClass: 6,
      minorLabel: 'F#m',
      minorPrimaryKey: 'F#m',
      sharps: 3,
      flats: 0,
      preferFlats: false,
    ),
    CircleOfFifthsSector(
      index: 4,
      majorPitchClass: 4,
      majorLabel: 'E',
      majorPrimaryKey: 'E',
      minorPitchClass: 1,
      minorLabel: 'C#m',
      minorPrimaryKey: 'C#m',
      sharps: 4,
      flats: 0,
      preferFlats: false,
    ),
    CircleOfFifthsSector(
      index: 5,
      majorPitchClass: 11,
      majorLabel: 'B/Cb',
      majorPrimaryKey: 'B',
      minorPitchClass: 8,
      minorLabel: 'G#m/Abm',
      minorPrimaryKey: 'G#m',
      sharps: 5,
      flats: 0,
      preferFlats: false,
      enharmonicMajorKey: 'Cb',
      enharmonicMinorKey: 'Abm',
      enharmonicSharps: 0,
      enharmonicFlats: 7,
    ),
    CircleOfFifthsSector(
      index: 6,
      majorPitchClass: 6,
      majorLabel: 'F#/Gb',
      majorPrimaryKey: 'F#',
      minorPitchClass: 3,
      minorLabel: 'D#m/Ebm',
      minorPrimaryKey: 'D#m',
      sharps: 6,
      flats: 0,
      preferFlats: false,
      enharmonicMajorKey: 'Gb',
      enharmonicMinorKey: 'Ebm',
      enharmonicSharps: 0,
      enharmonicFlats: 6,
    ),
    CircleOfFifthsSector(
      index: 7,
      majorPitchClass: 1,
      majorLabel: 'Db/C#',
      majorPrimaryKey: 'Db',
      minorPitchClass: 10,
      minorLabel: 'Bbm/A#m',
      minorPrimaryKey: 'Bbm',
      sharps: 0,
      flats: 5,
      preferFlats: true,
      enharmonicMajorKey: 'C#',
      enharmonicMinorKey: 'A#m',
      enharmonicSharps: 7,
      enharmonicFlats: 0,
    ),
    CircleOfFifthsSector(
      index: 8,
      majorPitchClass: 8,
      majorLabel: 'Ab',
      majorPrimaryKey: 'Ab',
      minorPitchClass: 5,
      minorLabel: 'Fm',
      minorPrimaryKey: 'Fm',
      sharps: 0,
      flats: 4,
      preferFlats: true,
    ),
    CircleOfFifthsSector(
      index: 9,
      majorPitchClass: 3,
      majorLabel: 'Eb',
      majorPrimaryKey: 'Eb',
      minorPitchClass: 0,
      minorLabel: 'Cm',
      minorPrimaryKey: 'Cm',
      sharps: 0,
      flats: 3,
      preferFlats: true,
    ),
    CircleOfFifthsSector(
      index: 10,
      majorPitchClass: 10,
      majorLabel: 'Bb',
      majorPrimaryKey: 'Bb',
      minorPitchClass: 7,
      minorLabel: 'Gm',
      minorPrimaryKey: 'Gm',
      sharps: 0,
      flats: 2,
      preferFlats: true,
    ),
    CircleOfFifthsSector(
      index: 11,
      majorPitchClass: 5,
      majorLabel: 'F',
      majorPrimaryKey: 'F',
      minorPitchClass: 2,
      minorLabel: 'Dm',
      minorPrimaryKey: 'Dm',
      sharps: 0,
      flats: 1,
      preferFlats: true,
    ),
  ];

  static CircleOfFifthsDetail detailFor({
    required int sectorIndex,
    required bool isMinor,
    bool useEnharmonic = false,
  }) {
    final idx = ((sectorIndex % 12) + 12) % 12;
    final sector = sectors[idx];
    final effectiveEnharmonic = useEnharmonic && sector.hasEnharmonic;
    final dominantIdx = (idx + 1) % 12;
    final subdominantIdx = (idx + 11) % 12;
    final parallelIdx = isMinor ? (idx + 3) % 12 : (idx + 9) % 12;

    final scaleDef = ScaleLibrary.byId(isMinor ? 'natural_minor' : 'major');
    final rootPc = isMinor ? sector.minorPitchClass : sector.majorPitchClass;
    final preferFlats = sector.preferFlatsFor(
      useEnharmonic: effectiveEnharmonic,
    );
    final scale = ScaleLibrary.build(
      rootPitchClass: rootPc,
      scale: scaleDef,
      preferFlats: preferFlats,
    );
    final chords = scale.diatonicChords;

    final domSector = sectors[dominantIdx];
    final subSector = sectors[subdominantIdx];
    final parSector = sectors[parallelIdx];

    final domEnharmonic =
        effectiveEnharmonic &&
        domSector.hasEnharmonic &&
        domSector.preferFlatsFor(useEnharmonic: true) == preferFlats;
    final subEnharmonic =
        effectiveEnharmonic &&
        subSector.hasEnharmonic &&
        subSector.preferFlatsFor(useEnharmonic: true) == preferFlats;
    final parEnharmonic =
        parSector.hasEnharmonic &&
        parSector.preferFlatsFor(useEnharmonic: true) == preferFlats;

    final domLabel = isMinor
        ? domSector.minorKeyFor(useEnharmonic: domEnharmonic)
        : domSector.majorKeyFor(useEnharmonic: domEnharmonic);
    final subLabel = isMinor
        ? subSector.minorKeyFor(useEnharmonic: subEnharmonic)
        : subSector.majorKeyFor(useEnharmonic: subEnharmonic);
    final relLabel = isMinor
        ? sector.majorKeyFor(useEnharmonic: effectiveEnharmonic)
        : sector.minorKeyFor(useEnharmonic: effectiveEnharmonic);
    final parLabel = isMinor
        ? parSector.majorKeyFor(useEnharmonic: parEnharmonic)
        : parSector.minorKeyFor(useEnharmonic: parEnharmonic);

    final related = isMinor
        ? <String, String>{
            'Dominant': domLabel,
            'Subdominant': subLabel,
            'Relative Major': relLabel,
            'Parallel Major': parLabel,
          }
        : <String, String>{
            'Dominant': domLabel,
            'Subdominant': subLabel,
            'Relative Minor': relLabel,
            'Parallel Minor': parLabel,
          };

    final relatedList = <CircleRelatedKey>[
      CircleRelatedKey(
        role: CircleRelatedKeyRole.dominant,
        keyLabel: domLabel,
        sectorIndex: dominantIdx,
        isMinor: isMinor,
        useEnharmonic: domEnharmonic,
      ),
      CircleRelatedKey(
        role: CircleRelatedKeyRole.subdominant,
        keyLabel: subLabel,
        sectorIndex: subdominantIdx,
        isMinor: isMinor,
        useEnharmonic: subEnharmonic,
      ),
      CircleRelatedKey(
        role: CircleRelatedKeyRole.relative,
        keyLabel: relLabel,
        sectorIndex: idx,
        isMinor: !isMinor,
        useEnharmonic: effectiveEnharmonic,
      ),
      CircleRelatedKey(
        role: CircleRelatedKeyRole.parallel,
        keyLabel: parLabel,
        sectorIndex: parallelIdx,
        isMinor: !isMinor,
        useEnharmonic: parEnharmonic,
      ),
    ];

    final progressions = _buildProgressions(chords, isMinor: isMinor);
    final primaryKeyLabel = isMinor
        ? sector.minorKeyFor(useEnharmonic: effectiveEnharmonic)
        : sector.majorKeyFor(useEnharmonic: effectiveEnharmonic);
    final keyName = isMinor
        ? '$primaryKeyLabel (Minor)'
        : '$primaryKeyLabel Major';

    return CircleOfFifthsDetail(
      sector: sector,
      isMinor: isMinor,
      useEnharmonic: effectiveEnharmonic,
      primaryKeyLabel: primaryKeyLabel,
      sharps: sector.sharpsFor(useEnharmonic: effectiveEnharmonic),
      flats: sector.flatsFor(useEnharmonic: effectiveEnharmonic),
      accidentals: sector.accidentalsFor(useEnharmonic: effectiveEnharmonic),
      keyName: keyName,
      diatonicChords: chords,
      dominantSectorIndex: dominantIdx,
      subdominantSectorIndex: subdominantIdx,
      parallelSectorIndex: parallelIdx,
      relatedKeys: related,
      relatedKeyList: List<CircleRelatedKey>.unmodifiable(relatedList),
      progressions: progressions,
    );
  }

  /// Resolves a song's `{key}` directive (optionally transposed by
  /// [transposeSemitones]) to a Circle of Fifths sector, Major/Minor ring,
  /// and enharmonic spelling flag (e.g. `Gb` → sector 6 with `useEnharmonic: true`).
  static ({int sectorIndex, bool isMinor, bool useEnharmonic})? resolveSongKey(
    String? rawKey, {
    int transposeSemitones = 0,
  }) {
    final trimmed = rawKey?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;

    var cleaned = trimmed
        .replaceAll('♯', '#')
        .replaceAll('♭', 'b')
        .replaceAll(RegExp(r'\s+major$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+minor$', caseSensitive: false), 'm')
        .replaceAll(RegExp(r'\s+min$', caseSensitive: false), 'm')
        .trim();
    if (transposeSemitones % 12 != 0) {
      cleaned = SongFormatter.transposeChord(cleaned, transposeSemitones);
    }

    final parsed = ParsedChord.tryParse(cleaned);
    if (parsed == null) return null;

    final isMinor =
        parsed.intervals.contains(3) && !parsed.intervals.contains(4);
    for (final sector in sectors) {
      final targetPc = isMinor
          ? sector.minorPitchClass
          : sector.majorPitchClass;
      if (targetPc == parsed.rootPitchClass) {
        final enharmonicTarget = isMinor
            ? sector.enharmonicMinorKey
            : sector.enharmonicMajorKey;
        final normalizedRoot = parsed.rootName.toLowerCase();
        final useEnharmonic =
            enharmonicTarget != null &&
            enharmonicTarget.toLowerCase().startsWith(normalizedRoot);
        return (
          sectorIndex: sector.index,
          isMinor: isMinor,
          useEnharmonic: useEnharmonic,
        );
      }
    }
    return null;
  }

  static List<KeyProgression> _buildProgressions(
    List<ScaleDiatonicChord> chords, {
    required bool isMinor,
  }) {
    if (chords.length < 7) return const <KeyProgression>[];
    String triad(int degree) => chords[degree - 1].triadSymbol;
    String seventh(int degree) =>
        chords[degree - 1].seventhSymbol ?? chords[degree - 1].triadSymbol;

    if (!isMinor) {
      return <KeyProgression>[
        KeyProgression(
          id: CircleProgressionId.popAxis,
          name: 'Pop / Axis',
          romanNumerals: 'I – V – vi – IV',
          chords: <String>[triad(1), triad(5), triad(6), triad(4)],
        ),
        KeyProgression(
          id: CircleProgressionId.jazzTurnaround,
          name: 'Jazz Turnaround',
          romanNumerals: 'ii7 – V7 – Imaj7',
          chords: <String>[seventh(2), seventh(5), seventh(1)],
        ),
        KeyProgression(
          id: CircleProgressionId.classicRockFolk,
          name: 'Classic Rock / Folk',
          romanNumerals: 'I – IV – V',
          chords: <String>[triad(1), triad(4), triad(5)],
        ),
        KeyProgression(
          id: CircleProgressionId.dooWop,
          name: '50s Doo-Wop',
          romanNumerals: 'I – vi – IV – V',
          chords: <String>[triad(1), triad(6), triad(4), triad(5)],
        ),
      ];
    }

    // For minor progressions, also derive harmonic-minor dominant V7 chord.
    final vRoot = triad(5).replaceFirst(RegExp(r'm$'), '');
    return <KeyProgression>[
      KeyProgression(
        id: CircleProgressionId.andalusianMinor,
        name: 'Andalusian / Pop Minor',
        romanNumerals: 'i – VI – III – VII',
        chords: <String>[triad(1), triad(6), triad(3), triad(7)],
      ),
      KeyProgression(
        id: CircleProgressionId.minorCadence,
        name: 'Minor Cadence',
        romanNumerals: 'i – iv – V7',
        chords: <String>[triad(1), triad(4), '${vRoot}7'],
      ),
      KeyProgression(
        id: CircleProgressionId.minorJazzTurnaround,
        name: 'Minor Jazz Turnaround',
        romanNumerals: 'ii°7 – V7 – i',
        chords: <String>[seventh(2), '${vRoot}7', seventh(1)],
      ),
      KeyProgression(
        id: CircleProgressionId.rockMinor,
        name: 'Rock Minor',
        romanNumerals: 'i – VII – VI – VII',
        chords: <String>[triad(1), triad(7), triad(6), triad(7)],
      ),
    ];
  }
}
