import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:flutter/foundation.dart';

enum InstrumentFamily {
  fretted('fretted'),
  keyboard('keyboard');

  const InstrumentFamily(this.id);

  final String id;

  static InstrumentFamily fromId(String id) =>
      id == keyboard.id ? keyboard : fretted;
}

enum InstrumentGroup {
  guitar('guitar'),
  bass('bass'),
  ukulele('ukulele'),
  folkAndWorld('folk_and_world'),
  keyboard('keyboard');

  const InstrumentGroup(this.id);

  final String id;
}

@immutable
class InstrumentProfile {
  const InstrumentProfile({
    required this.instrument,
    required this.family,
    required this.group,
    required this.stringCount,
    required this.maxFret,
    required this.maxSpan,
    required this.selectorAliases,
    this.defaultTuningId = InstrumentTuning.standardId,
  });

  final ChordInstrument instrument;
  final InstrumentFamily family;
  final InstrumentGroup group;
  final int stringCount;
  final int maxFret;
  final int maxSpan;
  final List<String> selectorAliases;
  final String defaultTuningId;

  String get id => instrument.id;
  bool get isKeyboard => family == InstrumentFamily.keyboard;
}

@immutable
class InstrumentTuning {
  static const String standardId = 'standard';

  const InstrumentTuning({
    required this.id,
    required this.instrumentId,
    required this.name,
    required this.openStringMidi,
    required this.openStringNames,
    this.maxFret = 15,
    this.maxSpan = 4,
    this.isDefault = false,
    this.isReentrant = false,
    this.isCustom = false,
    this.shortStringCapo,
  });

  final String id;
  final String instrumentId;
  final String name;
  final List<int> openStringMidi;
  final List<String> openStringNames;
  final int maxFret;
  final int maxSpan;
  final bool isDefault;
  final bool isReentrant;
  final bool isCustom;

  /// Optional fret offset for a short drone string (e.g. `5` for 5-string banjo's
  /// 5th string at index 0, whose peg/nut sits at the 5th fret).
  final int? shortStringCapo;

  int get stringCount => openStringMidi.length;

  /// Globally unique key used for SQLite `instrument_tunings.id` and backups.
  String get storageId => isCustom ? id : '${instrumentId}_$id';

  /// Compact note display (e.g. `E A D G B E`).
  String get displayNotes => openStringNames.join(' ');

  /// Full pitch display with octaves (e.g. `E2 A2 D3 G3 B3 E4`).
  String get displayNotesWithOctaves {
    if (openStringMidi.isEmpty) return '';
    return List<String>.generate(openStringMidi.length, (index) {
      final midi = openStringMidi[index];
      final octave = (midi ~/ 12) - 1;
      final label = index < openStringNames.length
          ? openStringNames[index]
          : ChordInstrument.pitchClassName(midi);
      return '$label$octave';
    }, growable: false).join(' ');
  }

  /// Effective MIDI pitch on [stringIndex] at absolute [fret] (`>= 0`).
  /// For short-string instruments (`shortStringCapo != null` on string 0),
  /// fret `0` sounds `openStringMidi[0]`, frets `1..shortStringCapo` are
  /// invalid (the 5th-string nut sits at `shortStringCapo`), and
  /// `fret > shortStringCapo` adds `(fret - shortStringCapo)`.
  int? midiForStringFret(int stringIndex, int fret) {
    if (stringIndex < 0 || stringIndex >= openStringMidi.length || fret < 0) {
      return null;
    }
    if (stringIndex == 0 && shortStringCapo != null) {
      if (fret == 0) return openStringMidi[0];
      if (fret <= shortStringCapo!) return null;
      return openStringMidi[0] + (fret - shortStringCapo!);
    }
    return openStringMidi[stringIndex] + fret;
  }

  /// Stable fingerprint used in chart search cache keys so custom tuning edits
  /// invalidate cached voicings automatically.
  String get cacheSignature =>
      '$instrumentId:$id:${openStringMidi.join(",")}:${shortStringCapo ?? 0}:$isReentrant';

  /// Computes whether [openStringMidi] is non-monotonic (re-entrant).
  static bool detectReentrant(List<int> openMidi) {
    for (var i = 1; i < openMidi.length; i++) {
      if (openMidi[i] < openMidi[i - 1]) return true;
    }
    return false;
  }

  /// Parses a note name with octave (e.g. `E2`, `F#3`, `Bb3`, `Eb4`) into MIDI.
  static ({int midi, String noteName})? parseNoteWithOctave(String raw) {
    final trimmed = raw.trim().replaceAll('♯', '#').replaceAll('♭', 'b');
    final match = RegExp(r'^([A-Ga-g])([#b]?)(-?\d)$').firstMatch(trimmed);
    if (match == null) return null;
    const baseByLetter = <String, int>{
      'C': 0,
      'D': 2,
      'E': 4,
      'F': 5,
      'G': 7,
      'A': 9,
      'B': 11,
    };
    final letter = match.group(1)!.toUpperCase();
    final accidental = match.group(2)!;
    final octave = int.tryParse(match.group(3)!);
    if (octave == null || octave < 0 || octave > 8) return null;
    var pc = baseByLetter[letter]!;
    if (accidental == '#') pc += 1;
    if (accidental == 'b') pc -= 1;
    final midi = (octave + 1) * 12 + pc;
    if (midi < 12 || midi > 108) return null;
    return (midi: midi, noteName: '$letter$accidental');
  }

  InstrumentTuning copyWith({
    String? id,
    String? instrumentId,
    String? name,
    List<int>? openStringMidi,
    List<String>? openStringNames,
    int? maxFret,
    int? maxSpan,
    bool? isDefault,
    bool? isReentrant,
    bool? isCustom,
    int? shortStringCapo,
  }) {
    return InstrumentTuning(
      id: id ?? this.id,
      instrumentId: instrumentId ?? this.instrumentId,
      name: name ?? this.name,
      openStringMidi: openStringMidi ?? this.openStringMidi,
      openStringNames: openStringNames ?? this.openStringNames,
      maxFret: maxFret ?? this.maxFret,
      maxSpan: maxSpan ?? this.maxSpan,
      isDefault: isDefault ?? this.isDefault,
      isReentrant: isReentrant ?? this.isReentrant,
      isCustom: isCustom ?? this.isCustom,
      shortStringCapo: shortStringCapo ?? this.shortStringCapo,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'instrumentId': instrumentId,
    'name': name,
    'openStringMidi': openStringMidi,
    'openStringNames': openStringNames,
    'maxFret': maxFret,
    'maxSpan': maxSpan,
    'isDefault': isDefault,
    'isReentrant': isReentrant,
    'isCustom': isCustom,
    if (shortStringCapo != null) 'shortStringCapo': shortStringCapo,
  };

  factory InstrumentTuning.fromJson(Map<String, Object?> json) {
    final midiList = (json['openStringMidi']! as List<Object?>)
        .map((v) => (v! as num).toInt())
        .toList(growable: false);
    final nameList = (json['openStringNames']! as List<Object?>)
        .map((v) => v! as String)
        .toList(growable: false);
    return InstrumentTuning(
      id: json['id']! as String,
      instrumentId: json['instrumentId']! as String,
      name: json['name']! as String,
      openStringMidi: List<int>.unmodifiable(midiList),
      openStringNames: List<String>.unmodifiable(nameList),
      maxFret: (json['maxFret'] as num?)?.toInt() ?? 15,
      maxSpan: (json['maxSpan'] as num?)?.toInt() ?? 4,
      isDefault: (json['isDefault'] as bool?) ?? false,
      isReentrant:
          (json['isReentrant'] as bool?) ?? detectReentrant(midiList),
      isCustom: (json['isCustom'] as bool?) ?? true,
      shortStringCapo: (json['shortStringCapo'] as num?)?.toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InstrumentTuning &&
          other.id == id &&
          other.instrumentId == instrumentId &&
          other.name == name &&
          listEquals(other.openStringMidi, openStringMidi) &&
          listEquals(other.openStringNames, openStringNames) &&
          other.maxFret == maxFret &&
          other.maxSpan == maxSpan &&
          other.isDefault == isDefault &&
          other.isReentrant == isReentrant &&
          other.isCustom == isCustom &&
          other.shortStringCapo == shortStringCapo;

  @override
  int get hashCode => Object.hash(
    id,
    instrumentId,
    name,
    Object.hashAll(openStringMidi),
    Object.hashAll(openStringNames),
    maxFret,
    maxSpan,
    isDefault,
    isReentrant,
    isCustom,
    shortStringCapo,
  );
}

class BuiltInInstrumentCatalog {
  const BuiltInInstrumentCatalog._();

  static const Map<ChordInstrument, InstrumentProfile> profiles =
      <ChordInstrument, InstrumentProfile>{
        ChordInstrument.guitar: InstrumentProfile(
          instrument: ChordInstrument.guitar,
          family: InstrumentFamily.fretted,
          group: InstrumentGroup.guitar,
          stringCount: 6,
          maxFret: 15,
          maxSpan: 4,
          selectorAliases: <String>['guitar', 'guitar6'],
        ),
        ChordInstrument.guitar7: InstrumentProfile(
          instrument: ChordInstrument.guitar7,
          family: InstrumentFamily.fretted,
          group: InstrumentGroup.guitar,
          stringCount: 7,
          maxFret: 15,
          maxSpan: 4,
          selectorAliases: <String>['guitar7', '7-string', 'guitar'],
        ),
        ChordInstrument.bass: InstrumentProfile(
          instrument: ChordInstrument.bass,
          family: InstrumentFamily.fretted,
          group: InstrumentGroup.bass,
          stringCount: 4,
          maxFret: 15,
          maxSpan: 4,
          selectorAliases: <String>['bass', 'bass_guitar'],
        ),
        ChordInstrument.bass5: InstrumentProfile(
          instrument: ChordInstrument.bass5,
          family: InstrumentFamily.fretted,
          group: InstrumentGroup.bass,
          stringCount: 5,
          maxFret: 15,
          maxSpan: 4,
          selectorAliases: <String>['bass5', '5-string-bass', 'bass'],
        ),
        ChordInstrument.ukulele: InstrumentProfile(
          instrument: ChordInstrument.ukulele,
          family: InstrumentFamily.fretted,
          group: InstrumentGroup.ukulele,
          stringCount: 4,
          maxFret: 12,
          maxSpan: 4,
          selectorAliases: <String>['ukulele', 'uke'],
        ),
        ChordInstrument.baritoneUkulele: InstrumentProfile(
          instrument: ChordInstrument.baritoneUkulele,
          family: InstrumentFamily.fretted,
          group: InstrumentGroup.ukulele,
          stringCount: 4,
          maxFret: 12,
          maxSpan: 4,
          selectorAliases: <String>[
            'baritone_ukulele',
            'baritone-uke',
            'baritone_uke',
          ],
        ),
        ChordInstrument.mandolin: InstrumentProfile(
          instrument: ChordInstrument.mandolin,
          family: InstrumentFamily.fretted,
          group: InstrumentGroup.folkAndWorld,
          stringCount: 4,
          maxFret: 12,
          maxSpan: 5,
          selectorAliases: <String>['mandolin', 'mando'],
        ),
        ChordInstrument.banjo5: InstrumentProfile(
          instrument: ChordInstrument.banjo5,
          family: InstrumentFamily.fretted,
          group: InstrumentGroup.folkAndWorld,
          stringCount: 5,
          maxFret: 12,
          maxSpan: 4,
          selectorAliases: <String>['banjo5', 'banjo', '5-string-banjo'],
        ),
        ChordInstrument.banjoTenor: InstrumentProfile(
          instrument: ChordInstrument.banjoTenor,
          family: InstrumentFamily.fretted,
          group: InstrumentGroup.folkAndWorld,
          stringCount: 4,
          maxFret: 12,
          maxSpan: 5,
          selectorAliases: <String>['banjo_tenor', 'tenor-banjo', 'banjo'],
        ),
        ChordInstrument.cavaquinho: InstrumentProfile(
          instrument: ChordInstrument.cavaquinho,
          family: InstrumentFamily.fretted,
          group: InstrumentGroup.folkAndWorld,
          stringCount: 4,
          maxFret: 12,
          maxSpan: 4,
          selectorAliases: <String>['cavaquinho', 'cavaco'],
        ),
        ChordInstrument.bouzouki: InstrumentProfile(
          instrument: ChordInstrument.bouzouki,
          family: InstrumentFamily.fretted,
          group: InstrumentGroup.folkAndWorld,
          stringCount: 4,
          maxFret: 12,
          maxSpan: 5,
          selectorAliases: <String>['bouzouki', 'irish-bouzouki'],
        ),
        ChordInstrument.piano: InstrumentProfile(
          instrument: ChordInstrument.piano,
          family: InstrumentFamily.keyboard,
          group: InstrumentGroup.keyboard,
          stringCount: 0,
          maxFret: 0,
          maxSpan: 0,
          selectorAliases: <String>['piano', 'keyboard', 'keys'],
        ),
      };

  static const Map<ChordInstrument, List<InstrumentTuning>> tuningsByInstrument =
      <ChordInstrument, List<InstrumentTuning>>{
        ChordInstrument.guitar: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'guitar',
            name: 'Standard',
            openStringMidi: <int>[40, 45, 50, 55, 59, 64],
            openStringNames: <String>['E', 'A', 'D', 'G', 'B', 'E'],
            maxFret: 15,
            maxSpan: 4,
            isDefault: true,
          ),
          InstrumentTuning(
            id: 'drop_d',
            instrumentId: 'guitar',
            name: 'Drop D',
            openStringMidi: <int>[38, 45, 50, 55, 59, 64],
            openStringNames: <String>['D', 'A', 'D', 'G', 'B', 'E'],
            maxFret: 15,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'double_drop_d',
            instrumentId: 'guitar',
            name: 'Double Drop D',
            openStringMidi: <int>[38, 45, 50, 55, 59, 62],
            openStringNames: <String>['D', 'A', 'D', 'G', 'B', 'D'],
            maxFret: 15,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'dadgad',
            instrumentId: 'guitar',
            name: 'DADGAD',
            openStringMidi: <int>[38, 45, 50, 55, 57, 62],
            openStringNames: <String>['D', 'A', 'D', 'G', 'A', 'D'],
            maxFret: 15,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'open_g',
            instrumentId: 'guitar',
            name: 'Open G',
            openStringMidi: <int>[38, 43, 50, 55, 59, 62],
            openStringNames: <String>['D', 'G', 'D', 'G', 'B', 'D'],
            maxFret: 15,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'open_d',
            instrumentId: 'guitar',
            name: 'Open D',
            openStringMidi: <int>[38, 45, 50, 54, 57, 62],
            openStringNames: <String>['D', 'A', 'D', 'F#', 'A', 'D'],
            maxFret: 15,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'open_e',
            instrumentId: 'guitar',
            name: 'Open E',
            openStringMidi: <int>[40, 47, 52, 56, 59, 64],
            openStringNames: <String>['E', 'B', 'E', 'G#', 'B', 'E'],
            maxFret: 15,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'open_c',
            instrumentId: 'guitar',
            name: 'Open C',
            openStringMidi: <int>[36, 43, 48, 55, 60, 64],
            openStringNames: <String>['C', 'G', 'C', 'G', 'C', 'E'],
            maxFret: 15,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'half_step_down',
            instrumentId: 'guitar',
            name: 'Half-Step Down (Eb)',
            openStringMidi: <int>[39, 44, 49, 54, 58, 63],
            openStringNames: <String>['Eb', 'Ab', 'Db', 'Gb', 'Bb', 'Eb'],
            maxFret: 15,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'whole_step_down',
            instrumentId: 'guitar',
            name: 'Whole-Step Down (D)',
            openStringMidi: <int>[38, 43, 48, 53, 57, 62],
            openStringNames: <String>['D', 'G', 'C', 'F', 'A', 'D'],
            maxFret: 15,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'drop_c',
            instrumentId: 'guitar',
            name: 'Drop C',
            openStringMidi: <int>[36, 43, 48, 53, 57, 62],
            openStringNames: <String>['C', 'G', 'C', 'F', 'A', 'D'],
            maxFret: 15,
            maxSpan: 4,
          ),
        ],
        ChordInstrument.guitar7: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'guitar7',
            name: 'Standard',
            openStringMidi: <int>[35, 40, 45, 50, 55, 59, 64],
            openStringNames: <String>['B', 'E', 'A', 'D', 'G', 'B', 'E'],
            maxFret: 15,
            maxSpan: 4,
            isDefault: true,
          ),
          InstrumentTuning(
            id: 'drop_a',
            instrumentId: 'guitar7',
            name: 'Drop A',
            openStringMidi: <int>[33, 40, 45, 50, 55, 59, 64],
            openStringNames: <String>['A', 'E', 'A', 'D', 'G', 'B', 'E'],
            maxFret: 15,
            maxSpan: 4,
          ),
        ],
        ChordInstrument.bass: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'bass',
            name: 'Standard',
            openStringMidi: <int>[28, 33, 38, 43],
            openStringNames: <String>['E', 'A', 'D', 'G'],
            maxFret: 15,
            maxSpan: 4,
            isDefault: true,
          ),
          InstrumentTuning(
            id: 'drop_d',
            instrumentId: 'bass',
            name: 'Drop D',
            openStringMidi: <int>[26, 33, 38, 43],
            openStringNames: <String>['D', 'A', 'D', 'G'],
            maxFret: 15,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'half_step_down',
            instrumentId: 'bass',
            name: 'Half-Step Down (Eb)',
            openStringMidi: <int>[27, 32, 37, 42],
            openStringNames: <String>['Eb', 'Ab', 'Db', 'Gb'],
            maxFret: 15,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'bead',
            instrumentId: 'bass',
            name: 'BEAD',
            openStringMidi: <int>[23, 28, 33, 38],
            openStringNames: <String>['B', 'E', 'A', 'D'],
            maxFret: 15,
            maxSpan: 4,
          ),
        ],
        ChordInstrument.bass5: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'bass5',
            name: 'Standard',
            openStringMidi: <int>[23, 28, 33, 38, 43],
            openStringNames: <String>['B', 'E', 'A', 'D', 'G'],
            maxFret: 15,
            maxSpan: 4,
            isDefault: true,
          ),
          InstrumentTuning(
            id: 'high_c',
            instrumentId: 'bass5',
            name: 'High-C',
            openStringMidi: <int>[28, 33, 38, 43, 48],
            openStringNames: <String>['E', 'A', 'D', 'G', 'C'],
            maxFret: 15,
            maxSpan: 4,
          ),
        ],
        ChordInstrument.ukulele: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'ukulele',
            name: 'Standard (High G)',
            openStringMidi: <int>[67, 60, 64, 69],
            openStringNames: <String>['G', 'C', 'E', 'A'],
            maxFret: 12,
            maxSpan: 4,
            isDefault: true,
            isReentrant: true,
          ),
          InstrumentTuning(
            id: 'low_g',
            instrumentId: 'ukulele',
            name: 'Low-G',
            openStringMidi: <int>[55, 60, 64, 69],
            openStringNames: <String>['G', 'C', 'E', 'A'],
            maxFret: 12,
            maxSpan: 4,
          ),
          InstrumentTuning(
            id: 'd_tuning',
            instrumentId: 'ukulele',
            name: 'D-Tuning',
            openStringMidi: <int>[69, 62, 66, 71],
            openStringNames: <String>['A', 'D', 'F#', 'B'],
            maxFret: 12,
            maxSpan: 4,
            isReentrant: true,
          ),
        ],
        ChordInstrument.baritoneUkulele: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'baritone_ukulele',
            name: 'Standard',
            openStringMidi: <int>[50, 55, 59, 64],
            openStringNames: <String>['D', 'G', 'B', 'E'],
            maxFret: 12,
            maxSpan: 4,
            isDefault: true,
          ),
        ],
        ChordInstrument.mandolin: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'mandolin',
            name: 'Standard',
            openStringMidi: <int>[55, 62, 69, 76],
            openStringNames: <String>['G', 'D', 'A', 'E'],
            maxFret: 12,
            maxSpan: 5,
            isDefault: true,
          ),
          InstrumentTuning(
            id: 'cross_a',
            instrumentId: 'mandolin',
            name: 'Cross-A',
            openStringMidi: <int>[57, 64, 69, 76],
            openStringNames: <String>['A', 'E', 'A', 'E'],
            maxFret: 12,
            maxSpan: 5,
          ),
          InstrumentTuning(
            id: 'sawmill',
            instrumentId: 'mandolin',
            name: 'Sawmill',
            openStringMidi: <int>[55, 62, 67, 74],
            openStringNames: <String>['G', 'D', 'G', 'D'],
            maxFret: 12,
            maxSpan: 5,
          ),
        ],
        ChordInstrument.banjo5: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'banjo5',
            name: 'Open G',
            openStringMidi: <int>[67, 50, 55, 59, 62],
            openStringNames: <String>['g', 'D', 'G', 'B', 'D'],
            maxFret: 12,
            maxSpan: 4,
            isDefault: true,
            isReentrant: true,
            shortStringCapo: 5,
          ),
          InstrumentTuning(
            id: 'double_c',
            instrumentId: 'banjo5',
            name: 'Double C',
            openStringMidi: <int>[67, 48, 55, 60, 62],
            openStringNames: <String>['g', 'C', 'G', 'C', 'D'],
            maxFret: 12,
            maxSpan: 4,
            isReentrant: true,
            shortStringCapo: 5,
          ),
          InstrumentTuning(
            id: 'sawmill',
            instrumentId: 'banjo5',
            name: 'Sawmill',
            openStringMidi: <int>[67, 50, 55, 60, 62],
            openStringNames: <String>['g', 'D', 'G', 'C', 'D'],
            maxFret: 12,
            maxSpan: 4,
            isReentrant: true,
            shortStringCapo: 5,
          ),
          InstrumentTuning(
            id: 'open_d',
            instrumentId: 'banjo5',
            name: 'Open D',
            openStringMidi: <int>[66, 50, 54, 57, 62],
            openStringNames: <String>['f#', 'D', 'F#', 'A', 'D'],
            maxFret: 12,
            maxSpan: 4,
            isReentrant: true,
            shortStringCapo: 5,
          ),
        ],
        ChordInstrument.banjoTenor: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'banjo_tenor',
            name: 'Jazz Tenor',
            openStringMidi: <int>[48, 55, 62, 69],
            openStringNames: <String>['C', 'G', 'D', 'A'],
            maxFret: 12,
            maxSpan: 5,
            isDefault: true,
          ),
          InstrumentTuning(
            id: 'irish_tenor',
            instrumentId: 'banjo_tenor',
            name: 'Irish Tenor',
            openStringMidi: <int>[43, 50, 57, 64],
            openStringNames: <String>['G', 'D', 'A', 'E'],
            maxFret: 12,
            maxSpan: 5,
          ),
        ],
        ChordInstrument.cavaquinho: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'cavaquinho',
            name: 'Standard',
            openStringMidi: <int>[62, 67, 71, 74],
            openStringNames: <String>['D', 'G', 'B', 'D'],
            maxFret: 12,
            maxSpan: 4,
            isDefault: true,
          ),
        ],
        ChordInstrument.bouzouki: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'bouzouki',
            name: 'GDAD',
            openStringMidi: <int>[43, 50, 57, 62],
            openStringNames: <String>['G', 'D', 'A', 'D'],
            maxFret: 12,
            maxSpan: 5,
            isDefault: true,
          ),
          InstrumentTuning(
            id: 'gdae',
            instrumentId: 'bouzouki',
            name: 'GDAE',
            openStringMidi: <int>[43, 50, 57, 64],
            openStringNames: <String>['G', 'D', 'A', 'E'],
            maxFret: 12,
            maxSpan: 5,
          ),
        ],
        ChordInstrument.piano: <InstrumentTuning>[
          InstrumentTuning(
            id: InstrumentTuning.standardId,
            instrumentId: 'piano',
            name: 'Standard Keyboard',
            openStringMidi: <int>[],
            openStringNames: <String>[],
            maxFret: 0,
            maxSpan: 0,
            isDefault: true,
          ),
        ],
      };

  static InstrumentProfile profileFor(ChordInstrument instrument) =>
      profiles[instrument]!;

  static List<InstrumentTuning> builtInTuningsFor(ChordInstrument instrument) =>
      tuningsByInstrument[instrument]!;

  static List<InstrumentTuning> get allBuiltInTunings => tuningsByInstrument
      .values
      .expand((list) => list)
      .toList(growable: false);

  static InstrumentTuning defaultTuningFor(ChordInstrument instrument) =>
      tuningsByInstrument[instrument]!.first;

  static InstrumentTuning findTuning(
    ChordInstrument instrument,
    String? tuningId, {
    List<InstrumentTuning> customTunings = const <InstrumentTuning>[],
  }) {
    if (tuningId != null && tuningId.trim().isNotEmpty) {
      final normalized = tuningId.trim().toLowerCase();
      for (final tuning in tuningsByInstrument[instrument]!) {
        if (tuning.id.toLowerCase() == normalized ||
            tuning.storageId.toLowerCase() == normalized) {
          return tuning;
        }
      }
      for (final custom in customTunings) {
        if (custom.instrumentId == instrument.id &&
            custom.id.toLowerCase() == normalized) {
          return custom;
        }
      }
    }
    return defaultTuningFor(instrument);
  }

  /// Resolves a song `{meta: tuning ...}` hint (e.g. `Drop D`, `DADGAD`,
  /// `Open G`, `D A D G B E`, or a custom tuning name) to a matching
  /// `(instrument, tuning)` pair, preferring [preferredInstrument] on ties.
  static ({ChordInstrument instrument, InstrumentTuning tuning})?
  resolveTuningHint(
    String rawHint, {
    ChordInstrument? preferredInstrument,
    List<InstrumentTuning> customTunings = const <InstrumentTuning>[],
  }) {
    final cleaned = rawHint.trim();
    if (cleaned.isEmpty) return null;
    final normHint = _normalizeToken(cleaned);
    final compactNotesWithOctaves = _compactOctaveNotesToken(cleaned);
    final hasExplicitOctaves = RegExp(r'[A-Ga-g][#b♯♭]?\d').hasMatch(cleaned);
    final compactNotes = _compactNotesToken(cleaned);

    final searchOrder = <ChordInstrument>[
      ?preferredInstrument,
      ...ChordInstrument.values.where((i) => i != preferredInstrument),
    ];

    // Pass 1: Match by name/id or exact octave-qualified notes (so G3 C4 E4 A4
    // resolves to Ukulele Low-G instead of colliding with High-G G4 C4 E4 A4).
    for (final instrument in searchOrder) {
      final candidates = <InstrumentTuning>[
        ...builtInTuningsFor(instrument),
        ...customTunings.where((t) => t.instrumentId == instrument.id),
      ];
      for (final tuning in candidates) {
        if (_normalizeToken(tuning.name) == normHint ||
            _normalizeToken(tuning.id) == normHint) {
          return (instrument: instrument, tuning: tuning);
        }
        if (hasExplicitOctaves && tuning.openStringMidi.isNotEmpty) {
          final tuningOctaveCompact = _compactOctaveNotesToken(
            tuning.displayNotesWithOctaves,
          );
          if (tuningOctaveCompact == compactNotesWithOctaves &&
              compactNotesWithOctaves.length >= 8) {
            return (instrument: instrument, tuning: tuning);
          }
        }
      }
    }

    // Pass 2: Fall back to octave-agnostic pitch-class note matching (e.g. D A D G A D).
    if (compactNotes.length >= 4) {
      for (final instrument in searchOrder) {
        final candidates = <InstrumentTuning>[
          ...builtInTuningsFor(instrument),
          ...customTunings.where((t) => t.instrumentId == instrument.id),
        ];
        for (final tuning in candidates) {
          if (tuning.openStringNames.isNotEmpty) {
            final tuningNotesCompact = _compactNotesToken(tuning.displayNotes);
            if (tuningNotesCompact == compactNotes) {
              return (instrument: instrument, tuning: tuning);
            }
          }
        }
      }
    }
    return null;
  }

  static String _normalizeToken(String value) => value
      .toLowerCase()
      .replaceAll('♭', 'b')
      .replaceAll('♯', '#')
      .replaceAll(RegExp(r'[^a-z0-9#]+'), '');

  static String _compactOctaveNotesToken(String value) => value
      .toUpperCase()
      .replaceAll('♭', 'B')
      .replaceAll('♯', '#')
      .replaceAll(RegExp(r'[\s\-_]+'), '');

  static String _compactNotesToken(String value) => value
      .toUpperCase()
      .replaceAll('♭', 'B')
      .replaceAll('♯', '#')
      .replaceAll(RegExp(r'[\s\-_0-9]+'), '');
}
