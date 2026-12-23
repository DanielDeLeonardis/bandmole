import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';

enum ChordInstrument {
  guitar(
    id: 'guitar',
    openStringMidi: <int>[40, 45, 50, 55, 59, 64],
    openStringNames: <String>['E', 'A', 'D', 'G', 'B', 'E'],
    maxFret: 15,
    maxSpan: 4,
  ),
  guitar7(
    id: 'guitar7',
    openStringMidi: <int>[35, 40, 45, 50, 55, 59, 64],
    openStringNames: <String>['B', 'E', 'A', 'D', 'G', 'B', 'E'],
    maxFret: 15,
    maxSpan: 4,
  ),
  bass(
    id: 'bass',
    openStringMidi: <int>[28, 33, 38, 43],
    openStringNames: <String>['E', 'A', 'D', 'G'],
    maxFret: 15,
    maxSpan: 4,
  ),
  bass5(
    id: 'bass5',
    openStringMidi: <int>[23, 28, 33, 38, 43],
    openStringNames: <String>['B', 'E', 'A', 'D', 'G'],
    maxFret: 15,
    maxSpan: 4,
  ),
  ukulele(
    id: 'ukulele',
    openStringMidi: <int>[67, 60, 64, 69],
    openStringNames: <String>['G', 'C', 'E', 'A'],
    maxFret: 12,
    maxSpan: 4,
  ),
  baritoneUkulele(
    id: 'baritone_ukulele',
    openStringMidi: <int>[50, 55, 59, 64],
    openStringNames: <String>['D', 'G', 'B', 'E'],
    maxFret: 12,
    maxSpan: 4,
  ),
  mandolin(
    id: 'mandolin',
    openStringMidi: <int>[55, 62, 69, 76],
    openStringNames: <String>['G', 'D', 'A', 'E'],
    maxFret: 12,
    maxSpan: 5,
  ),
  banjo5(
    id: 'banjo5',
    openStringMidi: <int>[67, 50, 55, 59, 62],
    openStringNames: <String>['g', 'D', 'G', 'B', 'D'],
    maxFret: 12,
    maxSpan: 4,
  ),
  banjoTenor(
    id: 'banjo_tenor',
    openStringMidi: <int>[48, 55, 62, 69],
    openStringNames: <String>['C', 'G', 'D', 'A'],
    maxFret: 12,
    maxSpan: 5,
  ),
  cavaquinho(
    id: 'cavaquinho',
    openStringMidi: <int>[62, 67, 71, 74],
    openStringNames: <String>['D', 'G', 'B', 'D'],
    maxFret: 12,
    maxSpan: 4,
  ),
  bouzouki(
    id: 'bouzouki',
    openStringMidi: <int>[43, 50, 57, 62],
    openStringNames: <String>['G', 'D', 'A', 'D'],
    maxFret: 12,
    maxSpan: 5,
  ),
  piano(
    id: 'piano',
    openStringMidi: <int>[],
    openStringNames: <String>[],
    maxFret: 0,
    maxSpan: 0,
  );

  const ChordInstrument({
    required this.id,
    required this.openStringMidi,
    required this.openStringNames,
    required this.maxFret,
    required this.maxSpan,
  });

  final String id;
  final List<int> openStringMidi;
  final List<String> openStringNames;
  final int maxFret;
  final int maxSpan;

  int get stringCount => openStringMidi.length;

  InstrumentProfile get profile => BuiltInInstrumentCatalog.profileFor(this);
  InstrumentFamily get family => profile.family;
  InstrumentGroup get group => profile.group;
  bool get isKeyboard => family == InstrumentFamily.keyboard;
  List<String> get selectorAliases => profile.selectorAliases;
  InstrumentTuning get defaultTuning =>
      BuiltInInstrumentCatalog.defaultTuningFor(this);

  static ChordInstrument fromId(String id) {
    final normalized = id.trim().toLowerCase();
    for (final instrument in ChordInstrument.values) {
      if (instrument.id == normalized) {
        return instrument;
      }
    }
    throw ArgumentError.value(id, 'id', 'Unsupported instrument');
  }

  static ChordInstrument? tryFromId(String id) {
    final normalized = id.trim().toLowerCase();
    for (final instrument in ChordInstrument.values) {
      if (instrument.id == normalized) {
        return instrument;
      }
    }
    return null;
  }

  static const List<String> sharpNoteNames = <String>[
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

  static const List<String> flatNoteNames = <String>[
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

  static String pitchClassName(int pitchClass, {bool preferFlats = false}) {
    final index = ((pitchClass % 12) + 12) % 12;
    return preferFlats ? flatNoteNames[index] : sharpNoteNames[index];
  }

  static String midiNoteName(int midi, {bool preferFlats = false}) {
    final name = pitchClassName(midi, preferFlats: preferFlats);
    final octave = (midi ~/ 12) - 1;
    return '$name$octave';
  }
}
