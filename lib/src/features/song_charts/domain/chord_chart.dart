import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';

enum ChordChartSource {
  builtIn('built_in'),
  generated('generated');

  const ChordChartSource(this.id);

  final String id;

  static ChordChartSource fromId(String id) {
    return id == builtIn.id ? builtIn : generated;
  }
}

enum ChordDifficulty {
  easy('easy'),
  intermediate('intermediate'),
  advanced('advanced');

  const ChordDifficulty(this.id);

  final String id;

  static ChordDifficulty fromId(String id) {
    for (final value in ChordDifficulty.values) {
      if (value.id == id) return value;
    }
    return intermediate;
  }

  static ChordDifficulty fromScore(double difficultyScore) {
    if (difficultyScore <= 0.34) return ChordDifficulty.easy;
    if (difficultyScore <= 0.66) return ChordDifficulty.intermediate;
    return ChordDifficulty.advanced;
  }
}

enum ChordSearchAspect { all, diagrams, voicings, fingerings }

enum ChordVoicingType {
  open('open'),
  openRock('open_rock'),
  openSlash('open_slash'),
  compactOpen('compact_open'),
  barre('barre'),
  eShapeBarre('e_shape_barre'),
  aShapeBarre('a_shape_barre'),
  emShapeBarre('em_shape_barre'),
  amShapeBarre('am_shape_barre'),
  e7ShapeBarre('e7_shape_barre'),
  a7ShapeBarre('a7_shape_barre'),
  amaj7ShapeBarre('amaj7_shape_barre'),
  em7ShapeBarre('em7_shape_barre'),
  am7ShapeBarre('am7_shape_barre'),
  esus4ShapeBarre('esus4_shape_barre'),
  bbShapeBarre('bb_shape_barre'),
  movableBarre('movable_barre'),
  movableMinorBarre('movable_minor_barre'),
  movable7thBarre('movable_7th_barre'),
  fullBarre('full_barre'),
  jazzShell('jazz_shell'),
  halfDiminished('half_diminished'),
  diminished7th('diminished_7th'),
  powerChord('power_chord'),
  funk9th('funk_9th'),
  hendrixChord('hendrix_chord'),
  majorTriad('major_triad'),
  minorTriad('minor_triad'),
  tenthVoicing('tenth_voicing'),
  minorTenth('minor_tenth'),
  dominantShell('dominant_shell'),
  major7thShell('major_7th_shell'),
  minor7thShell('minor_7th_shell'),
  slashVoicing('slash_voicing'),
  inversion('inversion'),
  polychord('polychord'),
  openVoicing('open_voicing'),
  position('position'),
  custom('custom');

  const ChordVoicingType(this.id);

  final String id;

  static ChordVoicingType fromId(String? id) {
    if (id == null) return ChordVoicingType.custom;
    for (final value in ChordVoicingType.values) {
      if (value.id == id) return value;
    }
    return ChordVoicingType.custom;
  }
}

class ChordBarre {
  const ChordBarre({
    required this.fret,
    required this.startString,
    required this.endString,
    this.finger = 1,
  });

  final int fret;
  final int startString;
  final int endString;
  final int finger;

  Map<String, Object?> toJson() => <String, Object?>{
    'fret': fret,
    'startString': startString,
    'endString': endString,
    'finger': finger,
  };

  factory ChordBarre.fromJson(Map<String, Object?> json) => ChordBarre(
    fret: (json['fret'] as num).toInt(),
    startString: (json['startString'] as num).toInt(),
    endString: (json['endString'] as num).toInt(),
    finger: (json['finger'] as num?)?.toInt() ?? 1,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChordBarre &&
          other.fret == fret &&
          other.startString == startString &&
          other.endString == endString &&
          other.finger == finger;

  @override
  int get hashCode => Object.hash(fret, startString, endString, finger);
}

class ChordChartRanking {
  const ChordChartRanking({
    required this.musicalPreference,
    required this.commonVoicing,
    required this.difficultyScore,
    required this.fretMovement,
    required this.overallScore,
    required this.confidence,
    required this.difficulty,
  });

  /// 0.0–1.0 score for chord-tone coverage, bass accuracy, and voicing clarity.
  final double musicalPreference;

  /// 0.0–1.0 score for idiomatic/common fretboard shape.
  final double commonVoicing;

  /// 0.0–1.0 difficulty estimate (0.0 easiest, 1.0 hardest).
  final double difficultyScore;

  /// 0.0–1.0 fret-movement friendliness (1.0 minimal shift / open position).
  final double fretMovement;

  /// Combined 0.0–1.0 ranking score (higher is better).
  final double overallScore;

  /// 0.0–1.0 confidence in musical suitability and playability.
  final double confidence;

  final ChordDifficulty difficulty;

  int get confidencePercent => (confidence * 100).round().clamp(0, 100);

  Map<String, Object?> toJson() => <String, Object?>{
    'musicalPreference': musicalPreference,
    'commonVoicing': commonVoicing,
    'difficultyScore': difficultyScore,
    'fretMovement': fretMovement,
    'overallScore': overallScore,
    'confidence': confidence,
    'difficulty': difficulty.id,
  };

  factory ChordChartRanking.fromJson(Map<String, Object?> json) {
    final difficultyScore = (json['difficultyScore'] as num).toDouble();
    return ChordChartRanking(
      musicalPreference: (json['musicalPreference'] as num).toDouble(),
      commonVoicing: (json['commonVoicing'] as num).toDouble(),
      difficultyScore: difficultyScore,
      fretMovement: (json['fretMovement'] as num).toDouble(),
      overallScore: (json['overallScore'] as num).toDouble(),
      confidence: (json['confidence'] as num).toDouble(),
      difficulty: json['difficulty'] is String
          ? ChordDifficulty.fromId(json['difficulty']! as String)
          : ChordDifficulty.fromScore(difficultyScore),
    );
  }
}

class ChordChart {
  const ChordChart({
    required this.id,
    required this.instrument,
    this.tuningId = InstrumentTuning.standardId,
    required this.chordName,
    required this.normalizedChordName,
    required this.frets,
    required this.baseFret,
    required this.fingers,
    this.barres = const <ChordBarre>[],
    this.keys = const <int>[],
    this.rootPitchClass,
    this.lowestPitchClass,
    this.polychordLowerLabel,
    this.polychordUpperLabel,
    this.stringNames = const <String>[],
    this.shortStringCapo,
    required this.notes,
    required this.intervals,
    required this.voicingName,
    this.voicingType = ChordVoicingType.custom,
    this.voicingFret,
    required this.source,
    required this.ranking,
  });

  final String id;
  final ChordInstrument instrument;
  final String tuningId;
  final String chordName;
  final String normalizedChordName;

  /// Absolute fret numbers from lowest string to highest string (`-1` muted, `0` open).
  /// Empty for keyboard instruments.
  final List<int> frets;

  /// First displayed fret on the diagram (`1` for open position).
  final int baseFret;

  /// Finger assignments per string (`0` open/muted, `1`–`4` fingers, `5` thumb).
  final List<int> fingers;

  final List<ChordBarre> barres;

  /// Semitone key indices (`0` = C, `12` = C one octave up, up to `23`) for
  /// keyboard diagrams.
  final List<int> keys;

  /// Optional root pitch class (`0`–`11`) highlighted on keyboard diagrams.
  final int? rootPitchClass;

  /// Pitch class (`0`–`11`) of the lowest sounded note in this voicing.
  final int? lowestPitchClass;

  /// Human-readable summary of the lower polychord component (e.g. `C: C4 E4 G4`).
  final String? polychordLowerLabel;

  /// Human-readable summary of the upper polychord component (e.g. `D: D5 F#5 A5`).
  final String? polychordUpperLabel;

  /// Active tuning's string labels (falls back to [instrument.openStringNames]
  /// when empty for legacy serialized records).
  final List<String> stringNames;

  /// Optional short drone-string fret offset (e.g. `5` for 5-string banjo).
  final int? shortStringCapo;

  final List<String> notes;
  final List<String> intervals;
  final String voicingName;
  final ChordVoicingType voicingType;
  final int? voicingFret;
  final ChordChartSource source;
  final ChordChartRanking ranking;

  bool get isKeyboard =>
      instrument.isKeyboard || (frets.isEmpty && keys.isNotEmpty);

  bool get isPolychord =>
      (polychordLowerLabel != null && polychordUpperLabel != null) ||
      chordName.contains('|');

  List<String> get resolvedStringNames =>
      stringNames.isNotEmpty ? stringNames : instrument.openStringNames;

  static String buildId(
    ChordInstrument instrument,
    List<int> frets, {
    String tuningId = InstrumentTuning.standardId,
    List<int> keys = const <int>[],
  }) {
    if (instrument.isKeyboard || (frets.isEmpty && keys.isNotEmpty)) {
      return '${instrument.id}:keys-${keys.join('-')}';
    }
    final fretKey = frets.map((f) => f < 0 ? 'x' : '$f').join('-');
    if (tuningId == InstrumentTuning.standardId) {
      return '${instrument.id}:$fretKey';
    }
    return '${instrument.id}@$tuningId:$fretKey';
  }

  /// Diagram-relative frets (`x`, `0`, or `1..N` relative to [baseFret]).
  List<String> get relativeFretTokens {
    return frets
        .map((fret) {
          if (fret < 0) return 'x';
          if (fret == 0) return '0';
          return '${fret - baseFret + 1}';
        })
        .toList(growable: false);
  }

  String get fretDisplayString => isKeyboard
      ? keys.join(' ')
      : frets.map((fret) => fret < 0 ? 'x' : '$fret').join(' ');

  String get fingerDisplayString =>
      fingers.map((finger) => finger <= 0 ? '-' : '$finger').join(' ');

  int get fretSpan {
    final fretted = frets.where((f) => f > 0).toList();
    if (fretted.length <= 1) return 0;
    fretted.sort();
    return fretted.last - fretted.first;
  }

  String toChordProDefine() {
    if (isKeyboard) {
      return '{define: $chordName keys ${keys.join(' ')}}';
    }
    final fretPart = relativeFretTokens.join(' ');
    final hasFingers = fingers.any((f) => f > 0);
    final fingerPart = hasFingers
        ? ' fingers ${fingers.map((f) => f <= 0 ? '0' : '$f').join(' ')}'
        : '';
    return '{define: $chordName base-fret $baseFret frets $fretPart$fingerPart}';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'instrument': instrument.id,
    'tuningId': tuningId,
    'chordName': chordName,
    'normalizedChordName': normalizedChordName,
    'frets': frets,
    'baseFret': baseFret,
    'fingers': fingers,
    'barres': barres.map((barre) => barre.toJson()).toList(growable: false),
    if (keys.isNotEmpty) 'keys': keys,
    if (rootPitchClass != null) 'rootPitchClass': rootPitchClass,
    if (lowestPitchClass != null) 'lowestPitchClass': lowestPitchClass,
    if (polychordLowerLabel != null) 'polychordLowerLabel': polychordLowerLabel,
    if (polychordUpperLabel != null) 'polychordUpperLabel': polychordUpperLabel,
    if (stringNames.isNotEmpty) 'stringNames': stringNames,
    if (shortStringCapo != null) 'shortStringCapo': shortStringCapo,
    'notes': notes,
    'intervals': intervals,
    'voicingName': voicingName,
    'voicingType': voicingType.id,
    if (voicingFret != null) 'voicingFret': voicingFret,
    'source': source.id,
    'ranking': ranking.toJson(),
  };

  factory ChordChart.fromJson(Map<String, Object?> json) => ChordChart(
    id: json['id']! as String,
    instrument: ChordInstrument.fromId(json['instrument']! as String),
    tuningId: (json['tuningId'] as String?) ?? InstrumentTuning.standardId,
    chordName: json['chordName']! as String,
    normalizedChordName: json['normalizedChordName']! as String,
    frets: (json['frets']! as List<Object?>)
        .map((value) => (value! as num).toInt())
        .toList(growable: false),
    baseFret: (json['baseFret']! as num).toInt(),
    fingers: (json['fingers']! as List<Object?>)
        .map((value) => (value! as num).toInt())
        .toList(growable: false),
    barres: ((json['barres'] as List<Object?>?) ?? const <Object?>[])
        .map((value) => ChordBarre.fromJson(value! as Map<String, Object?>))
        .toList(growable: false),
    keys: ((json['keys'] as List<Object?>?) ?? const <Object?>[])
        .map((value) => (value! as num).toInt())
        .toList(growable: false),
    rootPitchClass: (json['rootPitchClass'] as num?)?.toInt(),
    lowestPitchClass: (json['lowestPitchClass'] as num?)?.toInt(),
    polychordLowerLabel: json['polychordLowerLabel'] as String?,
    polychordUpperLabel: json['polychordUpperLabel'] as String?,
    stringNames: ((json['stringNames'] as List<Object?>?) ?? const <Object?>[])
        .map((value) => value! as String)
        .toList(growable: false),
    shortStringCapo: (json['shortStringCapo'] as num?)?.toInt(),
    notes: (json['notes']! as List<Object?>)
        .map((value) => value! as String)
        .toList(growable: false),
    intervals: (json['intervals']! as List<Object?>)
        .map((value) => value! as String)
        .toList(growable: false),
    voicingName: json['voicingName']! as String,
    voicingType: ChordVoicingType.fromId(json['voicingType'] as String?),
    voicingFret: (json['voicingFret'] as num?)?.toInt(),
    source: ChordChartSource.fromId(json['source']! as String),
    ranking: ChordChartRanking.fromJson(
      json['ranking']! as Map<String, Object?>,
    ),
  );
}
