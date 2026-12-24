import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';

/// Broad grouping for scales and modes in the Music Theory Studio.
enum ScaleFamily {
  diatonicAndCore('diatonic_core'),
  modes('modes'),
  syntheticAndWorld('synthetic_world');

  const ScaleFamily(this.id);

  final String id;
}

/// Optional neck position box filter for fretted scale visualization.
enum ScalePositionBox {
  fullNeck('full_neck', 0, 15),
  box1('box_1', 0, 4),
  box2('box_2', 3, 7),
  box3('box_3', 5, 9),
  box4('box_4', 8, 12),
  box5('box_5', 11, 15);

  const ScalePositionBox(this.id, this.minFret, this.maxFret);

  final String id;
  final int minFret;
  final int maxFret;
}

/// Definition of a musical scale or mode.
class ScaleDefinition {
  const ScaleDefinition({
    required this.id,
    required this.name,
    required this.family,
    required this.intervals,
    required this.degreeLabels,
    required this.mood,
    required this.genreNotes,
    this.characteristicIntervals = const <int>{},
    this.parentMajorOffset,
    this.parentScaleLabel,
    this.aliases = const <String>[],
  });

  final String id;
  final String name;
  final ScaleFamily family;

  /// Semitone offsets from the root (`0..11`), sorted ascending.
  final List<int> intervals;

  /// Degree labels corresponding 1:1 with [intervals] (e.g. `1`, `b3`, `#4`).
  final List<String> degreeLabels;

  /// Intervals that give this scale/mode its signature color (highlighted on the neck).
  final Set<int> characteristicIntervals;

  /// Semitones from this mode's root to its parent Major key (`0..11`), if diatonic.
  final int? parentMajorOffset;

  /// Descriptive label when parent is non-Major (e.g. `Harmonic Minor` / `Melodic Minor`).
  final String? parentScaleLabel;

  final String mood;
  final String genreNotes;
  final List<String> aliases;

  String get formula => degreeLabels.join(' ');
}

/// A diatonic triad or seventh chord derived from a scale degree.
class ScaleDiatonicChord {
  const ScaleDiatonicChord({
    required this.degreeIndex,
    required this.romanNumeral,
    required this.triadSymbol,
    required this.seventhSymbol,
  });

  final int degreeIndex;
  final String romanNumeral;
  final String triadSymbol;
  final String? seventhSymbol;
}

/// A single playable scale note plotted on a fretted instrument neck.
class ScaleFretNote {
  const ScaleFretNote({
    required this.stringIndex,
    required this.fret,
    required this.midi,
    required this.pitchClass,
    required this.noteName,
    required this.degreeLabel,
    required this.isRoot,
    required this.isCharacteristic,
  });

  final int stringIndex;
  final int fret;
  final int midi;
  final int pitchClass;
  final String noteName;
  final String degreeLabel;
  final bool isRoot;
  final bool isCharacteristic;
}

/// Computed concrete realization of a [ScaleDefinition] at a specific root.
class ScaleInstance {
  const ScaleInstance({
    required this.definition,
    required this.rootPitchClass,
    required this.rootName,
    required this.preferFlats,
    required this.notes,
    required this.pitchClasses,
    required this.characteristicPitchClasses,
    required this.diatonicChords,
    this.relativeParentSummary,
  });

  final ScaleDefinition definition;
  final int rootPitchClass;
  final String rootName;
  final bool preferFlats;
  final List<String> notes;
  final List<int> pitchClasses;
  final Set<int> characteristicPitchClasses;
  final List<ScaleDiatonicChord> diatonicChords;
  final String? relativeParentSummary;

  /// Keyboard keys (`0..23`) representing one octave of this scale starting at root.
  List<int> get keyboardKeys {
    final keys = <int>[];
    for (final interval in definition.intervals) {
      final key = rootPitchClass + interval;
      if (key < 24) keys.add(key);
    }
    final octaveRoot = rootPitchClass + 12;
    if (octaveRoot < 24) keys.add(octaveRoot);
    return List<int>.unmodifiable(keys);
  }

  String degreeForPitchClass(int pitchClass) {
    final idx = pitchClasses.indexOf(pitchClass % 12);
    if (idx < 0 || idx >= definition.degreeLabels.length) return '';
    return definition.degreeLabels[idx];
  }

  String noteForPitchClass(int pitchClass) {
    final idx = pitchClasses.indexOf(pitchClass % 12);
    if (idx >= 0 && idx < notes.length) return notes[idx];
    return ChordInstrument.pitchClassName(
      pitchClass,
      preferFlats: preferFlats,
    );
  }
}

/// Offline music-theory catalog of major, minor, modal, and synthetic scales
/// with enharmonic note spelling, diatonic chord harmonization, and multi-tuning
/// fretboard position solving.
class ScaleLibrary {
  const ScaleLibrary._();

  static const List<String> _sharpRoots = <String>[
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

  static const List<String> _flatRoots = <String>[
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

  static const List<String> _letters = <String>[
    'C',
    'D',
    'E',
    'F',
    'G',
    'A',
    'B',
  ];

  static const Map<String, int> _letterPitch = <String, int>{
    'C': 0,
    'D': 2,
    'E': 4,
    'F': 5,
    'G': 7,
    'A': 9,
    'B': 11,
  };

  static String rootNameFor(int pitchClass, {required bool preferFlats}) {
    final normalized = ((pitchClass % 12) + 12) % 12;
    return preferFlats ? _flatRoots[normalized] : _sharpRoots[normalized];
  }

  static const List<ScaleDefinition> allScales = <ScaleDefinition>[
    // ── Diatonic & Core ──
    ScaleDefinition(
      id: 'major',
      name: 'Major (Ionian)',
      family: ScaleFamily.diatonicAndCore,
      intervals: <int>[0, 2, 4, 5, 7, 9, 11],
      degreeLabels: <String>['1', '2', '3', '4', '5', '6', '7'],
      characteristicIntervals: <int>{4, 11},
      parentMajorOffset: 0,
      mood: 'Bright, resolved, joyful',
      genreNotes: 'Pop, folk, country, rock, classical foundations',
      aliases: <String>['ionian', 'diatonic major'],
    ),
    ScaleDefinition(
      id: 'natural_minor',
      name: 'Natural Minor (Aeolian)',
      family: ScaleFamily.diatonicAndCore,
      intervals: <int>[0, 2, 3, 5, 7, 8, 10],
      degreeLabels: <String>['1', '2', 'b3', '4', '5', 'b6', 'b7'],
      characteristicIntervals: <int>{3, 8},
      parentMajorOffset: 3,
      mood: 'Melancholic, dark, expressive',
      genreNotes: 'Rock ballads, folk, pop, metal',
      aliases: <String>['aeolian', 'minor'],
    ),
    ScaleDefinition(
      id: 'harmonic_minor',
      name: 'Harmonic Minor',
      family: ScaleFamily.diatonicAndCore,
      intervals: <int>[0, 2, 3, 5, 7, 8, 11],
      degreeLabels: <String>['1', '2', 'b3', '4', '5', 'b6', '7'],
      characteristicIntervals: <int>{8, 11},
      mood: 'Dramatic, neoclassical, tense',
      genreNotes: 'Classical, flamenco, neoclassical metal, minor jazz V7',
    ),
    ScaleDefinition(
      id: 'melodic_minor',
      name: 'Melodic Minor (Jazz Ascending)',
      family: ScaleFamily.diatonicAndCore,
      intervals: <int>[0, 2, 3, 5, 7, 9, 11],
      degreeLabels: <String>['1', '2', 'b3', '4', '5', '6', '7'],
      characteristicIntervals: <int>{3, 9, 11},
      mood: 'Sophisticated, smooth, modern',
      genreNotes: 'Jazz minor tonics (mMaj7), fusion',
      aliases: <String>['jazz minor'],
    ),
    ScaleDefinition(
      id: 'major_pentatonic',
      name: 'Major Pentatonic',
      family: ScaleFamily.diatonicAndCore,
      intervals: <int>[0, 2, 4, 7, 9],
      degreeLabels: <String>['1', '2', '3', '5', '6'],
      characteristicIntervals: <int>{4, 9},
      parentMajorOffset: 0,
      mood: 'Open, uplifting, vocal',
      genreNotes: 'Country, southern rock, folk, pop melodies',
    ),
    ScaleDefinition(
      id: 'minor_pentatonic',
      name: 'Minor Pentatonic',
      family: ScaleFamily.diatonicAndCore,
      intervals: <int>[0, 3, 5, 7, 10],
      degreeLabels: <String>['1', 'b3', '4', '5', 'b7'],
      characteristicIntervals: <int>{3, 10},
      parentMajorOffset: 3,
      mood: 'Raw, versatile, punchy',
      genreNotes: 'Rock, blues, funk, pop soloing staple',
    ),
    ScaleDefinition(
      id: 'minor_blues',
      name: 'Minor Blues',
      family: ScaleFamily.diatonicAndCore,
      intervals: <int>[0, 3, 5, 6, 7, 10],
      degreeLabels: <String>['1', 'b3', '4', 'b5', '5', 'b7'],
      characteristicIntervals: <int>{6},
      parentMajorOffset: 3,
      mood: 'Gritty, soulful, expressive',
      genreNotes: '12-bar blues, classic rock, funk, soul',
      aliases: <String>['blues'],
    ),
    ScaleDefinition(
      id: 'major_blues',
      name: 'Major Blues',
      family: ScaleFamily.diatonicAndCore,
      intervals: <int>[0, 2, 3, 4, 7, 9],
      degreeLabels: <String>['1', '2', 'b3', '3', '5', '6'],
      characteristicIntervals: <int>{3, 4},
      parentMajorOffset: 0,
      mood: 'Sweet, upbeat, swinging',
      genreNotes: 'Country blues, swing, Motown, gospel',
    ),

    // ── Modes (7 Major modes + Harmonic/Melodic Minor modes) ──
    ScaleDefinition(
      id: 'ionian',
      name: 'Ionian (Mode I)',
      family: ScaleFamily.modes,
      intervals: <int>[0, 2, 4, 5, 7, 9, 11],
      degreeLabels: <String>['1', '2', '3', '4', '5', '6', '7'],
      characteristicIntervals: <int>{4, 11},
      parentMajorOffset: 0,
      mood: 'Stable, bright, diatonic home',
      genreNotes: 'Major key melodies & pop/rock progressions',
    ),
    ScaleDefinition(
      id: 'dorian',
      name: 'Dorian (Mode II)',
      family: ScaleFamily.modes,
      intervals: <int>[0, 2, 3, 5, 7, 9, 10],
      degreeLabels: <String>['1', '2', 'b3', '4', '5', '♮6', 'b7'],
      characteristicIntervals: <int>{9},
      parentMajorOffset: 10,
      mood: 'Groovy, bittersweet, soulful minor',
      genreNotes: 'Funk, jazz minor vamps (m7–IV7), Santana/classic rock',
    ),
    ScaleDefinition(
      id: 'phrygian',
      name: 'Phrygian (Mode III)',
      family: ScaleFamily.modes,
      intervals: <int>[0, 1, 3, 5, 7, 8, 10],
      degreeLabels: <String>['1', 'b2', 'b3', '4', '5', 'b6', 'b7'],
      characteristicIntervals: <int>{1},
      parentMajorOffset: 8,
      mood: 'Exotic, Spanish, dark tension',
      genreNotes: 'Flamenco, thrash/progressive metal, film scores',
    ),
    ScaleDefinition(
      id: 'lydian',
      name: 'Lydian (Mode IV)',
      family: ScaleFamily.modes,
      intervals: <int>[0, 2, 4, 6, 7, 9, 11],
      degreeLabels: <String>['1', '2', '3', '#4', '5', '6', '7'],
      characteristicIntervals: <int>{6},
      parentMajorOffset: 7,
      mood: 'Dreamy, floating, cinematic',
      genreNotes: 'Film scores, jazz maj7#11, progressive rock',
    ),
    ScaleDefinition(
      id: 'mixolydian',
      name: 'Mixolydian (Mode V)',
      family: ScaleFamily.modes,
      intervals: <int>[0, 2, 4, 5, 7, 9, 10],
      degreeLabels: <String>['1', '2', '3', '4', '5', '6', 'b7'],
      characteristicIntervals: <int>{10},
      parentMajorOffset: 5,
      mood: 'Driving, bluesy major, celebratory',
      genreNotes: 'Classic rock (I–bVII–IV), funk, blues-rock, Celtic',
    ),
    ScaleDefinition(
      id: 'aeolian',
      name: 'Aeolian (Mode VI)',
      family: ScaleFamily.modes,
      intervals: <int>[0, 2, 3, 5, 7, 8, 10],
      degreeLabels: <String>['1', '2', 'b3', '4', '5', 'b6', 'b7'],
      characteristicIntervals: <int>{8},
      parentMajorOffset: 3,
      mood: 'Natural minor, emotional, brooding',
      genreNotes: 'Rock, pop, metal, folk',
    ),
    ScaleDefinition(
      id: 'locrian',
      name: 'Locrian (Mode VII)',
      family: ScaleFamily.modes,
      intervals: <int>[0, 1, 3, 5, 6, 8, 10],
      degreeLabels: <String>['1', 'b2', 'b3', '4', 'b5', 'b6', 'b7'],
      characteristicIntervals: <int>{1, 6},
      parentMajorOffset: 1,
      mood: 'Unstable, dark, diminished',
      genreNotes: 'Half-diminished (m7b5) jazz chords, extreme metal',
    ),
    ScaleDefinition(
      id: 'phrygian_dominant',
      name: 'Phrygian Dominant',
      family: ScaleFamily.modes,
      intervals: <int>[0, 1, 4, 5, 7, 8, 10],
      degreeLabels: <String>['1', 'b2', '3', '4', '5', 'b6', 'b7'],
      characteristicIntervals: <int>{1, 4},
      parentScaleLabel: '5th mode of Harmonic Minor',
      mood: 'Fiery, Middle Eastern, flamenco',
      genreNotes: 'Flamenco, klezmer, neoclassical metal, V7b9 in minor',
      aliases: <String>['spanish phrygian', 'freygish'],
    ),
    ScaleDefinition(
      id: 'lydian_dominant',
      name: 'Lydian Dominant',
      family: ScaleFamily.modes,
      intervals: <int>[0, 2, 4, 6, 7, 9, 10],
      degreeLabels: <String>['1', '2', '3', '#4', '5', '6', 'b7'],
      characteristicIntervals: <int>{6, 10},
      parentScaleLabel: '4th mode of Melodic Minor',
      mood: 'Quirky, bright jazz-fusion',
      genreNotes: '7#11 chords, tritone substitutions, jazz-fusion',
      aliases: <String>['overtone', 'acoustic scale'],
    ),
    ScaleDefinition(
      id: 'altered',
      name: 'Altered (Super Locrian)',
      family: ScaleFamily.modes,
      intervals: <int>[0, 1, 3, 4, 6, 8, 10],
      degreeLabels: <String>['1', 'b9', '#9', '3', 'b5', '#5', 'b7'],
      characteristicIntervals: <int>{1, 3, 6, 8},
      parentScaleLabel: '7th mode of Melodic Minor',
      mood: 'Maximum dominant tension',
      genreNotes: 'Jazz 7alt resolving to tonic, bebop, modern fusion',
      aliases: <String>['super locrian', 'diminished whole tone'],
    ),
    ScaleDefinition(
      id: 'dorian_b2',
      name: 'Dorian ♭2 (Phrygian ♮6)',
      family: ScaleFamily.modes,
      intervals: <int>[0, 1, 3, 5, 7, 9, 10],
      degreeLabels: <String>['1', 'b2', 'b3', '4', '5', '♮6', 'b7'],
      characteristicIntervals: <int>{1, 9},
      parentScaleLabel: '2nd mode of Melodic Minor',
      mood: 'Mysterious, suspended, modern',
      genreNotes: 'Modal jazz (susb9 chords), ambient fusion',
      aliases: <String>['phrygian natural 6', 'dorian flat 2'],
    ),
    ScaleDefinition(
      id: 'lydian_augmented',
      name: 'Lydian Augmented',
      family: ScaleFamily.modes,
      intervals: <int>[0, 2, 4, 6, 8, 9, 11],
      degreeLabels: <String>['1', '2', '3', '#4', '#5', '6', '7'],
      characteristicIntervals: <int>{6, 8},
      parentScaleLabel: '3rd mode of Melodic Minor',
      mood: 'Radiant, surreal, ethereal',
      genreNotes: 'Modern jazz maj7#5, impressionist harmony',
    ),

    // ── Synthetic & World Scales ──
    ScaleDefinition(
      id: 'whole_tone',
      name: 'Whole Tone',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 2, 4, 6, 8, 10],
      degreeLabels: <String>['1', '2', '3', '#4', '#5', 'b7'],
      characteristicIntervals: <int>{6, 8},
      mood: 'Dreamlike, floating, symmetrical',
      genreNotes: 'Impressionism, augmented dominant (7#5) fills',
    ),
    ScaleDefinition(
      id: 'diminished_wh',
      name: 'Diminished (Whole–Half)',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 2, 3, 5, 6, 8, 9, 11],
      degreeLabels: <String>['1', '2', 'b3', '4', 'b5', 'b6', '6', '7'],
      characteristicIntervals: <int>{6, 9},
      mood: 'Symmetric, chromatic, dramatic',
      genreNotes: 'Diminished 7th chords, jazz transitions, classical',
      aliases: <String>['octatonic wh'],
    ),
    ScaleDefinition(
      id: 'diminished_hw',
      name: 'Diminished (Half–Whole)',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 1, 3, 4, 6, 7, 9, 10],
      degreeLabels: <String>['1', 'b9', '#9', '3', '#11', '5', '13', 'b7'],
      characteristicIntervals: <int>{1, 3, 6},
      mood: 'Edgy dominant jazz tension',
      genreNotes: 'Dominant 7b9 / 13b9 chords, bebop, fusion',
      aliases: <String>['dominant diminished', 'octatonic hw'],
    ),
    ScaleDefinition(
      id: 'augmented',
      name: 'Augmented (Hexatonic)',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 3, 4, 7, 8, 11],
      degreeLabels: <String>['1', '#2', '3', '5', '#5', '7'],
      characteristicIntervals: <int>{3, 8},
      mood: 'Symmetrical, angular, Coltrane-inspired',
      genreNotes: 'Modern jazz over maj7#5 and augmented triads',
    ),
    ScaleDefinition(
      id: 'double_harmonic_major',
      name: 'Double Harmonic Major (Byzantine)',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 1, 4, 5, 7, 8, 11],
      degreeLabels: <String>['1', 'b2', '3', '4', '5', 'b6', '7'],
      characteristicIntervals: <int>{1, 8, 11},
      mood: 'Intensely exotic, surf-eastern',
      genreNotes: 'Middle Eastern, surf rock (Misirlou), cinema',
      aliases: <String>['byzantine', 'arabic'],
    ),
    ScaleDefinition(
      id: 'hungarian_minor',
      name: 'Hungarian Minor',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 2, 3, 6, 7, 8, 11],
      degreeLabels: <String>['1', '2', 'b3', '#4', '5', 'b6', '7'],
      characteristicIntervals: <int>{6, 11},
      mood: 'Haunting, dramatic, Romani',
      genreNotes: 'Gypsy jazz, classical, dark metal leads',
      aliases: <String>['gypsy minor'],
    ),
    ScaleDefinition(
      id: 'neapolitan_major',
      name: 'Neapolitan Major',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 1, 3, 5, 7, 9, 11],
      degreeLabels: <String>['1', 'b2', 'b3', '4', '5', '6', '7'],
      characteristicIntervals: <int>{1, 9, 11},
      mood: 'Dark opening resolving to luminous top',
      genreNotes: 'Classical, film scoring, modern jazz',
    ),
    ScaleDefinition(
      id: 'neapolitan_minor',
      name: 'Neapolitan Minor',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 1, 3, 5, 7, 8, 11],
      degreeLabels: <String>['1', 'b2', 'b3', '4', '5', 'b6', '7'],
      characteristicIntervals: <int>{1, 11},
      mood: 'Tragic, baroque, intense',
      genreNotes: 'Classical, neoclassical guitar, cinematic minor',
    ),
    ScaleDefinition(
      id: 'enigmatic',
      name: 'Enigmatic',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 1, 4, 6, 8, 10, 11],
      degreeLabels: <String>['1', 'b2', '3', '#4', '#5', '#6', '7'],
      characteristicIntervals: <int>{1, 6, 8},
      mood: 'Unpredictable, avant-garde',
      genreNotes: 'Verdi-inspired experimental composition, film',
    ),
    ScaleDefinition(
      id: 'prometheus',
      name: 'Prometheus (Mystic)',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 2, 4, 6, 9, 10],
      degreeLabels: <String>['1', '2', '3', '#4', '6', 'b7'],
      characteristicIntervals: <int>{6, 10},
      mood: 'Mystical, Scriabin-inspired quartal',
      genreNotes: 'Jazz fusion, quartal harmony, modern composition',
      aliases: <String>['mystic'],
    ),
    ScaleDefinition(
      id: 'hirajoshi',
      name: 'Hirajoshi',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 2, 3, 7, 8],
      degreeLabels: <String>['1', '2', 'b3', '5', 'b6'],
      characteristicIntervals: <int>{3, 8},
      mood: 'Serene, haunting, Japanese koto',
      genreNotes: 'Ambient, world fusion, neoclassical metal',
    ),
    ScaleDefinition(
      id: 'in_sen',
      name: 'In-Sen',
      family: ScaleFamily.syntheticAndWorld,
      intervals: <int>[0, 1, 5, 7, 10],
      degreeLabels: <String>['1', 'b2', '4', '5', 'b7'],
      characteristicIntervals: <int>{1, 10},
      mood: 'Sparse, meditative, Japanese pentatonic',
      genreNotes: 'Ambient, jazz modal colors, world guitar',
    ),
  ];

  static ScaleDefinition byId(String id) {
    final lower = id.trim().toLowerCase();
    for (final scale in allScales) {
      if (scale.id == lower) return scale;
    }
    return allScales.first;
  }

  static List<ScaleDefinition> search(
    String query, {
    ScaleFamily? family,
  }) {
    final lower = query.trim().toLowerCase();
    return allScales
        .where((scale) {
          if (family != null && scale.family != family) return false;
          if (lower.isEmpty) return true;
          return scale.name.toLowerCase().contains(lower) ||
              scale.id.contains(lower) ||
              scale.mood.toLowerCase().contains(lower) ||
              scale.genreNotes.toLowerCase().contains(lower) ||
              scale.aliases.any((a) => a.toLowerCase().contains(lower));
        })
        .toList(growable: false);
  }

  /// Builds a concrete [ScaleInstance] with enharmonically spelled notes,
  /// diatonic chords, and parent-key summary.
  static ScaleInstance build({
    required int rootPitchClass,
    required ScaleDefinition scale,
    bool preferFlats = false,
  }) {
    final rootPc = ((rootPitchClass % 12) + 12) % 12;
    final rootName = rootNameFor(rootPc, preferFlats: preferFlats);
    final pcs = scale.intervals
        .map((i) => (rootPc + i) % 12)
        .toList(growable: false);
    final notes = _spellScaleNotes(
      rootName: rootName,
      pitchClasses: pcs,
      preferFlats: preferFlats,
    );
    final charPcs = scale.characteristicIntervals
        .map((i) => (rootPc + i) % 12)
        .toSet();
    final diatonicChords = _buildDiatonicChords(
      notes: notes,
      pitchClasses: pcs,
      isSevenNote: scale.intervals.length == 7,
    );

    String? relativeParent;
    if (scale.parentMajorOffset != null) {
      final parentPc = (rootPc + scale.parentMajorOffset!) % 12;
      final parentName = _canonicalMajorKeyName(
        parentPc,
        preferFlats: preferFlats,
      );
      relativeParent = '$parentName Major';
    } else if (scale.parentScaleLabel != null) {
      relativeParent = scale.parentScaleLabel;
    }

    return ScaleInstance(
      definition: scale,
      rootPitchClass: rootPc,
      rootName: rootName,
      preferFlats: preferFlats,
      notes: List<String>.unmodifiable(notes),
      pitchClasses: List<int>.unmodifiable(pcs),
      characteristicPitchClasses: Set<int>.unmodifiable(charPcs),
      diatonicChords: List<ScaleDiatonicChord>.unmodifiable(diatonicChords),
      relativeParentSummary: relativeParent,
    );
  }

  /// Computes playable fretboard positions (`0..15`) for [instance] in [tuning],
  /// optionally constrained to [box].
  static List<ScaleFretNote> fretboardNotes({
    required ScaleInstance instance,
    required InstrumentTuning tuning,
    ScalePositionBox box = ScalePositionBox.fullNeck,
    int maxFret = 15,
  }) {
    final notes = <ScaleFretNote>[];
    final pcSet = instance.pitchClasses.toSet();
    final upperFret = box == ScalePositionBox.fullNeck
        ? maxFret
        : (box.maxFret > maxFret ? maxFret : box.maxFret);
    final lowerFret = box == ScalePositionBox.fullNeck ? 0 : box.minFret;

    for (var s = 0; s < tuning.stringCount; s++) {
      final shortCapo = s == 0 ? tuning.shortStringCapo : null;
      if (shortCapo != null) {
        // 5-string banjo short drone string: open pitch sits physically at
        // [shortCapo] (fret 5), and fretted notes begin at shortCapo + 1.
        final includeOpen =
            box == ScalePositionBox.fullNeck ||
            (shortCapo >= lowerFret && shortCapo <= upperFret);
        if (includeOpen) {
          final midi = tuning.midiForStringFret(s, 0);
          if (midi != null && pcSet.contains(midi % 12)) {
            final pc = midi % 12;
            notes.add(
              ScaleFretNote(
                stringIndex: s,
                fret: 0,
                midi: midi,
                pitchClass: pc,
                noteName: instance.noteForPitchClass(pc),
                degreeLabel: instance.degreeForPitchClass(pc),
                isRoot: pc == instance.rootPitchClass,
                isCharacteristic: instance.characteristicPitchClasses.contains(
                  pc,
                ),
              ),
            );
          }
        }
        final firstFretted = lowerFret > shortCapo + 1
            ? lowerFret
            : shortCapo + 1;
        for (var fret = firstFretted; fret <= upperFret; fret++) {
          final midi = tuning.midiForStringFret(s, fret);
          if (midi == null) continue;
          final pc = midi % 12;
          if (!pcSet.contains(pc)) continue;
          notes.add(
            ScaleFretNote(
              stringIndex: s,
              fret: fret,
              midi: midi,
              pitchClass: pc,
              noteName: instance.noteForPitchClass(pc),
              degreeLabel: instance.degreeForPitchClass(pc),
              isRoot: pc == instance.rootPitchClass,
              isCharacteristic: instance.characteristicPitchClasses.contains(
                pc,
              ),
            ),
          );
        }
        continue;
      }

      for (var fret = lowerFret; fret <= upperFret; fret++) {
        final midi = tuning.midiForStringFret(s, fret);
        if (midi == null) continue;
        final pc = midi % 12;
        if (!pcSet.contains(pc)) continue;
        notes.add(
          ScaleFretNote(
            stringIndex: s,
            fret: fret,
            midi: midi,
            pitchClass: pc,
            noteName: instance.noteForPitchClass(pc),
            degreeLabel: instance.degreeForPitchClass(pc),
            isRoot: pc == instance.rootPitchClass,
            isCharacteristic: instance.characteristicPitchClasses.contains(pc),
          ),
        );
      }
    }
    return List<ScaleFretNote>.unmodifiable(notes);
  }

  /// Returns canonical Circle-of-Fifths major key names (e.g. `Bb`, `Eb`, `Ab`
  /// instead of theoretical `A#`, `D#`, `G#`), honoring [preferFlats] on the
  /// three true enharmonic key pairs (`B/Cb`, `F#/Gb`, `C#/Db`).
  static String _canonicalMajorKeyName(
    int pitchClass, {
    required bool preferFlats,
  }) {
    switch (((pitchClass % 12) + 12) % 12) {
      case 0:
        return 'C';
      case 1:
        return preferFlats ? 'Db' : 'C#';
      case 2:
        return 'D';
      case 3:
        return 'Eb';
      case 4:
        return 'E';
      case 5:
        return 'F';
      case 6:
        return preferFlats ? 'Gb' : 'F#';
      case 7:
        return 'G';
      case 8:
        return 'Ab';
      case 9:
        return 'A';
      case 10:
        return 'Bb';
      case 11:
        return preferFlats ? 'Cb' : 'B';
      default:
        return rootNameFor(pitchClass, preferFlats: preferFlats);
    }
  }

  static List<String> _spellScaleNotes({
    required String rootName,
    required List<int> pitchClasses,
    required bool preferFlats,
  }) {
    if (pitchClasses.length != 7) {
      return pitchClasses
          .map(
            (pc) => ChordInstrument.pitchClassName(
              pc,
              preferFlats: preferFlats,
            ),
          )
          .toList(growable: false);
    }

    final rootLetter = rootName[0].toUpperCase();
    final startIdx = _letters.indexOf(rootLetter);
    if (startIdx < 0) {
      return pitchClasses
          .map(
            (pc) => ChordInstrument.pitchClassName(
              pc,
              preferFlats: preferFlats,
            ),
          )
          .toList(growable: false);
    }

    final spelled = <String>[];
    for (var i = 0; i < 7; i++) {
      final letter = _letters[(startIdx + i) % 7];
      final naturalPc = _letterPitch[letter]!;
      final targetPc = pitchClasses[i];
      final diff = (targetPc - naturalPc + 12) % 12;
      if (diff == 0) {
        spelled.add(letter);
      } else if (diff == 1) {
        spelled.add('$letter#');
      } else if (diff == 11) {
        spelled.add('${letter}b');
      } else {
        // Avoid awkward double sharps/flats in exotic scales; use clean enharmonic.
        spelled.add(
          ChordInstrument.pitchClassName(targetPc, preferFlats: preferFlats),
        );
      }
    }
    return spelled;
  }

  static List<ScaleDiatonicChord> _buildDiatonicChords({
    required List<String> notes,
    required List<int> pitchClasses,
    required bool isSevenNote,
  }) {
    const romanUpper = <String>['I', 'II', 'III', 'IV', 'V', 'VI', 'VII'];
    const romanLower = <String>['i', 'ii', 'iii', 'iv', 'v', 'vi', 'vii'];

    if (isSevenNote && pitchClasses.length == 7) {
      final chords = <ScaleDiatonicChord>[];
      for (var i = 0; i < 7; i++) {
        final rootPc = pitchClasses[i];
        final thirdPc = pitchClasses[(i + 2) % 7];
        final fifthPc = pitchClasses[(i + 4) % 7];
        final seventhPc = pitchClasses[(i + 6) % 7];

        final third = (thirdPc - rootPc + 12) % 12;
        final fifth = (fifthPc - rootPc + 12) % 12;
        final seventh = (seventhPc - rootPc + 12) % 12;

        final rootLabel = _chordSafeNoteName(notes[i], rootPc);
        final triad = _classifyTriad(third, fifth);
        final seventhSuffix = _classifySeventh(third, fifth, seventh);
        final roman = triad.isMinorOrDim
            ? '${romanLower[i]}${triad.romanSuffix}'
            : '${romanUpper[i]}${triad.romanSuffix}';

        chords.add(
          ScaleDiatonicChord(
            degreeIndex: i + 1,
            romanNumeral: roman,
            triadSymbol: '$rootLabel${triad.chordSuffix}',
            seventhSymbol: seventhSuffix == null
                ? null
                : '$rootLabel$seventhSuffix',
          ),
        );
      }
      return chords;
    }

    // Non-heptatonic scales (pentatonics, blues, whole-tone, diminished, world):
    // discover every playable triad/power chord whose tones lie inside the scale.
    final pcSet = pitchClasses.toSet();
    final discovered = <ScaleDiatonicChord>[];
    for (var i = 0; i < pitchClasses.length; i++) {
      final rootPc = pitchClasses[i];
      final rootLabel = _chordSafeNoteName(notes[i], rootPc);
      final hasMaj3 = pcSet.contains((rootPc + 4) % 12);
      final hasMin3 = pcSet.contains((rootPc + 3) % 12);
      final hasPerf5 = pcSet.contains((rootPc + 7) % 12);
      final hasDim5 = pcSet.contains((rootPc + 6) % 12);
      final hasAug5 = pcSet.contains((rootPc + 8) % 12);
      final hasMin7 = pcSet.contains((rootPc + 10) % 12);
      final hasMaj7 = pcSet.contains((rootPc + 11) % 12);
      final hasDim7 = pcSet.contains((rootPc + 9) % 12);

      String? triad;
      String? seventh;
      String roman = '${i + 1}';

      if (hasMaj3 && hasPerf5) {
        triad = rootLabel;
        roman = romanUpper[i % 7];
        if (hasMaj7) {
          seventh = '${rootLabel}maj7';
        } else if (hasMin7) {
          seventh = '${rootLabel}7';
        }
      } else if (hasMin3 && hasPerf5) {
        triad = '${rootLabel}m';
        roman = romanLower[i % 7];
        if (hasMin7) {
          seventh = '${rootLabel}m7';
        } else if (hasMaj7) {
          seventh = '${rootLabel}mMaj7';
        }
      } else if (hasMin3 && hasDim5) {
        triad = '${rootLabel}dim';
        roman = '${romanLower[i % 7]}°';
        if (hasDim7) {
          seventh = '${rootLabel}dim7';
        } else if (hasMin7) {
          seventh = '${rootLabel}m7b5';
        }
      } else if (hasMaj3 && hasAug5) {
        triad = '${rootLabel}aug';
        roman = '${romanUpper[i % 7]}+';
        if (hasMin7) {
          seventh = '${rootLabel}7#5';
        } else if (hasMaj7) {
          seventh = '${rootLabel}maj7#5';
        }
      } else if (hasPerf5) {
        triad = '${rootLabel}5';
        roman = '${romanUpper[i % 7]}5';
      }

      if (triad != null) {
        discovered.add(
          ScaleDiatonicChord(
            degreeIndex: i + 1,
            romanNumeral: roman,
            triadSymbol: triad,
            seventhSymbol: seventh,
          ),
        );
      }
    }
    return discovered;
  }

  static String _chordSafeNoteName(String spelled, int pitchClass) {
    // Keep chart symbols clean and universally parseable (e.g. E# -> F, Cb -> B).
    switch (spelled) {
      case 'E#':
        return 'F';
      case 'B#':
        return 'C';
      case 'Cb':
        return 'B';
      case 'Fb':
        return 'E';
      default:
        return spelled.isNotEmpty
            ? spelled
            : ChordInstrument.pitchClassName(pitchClass);
    }
  }

  static ({String chordSuffix, String romanSuffix, bool isMinorOrDim})
  _classifyTriad(int third, int fifth) {
    if (third == 4 && fifth == 7) {
      return (chordSuffix: '', romanSuffix: '', isMinorOrDim: false);
    }
    if (third == 3 && fifth == 7) {
      return (chordSuffix: 'm', romanSuffix: '', isMinorOrDim: true);
    }
    if (third == 3 && fifth == 6) {
      return (chordSuffix: 'dim', romanSuffix: '°', isMinorOrDim: true);
    }
    if (third == 4 && fifth == 8) {
      return (chordSuffix: 'aug', romanSuffix: '+', isMinorOrDim: false);
    }
    if (third == 4 && fifth == 6) {
      return (chordSuffix: '(b5)', romanSuffix: '♭5', isMinorOrDim: false);
    }
    if (third == 2 && fifth == 7) {
      return (chordSuffix: 'sus2', romanSuffix: 'sus2', isMinorOrDim: false);
    }
    if (third == 5 && fifth == 7) {
      return (chordSuffix: 'sus4', romanSuffix: 'sus4', isMinorOrDim: false);
    }
    return (chordSuffix: '', romanSuffix: '', isMinorOrDim: false);
  }

  static String? _classifySeventh(int third, int fifth, int seventh) {
    if (third == 4 && fifth == 7) {
      if (seventh == 11) return 'maj7';
      if (seventh == 10) return '7';
    } else if (third == 3 && fifth == 7) {
      if (seventh == 10) return 'm7';
      if (seventh == 11) return 'mMaj7';
    } else if (third == 3 && fifth == 6) {
      if (seventh == 10) return 'm7b5';
      if (seventh == 9) return 'dim7';
      if (seventh == 11) return 'dim(maj7)';
    } else if (third == 4 && fifth == 8) {
      if (seventh == 11) return 'maj7#5';
      if (seventh == 10) return '7#5';
    } else if (third == 4 && fifth == 6) {
      if (seventh == 10) return '7b5';
      if (seventh == 11) return 'maj7b5';
    }
    return null;
  }
}
