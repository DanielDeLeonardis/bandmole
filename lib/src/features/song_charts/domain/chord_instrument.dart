enum ChordInstrument {
  guitar(
    id: 'guitar',
    openStringMidi: <int>[40, 45, 50, 55, 59, 64],
    openStringNames: <String>['E', 'A', 'D', 'G', 'B', 'E'],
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
  ukulele(
    id: 'ukulele',
    openStringMidi: <int>[67, 60, 64, 69],
    openStringNames: <String>['G', 'C', 'E', 'A'],
    maxFret: 12,
    maxSpan: 4,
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

  static ChordInstrument fromId(String id) {
    final normalized = id.trim().toLowerCase();
    for (final instrument in ChordInstrument.values) {
      if (instrument.id == normalized) {
        return instrument;
      }
    }
    throw ArgumentError.value(id, 'id', 'Unsupported instrument');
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
