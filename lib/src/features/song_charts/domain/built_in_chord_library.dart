import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';

class _BuiltInShape {
  const _BuiltInShape({
    required this.frets,
    required this.fingers,
    required this.voicingName,
    this.barres = const <ChordBarre>[],
    this.commonVoicingScore = 0.96,
  });

  final List<int> frets;
  final List<int> fingers;
  final String voicingName;
  final List<ChordBarre> barres;
  final double commonVoicingScore;
}

class _MovableTemplate {
  const _MovableTemplate({
    required this.rootStringIndex,
    required this.frets,
    required this.fingers,
    required this.voicingName,
    this.barreFromString,
    this.barreToString,
    this.commonVoicingScore = 0.88,
  });

  final int rootStringIndex;
  final List<int> frets;
  final List<int> fingers;
  final String voicingName;
  final int? barreFromString;
  final int? barreToString;
  final double commonVoicingScore;
}

class BuiltInChordLibrary {
  const BuiltInChordLibrary();

  static const List<String> starterChordNames = <String>[
    'C',
    'G',
    'D',
    'Am',
    'Em',
    'F',
    'A7',
    'Dm7',
  ];

  static const Map<String, List<_BuiltInShape>> _guitarOpenShapes =
      <String, List<_BuiltInShape>>{
        'c': [
          _BuiltInShape(
            frets: [-1, 3, 2, 0, 1, 0],
            fingers: [0, 3, 2, 0, 1, 0],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'cmaj7': [
          _BuiltInShape(
            frets: [-1, 3, 2, 0, 0, 0],
            fingers: [0, 3, 2, 0, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.98,
          ),
        ],
        'c7': [
          _BuiltInShape(
            frets: [-1, 3, 2, 3, 1, 0],
            fingers: [0, 3, 2, 4, 1, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.96,
          ),
        ],
        'cadd9': [
          _BuiltInShape(
            frets: [-1, 3, 2, 0, 3, 3],
            fingers: [0, 2, 1, 0, 3, 4],
            voicingName: 'Open',
            commonVoicingScore: 0.97,
          ),
        ],
        'c/g': [
          _BuiltInShape(
            frets: [3, 3, 2, 0, 1, 0],
            fingers: [3, 4, 2, 0, 1, 0],
            voicingName: 'Open slash',
            commonVoicingScore: 0.95,
          ),
        ],
        'd': [
          _BuiltInShape(
            frets: [-1, -1, 0, 2, 3, 2],
            fingers: [0, 0, 0, 1, 3, 2],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'dm': [
          _BuiltInShape(
            frets: [-1, -1, 0, 2, 3, 1],
            fingers: [0, 0, 0, 2, 3, 1],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'd7': [
          _BuiltInShape(
            frets: [-1, -1, 0, 2, 1, 2],
            fingers: [0, 0, 0, 2, 1, 3],
            voicingName: 'Open',
            commonVoicingScore: 0.98,
          ),
        ],
        'dmaj7': [
          _BuiltInShape(
            frets: [-1, -1, 0, 2, 2, 2],
            fingers: [0, 0, 0, 1, 1, 1],
            barres: [ChordBarre(fret: 2, startString: 3, endString: 5)],
            voicingName: 'Open',
            commonVoicingScore: 0.96,
          ),
        ],
        'dm7': [
          _BuiltInShape(
            frets: [-1, -1, 0, 2, 1, 1],
            fingers: [0, 0, 0, 2, 1, 1],
            barres: [ChordBarre(fret: 1, startString: 4, endString: 5)],
            voicingName: 'Open',
            commonVoicingScore: 0.97,
          ),
        ],
        'dsus2': [
          _BuiltInShape(
            frets: [-1, -1, 0, 2, 3, 0],
            fingers: [0, 0, 0, 1, 3, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.97,
          ),
        ],
        'dsus4': [
          _BuiltInShape(
            frets: [-1, -1, 0, 2, 3, 3],
            fingers: [0, 0, 0, 1, 3, 4],
            voicingName: 'Open',
            commonVoicingScore: 0.97,
          ),
        ],
        'd/f#': [
          _BuiltInShape(
            frets: [2, 0, 0, 2, 3, 2],
            fingers: [1, 0, 0, 2, 4, 3],
            voicingName: 'Open slash',
            commonVoicingScore: 0.95,
          ),
        ],
        'e': [
          _BuiltInShape(
            frets: [0, 2, 2, 1, 0, 0],
            fingers: [0, 2, 3, 1, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'em': [
          _BuiltInShape(
            frets: [0, 2, 2, 0, 0, 0],
            fingers: [0, 2, 3, 0, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'e7': [
          _BuiltInShape(
            frets: [0, 2, 0, 1, 0, 0],
            fingers: [0, 2, 0, 1, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.99,
          ),
        ],
        'em7': [
          _BuiltInShape(
            frets: [0, 2, 0, 0, 0, 0],
            fingers: [0, 2, 0, 0, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.98,
          ),
        ],
        'emaj7': [
          _BuiltInShape(
            frets: [0, 2, 1, 1, 0, 0],
            fingers: [0, 3, 1, 2, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.95,
          ),
        ],
        'esus4': [
          _BuiltInShape(
            frets: [0, 2, 2, 2, 0, 0],
            fingers: [0, 2, 3, 4, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.96,
          ),
        ],
        'e7#9': [
          _BuiltInShape(
            frets: [0, 7, 6, 7, 8, -1],
            fingers: [0, 2, 1, 3, 4, 0],
            voicingName: 'Hendrix chord',
            commonVoicingScore: 0.93,
          ),
        ],
        'f': [
          _BuiltInShape(
            frets: [1, 3, 3, 2, 1, 1],
            fingers: [1, 3, 4, 2, 1, 1],
            barres: [ChordBarre(fret: 1, startString: 0, endString: 5)],
            voicingName: 'E-shape barre',
            commonVoicingScore: 0.97,
          ),
          _BuiltInShape(
            frets: [-1, -1, 3, 2, 1, 1],
            fingers: [0, 0, 3, 2, 1, 1],
            barres: [ChordBarre(fret: 1, startString: 4, endString: 5)],
            voicingName: 'Compact open',
            commonVoicingScore: 0.94,
          ),
        ],
        'fmaj7': [
          _BuiltInShape(
            frets: [-1, -1, 3, 2, 1, 0],
            fingers: [0, 0, 3, 2, 1, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.97,
          ),
        ],
        'g': [
          _BuiltInShape(
            frets: [3, 2, 0, 0, 0, 3],
            fingers: [2, 1, 0, 0, 0, 3],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
          _BuiltInShape(
            frets: [3, 2, 0, 0, 3, 3],
            fingers: [2, 1, 0, 0, 3, 4],
            voicingName: 'Open rock',
            commonVoicingScore: 0.96,
          ),
        ],
        'g7': [
          _BuiltInShape(
            frets: [3, 2, 0, 0, 0, 1],
            fingers: [3, 2, 0, 0, 0, 1],
            voicingName: 'Open',
            commonVoicingScore: 0.99,
          ),
        ],
        'g6': [
          _BuiltInShape(
            frets: [3, 2, 0, 0, 0, 0],
            fingers: [2, 1, 0, 0, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.96,
          ),
        ],
        'g/b': [
          _BuiltInShape(
            frets: [-1, 2, 0, 0, 3, 3],
            fingers: [0, 1, 0, 0, 3, 4],
            voicingName: 'Open slash',
            commonVoicingScore: 0.95,
          ),
        ],
        'a': [
          _BuiltInShape(
            frets: [-1, 0, 2, 2, 2, 0],
            fingers: [0, 0, 1, 2, 3, 0],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'am': [
          _BuiltInShape(
            frets: [-1, 0, 2, 2, 1, 0],
            fingers: [0, 0, 2, 3, 1, 0],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'a7': [
          _BuiltInShape(
            frets: [-1, 0, 2, 0, 2, 0],
            fingers: [0, 0, 2, 0, 3, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.99,
          ),
        ],
        'am7': [
          _BuiltInShape(
            frets: [-1, 0, 2, 0, 1, 0],
            fingers: [0, 0, 2, 0, 1, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.99,
          ),
        ],
        'amaj7': [
          _BuiltInShape(
            frets: [-1, 0, 2, 1, 2, 0],
            fingers: [0, 0, 2, 1, 3, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.97,
          ),
        ],
        'asus2': [
          _BuiltInShape(
            frets: [-1, 0, 2, 2, 0, 0],
            fingers: [0, 0, 1, 2, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.97,
          ),
        ],
        'asus4': [
          _BuiltInShape(
            frets: [-1, 0, 2, 2, 3, 0],
            fingers: [0, 0, 1, 2, 3, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.97,
          ),
        ],
        'b7': [
          _BuiltInShape(
            frets: [-1, 2, 1, 2, 0, 2],
            fingers: [0, 2, 1, 3, 0, 4],
            voicingName: 'Open',
            commonVoicingScore: 0.96,
          ),
        ],
      };

  static const Map<String, List<_MovableTemplate>> _guitarMovableTemplates =
      <String, List<_MovableTemplate>>{
        '': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, 2, 2, 1, 0, 0],
            fingers: [1, 3, 4, 2, 1, 1],
            voicingName: 'E-shape barre',
            barreFromString: 0,
            barreToString: 5,
            commonVoicingScore: 0.92,
          ),
          _MovableTemplate(
            rootStringIndex: 1,
            frets: [-1, 0, 2, 2, 2, 0],
            fingers: [0, 1, 2, 3, 4, 1],
            voicingName: 'A-shape barre',
            barreFromString: 1,
            barreToString: 5,
            commonVoicingScore: 0.9,
          ),
        ],
        'm': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, 2, 2, 0, 0, 0],
            fingers: [1, 3, 4, 1, 1, 1],
            voicingName: 'Em-shape barre',
            barreFromString: 0,
            barreToString: 5,
            commonVoicingScore: 0.92,
          ),
          _MovableTemplate(
            rootStringIndex: 1,
            frets: [-1, 0, 2, 2, 1, 0],
            fingers: [0, 1, 3, 4, 2, 1],
            voicingName: 'Am-shape barre',
            barreFromString: 1,
            barreToString: 5,
            commonVoicingScore: 0.91,
          ),
        ],
        '7': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, 2, 0, 1, 0, 0],
            fingers: [1, 3, 1, 2, 1, 1],
            voicingName: 'E7-shape barre',
            barreFromString: 0,
            barreToString: 5,
            commonVoicingScore: 0.9,
          ),
          _MovableTemplate(
            rootStringIndex: 1,
            frets: [-1, 0, 2, 0, 2, 0],
            fingers: [0, 1, 3, 1, 4, 1],
            voicingName: 'A7-shape barre',
            barreFromString: 1,
            barreToString: 5,
            commonVoicingScore: 0.89,
          ),
        ],
        'maj7': [
          _MovableTemplate(
            rootStringIndex: 1,
            frets: [-1, 0, 2, 1, 2, 0],
            fingers: [0, 1, 3, 2, 4, 1],
            voicingName: 'Amaj7-shape barre',
            barreFromString: 1,
            barreToString: 5,
            commonVoicingScore: 0.9,
          ),
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, -1, 1, 1, 0, -1],
            fingers: [1, 0, 3, 4, 2, 0],
            voicingName: 'Jazz shell',
            commonVoicingScore: 0.88,
          ),
        ],
        'm7': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, 2, 0, 0, 0, 0],
            fingers: [1, 3, 1, 1, 1, 1],
            voicingName: 'Em7-shape barre',
            barreFromString: 0,
            barreToString: 5,
            commonVoicingScore: 0.9,
          ),
          _MovableTemplate(
            rootStringIndex: 1,
            frets: [-1, 0, 2, 0, 1, 0],
            fingers: [0, 1, 3, 1, 2, 1],
            voicingName: 'Am7-shape barre',
            barreFromString: 1,
            barreToString: 5,
            commonVoicingScore: 0.91,
          ),
        ],
        'm7b5': [
          _MovableTemplate(
            rootStringIndex: 1,
            frets: [-1, 0, 1, 0, 1, -1],
            fingers: [0, 1, 3, 2, 4, 0],
            voicingName: 'Half-diminished',
            commonVoicingScore: 0.9,
          ),
        ],
        'dim7': [
          _MovableTemplate(
            rootStringIndex: 1,
            frets: [-1, 0, 1, -1, 1, 0],
            fingers: [0, 1, 3, 0, 4, 2],
            voicingName: 'Diminished 7th',
            commonVoicingScore: 0.88,
          ),
        ],
        '5': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, 2, 2, -1, -1, -1],
            fingers: [1, 3, 4, 0, 0, 0],
            voicingName: 'Power chord (6th)',
            commonVoicingScore: 0.96,
          ),
          _MovableTemplate(
            rootStringIndex: 1,
            frets: [-1, 0, 2, 2, -1, -1],
            fingers: [0, 1, 3, 4, 0, 0],
            voicingName: 'Power chord (5th)',
            commonVoicingScore: 0.95,
          ),
        ],
        '9': [
          _MovableTemplate(
            rootStringIndex: 1,
            frets: [-1, 1, 0, 1, 1, 1],
            fingers: [0, 2, 1, 3, 3, 3],
            voicingName: 'Funk 9th',
            commonVoicingScore: 0.92,
          ),
        ],
        'sus4': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, 2, 2, 2, 0, 0],
            fingers: [1, 2, 3, 4, 1, 1],
            voicingName: 'Esus4-shape barre',
            barreFromString: 0,
            barreToString: 5,
            commonVoicingScore: 0.87,
          ),
        ],
      };

  static const Map<String, List<_BuiltInShape>> _ukuleleOpenShapes =
      <String, List<_BuiltInShape>>{
        'c': [
          _BuiltInShape(
            frets: [0, 0, 0, 3],
            fingers: [0, 0, 0, 3],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'cm': [
          _BuiltInShape(
            frets: [0, 3, 3, 3],
            fingers: [0, 1, 2, 3],
            voicingName: 'Open',
            commonVoicingScore: 0.97,
          ),
        ],
        'c7': [
          _BuiltInShape(
            frets: [0, 0, 0, 1],
            fingers: [0, 0, 0, 1],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'cmaj7': [
          _BuiltInShape(
            frets: [0, 0, 0, 2],
            fingers: [0, 0, 0, 2],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'cm7': [
          _BuiltInShape(
            frets: [3, 3, 3, 3],
            fingers: [1, 1, 1, 1],
            barres: [ChordBarre(fret: 3, startString: 0, endString: 3)],
            voicingName: 'Barre',
            commonVoicingScore: 0.96,
          ),
        ],
        'cadd9': [
          _BuiltInShape(
            frets: [0, 2, 0, 3],
            fingers: [0, 1, 0, 3],
            voicingName: 'Open',
            commonVoicingScore: 0.95,
          ),
        ],
        'd': [
          _BuiltInShape(
            frets: [2, 2, 2, 0],
            fingers: [1, 2, 3, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.99,
          ),
        ],
        'dm': [
          _BuiltInShape(
            frets: [2, 2, 1, 0],
            fingers: [2, 3, 1, 0],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'd7': [
          _BuiltInShape(
            frets: [2, 2, 2, 3],
            fingers: [1, 1, 1, 2],
            barres: [ChordBarre(fret: 2, startString: 0, endString: 2)],
            voicingName: 'Barre',
            commonVoicingScore: 0.96,
          ),
        ],
        'dm7': [
          _BuiltInShape(
            frets: [2, 2, 1, 3],
            fingers: [2, 3, 1, 4],
            voicingName: 'Open',
            commonVoicingScore: 0.96,
          ),
        ],
        'e': [
          _BuiltInShape(
            frets: [4, 4, 4, 2],
            fingers: [2, 3, 4, 1],
            voicingName: 'Position 2',
            commonVoicingScore: 0.94,
          ),
        ],
        'em': [
          _BuiltInShape(
            frets: [0, 4, 3, 2],
            fingers: [0, 3, 2, 1],
            voicingName: 'Open',
            commonVoicingScore: 0.99,
          ),
        ],
        'e7': [
          _BuiltInShape(
            frets: [1, 2, 0, 2],
            fingers: [1, 2, 0, 3],
            voicingName: 'Open',
            commonVoicingScore: 0.98,
          ),
        ],
        'em7': [
          _BuiltInShape(
            frets: [0, 2, 0, 2],
            fingers: [0, 1, 0, 2],
            voicingName: 'Open',
            commonVoicingScore: 0.98,
          ),
        ],
        'f': [
          _BuiltInShape(
            frets: [2, 0, 1, 0],
            fingers: [2, 0, 1, 0],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'fm': [
          _BuiltInShape(
            frets: [1, 0, 1, 3],
            fingers: [1, 0, 2, 4],
            voicingName: 'Open',
            commonVoicingScore: 0.96,
          ),
        ],
        'f7': [
          _BuiltInShape(
            frets: [2, 3, 1, 0],
            fingers: [2, 3, 1, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.96,
          ),
        ],
        'fmaj7': [
          _BuiltInShape(
            frets: [2, 4, 1, 3],
            fingers: [2, 4, 1, 3],
            voicingName: 'Open',
            commonVoicingScore: 0.93,
          ),
        ],
        'g': [
          _BuiltInShape(
            frets: [0, 2, 3, 2],
            fingers: [0, 1, 3, 2],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'gm': [
          _BuiltInShape(
            frets: [0, 2, 3, 1],
            fingers: [0, 2, 3, 1],
            voicingName: 'Open',
            commonVoicingScore: 0.99,
          ),
        ],
        'g7': [
          _BuiltInShape(
            frets: [0, 2, 1, 2],
            fingers: [0, 2, 1, 3],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'a': [
          _BuiltInShape(
            frets: [2, 1, 0, 0],
            fingers: [2, 1, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'am': [
          _BuiltInShape(
            frets: [2, 0, 0, 0],
            fingers: [2, 0, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'a7': [
          _BuiltInShape(
            frets: [0, 1, 0, 0],
            fingers: [0, 1, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'am7': [
          _BuiltInShape(
            frets: [0, 0, 0, 0],
            fingers: [0, 0, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 1.0,
          ),
        ],
        'amaj7': [
          _BuiltInShape(
            frets: [1, 1, 0, 0],
            fingers: [1, 2, 0, 0],
            voicingName: 'Open',
            commonVoicingScore: 0.98,
          ),
        ],
        'b': [
          _BuiltInShape(
            frets: [4, 3, 2, 2],
            fingers: [3, 2, 1, 1],
            barres: [ChordBarre(fret: 2, startString: 2, endString: 3)],
            voicingName: 'Bb-shape barre',
            commonVoicingScore: 0.94,
          ),
        ],
        'bm': [
          _BuiltInShape(
            frets: [4, 2, 2, 2],
            fingers: [3, 1, 1, 1],
            barres: [ChordBarre(fret: 2, startString: 1, endString: 3)],
            voicingName: 'Barre',
            commonVoicingScore: 0.95,
          ),
        ],
        'b7': [
          _BuiltInShape(
            frets: [2, 3, 2, 2],
            fingers: [1, 2, 1, 1],
            barres: [ChordBarre(fret: 2, startString: 0, endString: 3)],
            voicingName: 'Barre',
            commonVoicingScore: 0.95,
          ),
        ],
        'a#': [
          _BuiltInShape(
            frets: [3, 2, 1, 1],
            fingers: [3, 2, 1, 1],
            barres: [ChordBarre(fret: 1, startString: 2, endString: 3)],
            voicingName: 'Bb-shape barre',
            commonVoicingScore: 0.97,
          ),
        ],
      };

  static const Map<String, List<_MovableTemplate>> _ukuleleMovableTemplates =
      <String, List<_MovableTemplate>>{
        '': [
          _MovableTemplate(
            rootStringIndex: 3,
            frets: [2, 1, 0, 0],
            fingers: [3, 2, 1, 1],
            voicingName: 'Movable barre',
            barreFromString: 2,
            barreToString: 3,
            commonVoicingScore: 0.9,
          ),
        ],
        'm': [
          _MovableTemplate(
            rootStringIndex: 3,
            frets: [2, 0, 0, 0],
            fingers: [3, 1, 1, 1],
            voicingName: 'Movable minor barre',
            barreFromString: 1,
            barreToString: 3,
            commonVoicingScore: 0.9,
          ),
        ],
        '7': [
          _MovableTemplate(
            rootStringIndex: 1,
            frets: [0, 0, 0, 1],
            fingers: [1, 1, 1, 2],
            voicingName: 'Movable 7th barre',
            barreFromString: 0,
            barreToString: 2,
            commonVoicingScore: 0.89,
          ),
        ],
        'm7': [
          _MovableTemplate(
            rootStringIndex: 3,
            frets: [0, 0, 0, 0],
            fingers: [1, 1, 1, 1],
            voicingName: 'Full barre',
            barreFromString: 0,
            barreToString: 3,
            commonVoicingScore: 0.9,
          ),
        ],
      };

  static const Map<String, List<_MovableTemplate>> _bassMovableTemplates =
      <String, List<_MovableTemplate>>{
        '': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, 2, 2, 1],
            fingers: [1, 3, 4, 2],
            voicingName: 'Major triad',
            commonVoicingScore: 0.95,
          ),
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, -1, 2, 1],
            fingers: [1, 0, 3, 2],
            voicingName: '10th voicing',
            commonVoicingScore: 0.93,
          ),
        ],
        'm': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, 2, 2, 0],
            fingers: [1, 3, 4, 1],
            voicingName: 'Minor triad',
            barreFromString: 0,
            barreToString: 3,
            commonVoicingScore: 0.95,
          ),
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, -1, 2, 0],
            fingers: [1, 0, 3, 1],
            voicingName: 'Minor 10th',
            barreFromString: 0,
            barreToString: 3,
            commonVoicingScore: 0.92,
          ),
        ],
        '7': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, -1, 0, 1],
            fingers: [1, 0, 1, 2],
            voicingName: 'Dominant shell',
            barreFromString: 0,
            barreToString: 2,
            commonVoicingScore: 0.94,
          ),
        ],
        'maj7': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, -1, 1, 1],
            fingers: [1, 0, 2, 3],
            voicingName: 'Major 7th shell',
            commonVoicingScore: 0.94,
          ),
        ],
        'm7': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, -1, 0, 0],
            fingers: [1, 0, 1, 1],
            voicingName: 'Minor 7th shell',
            barreFromString: 0,
            barreToString: 3,
            commonVoicingScore: 0.94,
          ),
        ],
        '5': [
          _MovableTemplate(
            rootStringIndex: 0,
            frets: [0, 2, 2, -1],
            fingers: [1, 3, 4, 0],
            voicingName: 'Power chord',
            commonVoicingScore: 0.96,
          ),
          _MovableTemplate(
            rootStringIndex: 1,
            frets: [-1, 0, 2, 2],
            fingers: [0, 1, 3, 4],
            voicingName: 'Upper power chord',
            commonVoicingScore: 0.94,
          ),
        ],
      };

  List<ChordChart> lookup(ParsedChord chord, ChordInstrument instrument) {
    final results = <ChordChart>[];
    final seenIds = <String>{};

    void addChart(_BuiltInShape shape) {
      final chart = buildChartFromShape(
        chord: chord,
        instrument: instrument,
        frets: shape.frets,
        fingers: shape.fingers,
        barres: shape.barres,
        voicingName: shape.voicingName,
        source: ChordChartSource.builtIn,
        commonVoicingOverride: shape.commonVoicingScore,
      );
      if (seenIds.add(chart.id)) {
        results.add(chart);
      }
    }

    // 1. Exact open/curated shape lookup
    final openTable = switch (instrument) {
      ChordInstrument.guitar => _guitarOpenShapes,
      ChordInstrument.ukulele => _ukuleleOpenShapes,
      ChordInstrument.bass => const <String, List<_BuiltInShape>>{},
    };
    final exactShapes = openTable[chord.normalizedKey];
    if (exactShapes != null) {
      for (final shape in exactShapes) {
        addChart(shape);
      }
    }

    // 2. Movable shapes for non-slash chords
    if (!chord.isSlashChord) {
      final movableTable = switch (instrument) {
        ChordInstrument.guitar => _guitarMovableTemplates,
        ChordInstrument.ukulele => _ukuleleMovableTemplates,
        ChordInstrument.bass => _bassMovableTemplates,
      };
      final templates = movableTable[chord.qualitySuffix.toLowerCase()];
      if (templates != null) {
        for (final template in templates) {
          final openRootPitch =
              instrument.openStringMidi[template.rootStringIndex] % 12;
          final baseRootFret = template.frets[template.rootStringIndex];
          final targetShift =
              (chord.rootPitchClass - (openRootPitch + baseRootFret) + 12) % 12;
          final minTemplateFret = template.frets
              .where((fret) => fret >= 0)
              .reduce((a, b) => a < b ? a : b);
          final shift = targetShift == 0 && minTemplateFret == 0
              ? (instrument == ChordInstrument.bass ? 0 : 12)
              : targetShift;

          final shiftedFrets = template.frets
              .map((fret) => fret < 0 ? -1 : fret + shift)
              .toList(growable: false);
          final maxFret = shiftedFrets
              .where((fret) => fret > 0)
              .fold<int>(0, (prev, f) => f > prev ? f : prev);
          if (maxFret > instrument.maxFret) continue;

          // Verify all sounded notes belong to the parsed chord
          var valid = true;
          for (var s = 0; s < shiftedFrets.length; s++) {
            if (shiftedFrets[s] < 0) continue;
            final pc = (instrument.openStringMidi[s] + shiftedFrets[s]) % 12;
            if (!chord.pitchClasses.contains(pc)) {
              valid = false;
              break;
            }
          }
          if (!valid) continue;

          final shiftedFingers = <int>[];
          for (var s = 0; s < shiftedFrets.length; s++) {
            shiftedFingers.add(shiftedFrets[s] <= 0 ? 0 : template.fingers[s]);
          }
          final barres = <ChordBarre>[];
          if (shift > 0 &&
              template.barreFromString != null &&
              template.barreToString != null) {
            final barreFret = shiftedFrets[template.barreFromString!];
            if (barreFret > 0) {
              barres.add(
                ChordBarre(
                  fret: barreFret,
                  startString: template.barreFromString!,
                  endString: template.barreToString!,
                ),
              );
            }
          }

          addChart(
            _BuiltInShape(
              frets: shiftedFrets,
              fingers: shiftedFingers,
              barres: barres,
              voicingName: shift > 0
                  ? '${template.voicingName} (fret $shift)'
                  : template.voicingName,
              commonVoicingScore: template.commonVoicingScore,
            ),
          );
        }
      }
    }

    return results;
  }

  static ChordChart buildChartFromShape({
    required ParsedChord chord,
    required ChordInstrument instrument,
    required List<int> frets,
    required List<int> fingers,
    required List<ChordBarre> barres,
    required String voicingName,
    ChordVoicingType? voicingType,
    int? voicingFret,
    required ChordChartSource source,
    double? commonVoicingOverride,
    int referenceFret = 1,
  }) {
    final resolvedVoicing =
        voicingType != null
        ? (type: voicingType, fret: voicingFret)
        : _inferVoicingDescriptor(voicingName);
    final positiveFrets = frets.where((f) => f > 0).toList()..sort();
    final maxFret = positiveFrets.isEmpty ? 0 : positiveFrets.last;
    final minFret = positiveFrets.isEmpty ? 1 : positiveFrets.first;
    final baseFret = maxFret <= 5 ? 1 : minFret;

    final notes = <String>[];
    final intervals = <String>[];
    final soundedPcs = <int>{};
    int? lowestMidi;
    int? lowestMidiPc;

    for (var s = 0; s < frets.length; s++) {
      if (frets[s] < 0) continue;
      final midi = instrument.openStringMidi[s] + frets[s];
      final pc = midi % 12;
      soundedPcs.add(pc);
      notes.add(
        ChordInstrument.midiNoteName(midi, preferFlats: chord.preferFlats),
      );
      final semitones = (pc - chord.rootPitchClass + 12) % 12;
      intervals.add(
        ParsedChord.intervalLabel(semitones, chordIntervals: chord.intervals),
      );
      if (lowestMidi == null || midi < lowestMidi) {
        lowestMidi = midi;
        lowestMidiPc = pc;
      }
    }

    final ranking = scoreVoicing(
      chord: chord,
      instrument: instrument,
      frets: frets,
      fingers: fingers,
      barres: barres,
      soundedPitchClasses: soundedPcs,
      lowestPitchClass: lowestMidiPc ?? chord.rootPitchClass,
      source: source,
      commonVoicingOverride: commonVoicingOverride,
      referenceFret: referenceFret,
    );

    return ChordChart(
      id: ChordChart.buildId(instrument, frets),
      instrument: instrument,
      chordName: chord.canonicalName,
      normalizedChordName: chord.normalizedKey,
      frets: List<int>.unmodifiable(frets),
      baseFret: baseFret,
      fingers: List<int>.unmodifiable(fingers),
      barres: List<ChordBarre>.unmodifiable(barres),
      notes: List<String>.unmodifiable(notes),
      intervals: List<String>.unmodifiable(intervals),
      voicingName: voicingName,
      voicingType: resolvedVoicing.type,
      voicingFret: resolvedVoicing.fret,
      source: source,
      ranking: ranking,
    );
  }

  static ({ChordVoicingType type, int? fret}) _inferVoicingDescriptor(
    String voicingName,
  ) {
    final fretMatch = RegExp(r'\(fret (\d+)\)$').firstMatch(voicingName);
    final fret = fretMatch != null ? int.tryParse(fretMatch.group(1)!) : null;
    final base = fretMatch != null
        ? voicingName.substring(0, fretMatch.start).trim()
        : voicingName.trim();
    if (base.startsWith('Position ')) {
      final pos = int.tryParse(base.substring('Position '.length));
      return (type: ChordVoicingType.position, fret: pos);
    }
    final type = switch (base) {
      'Open' => ChordVoicingType.open,
      'Open rock' => ChordVoicingType.openRock,
      'Open slash' => ChordVoicingType.openSlash,
      'Compact open' => ChordVoicingType.compactOpen,
      'Barre' => ChordVoicingType.barre,
      'E-shape barre' => ChordVoicingType.eShapeBarre,
      'A-shape barre' => ChordVoicingType.aShapeBarre,
      'Em-shape barre' => ChordVoicingType.emShapeBarre,
      'Am-shape barre' => ChordVoicingType.amShapeBarre,
      'E7-shape barre' => ChordVoicingType.e7ShapeBarre,
      'A7-shape barre' => ChordVoicingType.a7ShapeBarre,
      'Amaj7-shape barre' => ChordVoicingType.amaj7ShapeBarre,
      'Em7-shape barre' => ChordVoicingType.em7ShapeBarre,
      'Am7-shape barre' => ChordVoicingType.am7ShapeBarre,
      'Esus4-shape barre' => ChordVoicingType.esus4ShapeBarre,
      'Bb-shape barre' => ChordVoicingType.bbShapeBarre,
      'Movable barre' => ChordVoicingType.movableBarre,
      'Movable minor barre' => ChordVoicingType.movableMinorBarre,
      'Movable 7th barre' => ChordVoicingType.movable7thBarre,
      'Full barre' => ChordVoicingType.fullBarre,
      'Jazz shell' => ChordVoicingType.jazzShell,
      'Half-diminished' => ChordVoicingType.halfDiminished,
      'Diminished 7th' => ChordVoicingType.diminished7th,
      'Power chord' ||
      'Power chord (6th)' ||
      'Power chord (5th)' ||
      'Upper power chord' => ChordVoicingType.powerChord,
      'Funk 9th' => ChordVoicingType.funk9th,
      'Hendrix chord' => ChordVoicingType.hendrixChord,
      'Major triad' => ChordVoicingType.majorTriad,
      'Minor triad' => ChordVoicingType.minorTriad,
      '10th voicing' => ChordVoicingType.tenthVoicing,
      'Minor 10th' => ChordVoicingType.minorTenth,
      'Dominant shell' => ChordVoicingType.dominantShell,
      'Major 7th shell' => ChordVoicingType.major7thShell,
      'Minor 7th shell' => ChordVoicingType.minor7thShell,
      'Slash voicing' => ChordVoicingType.slashVoicing,
      'Inversion' => ChordVoicingType.inversion,
      'Open voicing' => ChordVoicingType.openVoicing,
      _ => ChordVoicingType.custom,
    };
    return (type: type, fret: fret);
  }

  static ChordChartRanking scoreVoicing({
    required ParsedChord chord,
    required ChordInstrument instrument,
    required List<int> frets,
    required List<int> fingers,
    required List<ChordBarre> barres,
    required Set<int> soundedPitchClasses,
    required int lowestPitchClass,
    required ChordChartSource source,
    double? commonVoicingOverride,
    int referenceFret = 1,
  }) {
    // 1. Musical preference: required tones + bass accuracy + optional tones
    final requiredPcs = chord.requiredPitchClasses;
    final coveredRequired = requiredPcs
        .where(soundedPitchClasses.contains)
        .length;
    final requiredCoverage = requiredPcs.isEmpty
        ? 1.0
        : coveredRequired / requiredPcs.length;

    final optionalPcs = chord.optionalIntervals
        .map((i) => (chord.rootPitchClass + i) % 12)
        .toSet();
    final optionalBonus = optionalPcs.isEmpty
        ? 0.1
        : 0.1 *
              (optionalPcs.where(soundedPitchClasses.contains).length /
                  optionalPcs.length);

    final bassMatches = lowestPitchClass == chord.bassPitchClass;
    final bassScore = bassMatches
        ? 0.25
        : (instrument == ChordInstrument.ukulele && !chord.isSlashChord
              ? 0.18
              : 0.05);

    final musicalPreference = (requiredCoverage * 0.65 + bassScore + optionalBonus)
        .clamp(0.0, 1.0);

    // 2. Common voicing: contiguous strings, open strings, string utilization
    final soundedIndices = <int>[];
    var openCount = 0;
    for (var s = 0; s < frets.length; s++) {
      if (frets[s] >= 0) {
        soundedIndices.add(s);
        if (frets[s] == 0) openCount++;
      }
    }
    var interiorMutes = 0;
    if (soundedIndices.length >= 2) {
      for (var s = soundedIndices.first + 1; s < soundedIndices.last; s++) {
        if (frets[s] < 0) interiorMutes++;
      }
    }
    final stringRatio = soundedIndices.length / instrument.stringCount;
    final computedCommon =
        (0.55 +
                stringRatio * 0.28 +
                (openCount > 0 ? 0.12 : 0.0) -
                interiorMutes * 0.18)
            .clamp(0.0, 1.0);
    final commonVoicing = (commonVoicingOverride ?? computedCommon).clamp(
      0.0,
      1.0,
    );

    // 3. Difficulty (0.0 easiest -> 1.0 hardest)
    final positiveFrets = frets.where((f) => f > 0).toList()..sort();
    final span = positiveFrets.length <= 1
        ? 0
        : positiveFrets.last - positiveFrets.first;
    final usedFingers = fingers.where((f) => f > 0).toSet().length;
    final hasBarre = barres.isNotEmpty;
    final rawDifficulty =
        (span * 0.14) +
        (usedFingers * 0.09) +
        (hasBarre ? 0.2 : 0.0) +
        (interiorMutes * 0.12) -
        (openCount > 0 && !hasBarre ? 0.1 : 0.0);
    final difficultyScore = rawDifficulty.clamp(0.05, 0.98);

    // 4. Fret movement (1.0 open/first position -> lower as anchor fret rises)
    final anchorFret = positiveFrets.isEmpty ? 0 : positiveFrets.first;
    final distance = (anchorFret - referenceFret).abs();
    final fretMovement = anchorFret == 0
        ? 1.0
        : (1.0 - (distance / (instrument.maxFret * 1.15))).clamp(0.1, 1.0);

    final overallScore =
        ((musicalPreference * 0.38) +
                (commonVoicing * 0.24) +
                ((1.0 - difficultyScore) * 0.22) +
                (fretMovement * 0.16))
            .clamp(0.0, 1.0);

    final confidence = source == ChordChartSource.builtIn
        ? (bassMatches && requiredCoverage >= 0.99 ? 1.0 : 0.94)
        : ((requiredCoverage * 0.6) +
                  (bassMatches ? 0.22 : 0.08) +
                  ((1.0 - difficultyScore) * 0.16))
              .clamp(0.45, 0.97);

    return ChordChartRanking(
      musicalPreference: musicalPreference,
      commonVoicing: commonVoicing,
      difficultyScore: difficultyScore,
      fretMovement: fretMovement,
      overallScore: overallScore,
      confidence: confidence,
      difficulty: ChordDifficulty.fromScore(difficultyScore),
    );
  }
}
