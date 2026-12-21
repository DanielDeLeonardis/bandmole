import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ChordInstrument exposes all 12 catalog instruments and rejects unknown ids', () {
    expect(ChordInstrument.values, hasLength(12));
    expect(ChordInstrument.values, [
      ChordInstrument.guitar,
      ChordInstrument.guitar7,
      ChordInstrument.bass,
      ChordInstrument.bass5,
      ChordInstrument.ukulele,
      ChordInstrument.baritoneUkulele,
      ChordInstrument.mandolin,
      ChordInstrument.banjo5,
      ChordInstrument.banjoTenor,
      ChordInstrument.cavaquinho,
      ChordInstrument.bouzouki,
      ChordInstrument.piano,
    ]);
    expect(ChordInstrument.fromId('GUITAR'), ChordInstrument.guitar);
    expect(ChordInstrument.fromId('guitar7'), ChordInstrument.guitar7);
    expect(ChordInstrument.fromId('bass'), ChordInstrument.bass);
    expect(ChordInstrument.fromId('bass5'), ChordInstrument.bass5);
    expect(ChordInstrument.fromId('Ukulele'), ChordInstrument.ukulele);
    expect(
      ChordInstrument.fromId('baritone_ukulele'),
      ChordInstrument.baritoneUkulele,
    );
    expect(ChordInstrument.fromId('mandolin'), ChordInstrument.mandolin);
    expect(ChordInstrument.fromId('banjo5'), ChordInstrument.banjo5);
    expect(ChordInstrument.fromId('banjo_tenor'), ChordInstrument.banjoTenor);
    expect(ChordInstrument.fromId('cavaquinho'), ChordInstrument.cavaquinho);
    expect(ChordInstrument.fromId('bouzouki'), ChordInstrument.bouzouki);
    expect(ChordInstrument.fromId('piano'), ChordInstrument.piano);
    expect(() => ChordInstrument.fromId('kazoo'), throwsArgumentError);
    expect(ChordInstrument.tryFromId('kazoo'), isNull);

    expect(ChordInstrument.pitchClassName(1), 'C#');
    expect(ChordInstrument.pitchClassName(1, preferFlats: true), 'Db');
    expect(ChordInstrument.midiNoteName(60), 'C4');
    expect(ChordInstrument.midiNoteName(58, preferFlats: true), 'Bb3');
  });

  test('parses sharps, flats, minor, major, diminished, augmented, power, and sus', () {
    final c = ParsedChord.tryParse('C')!;
    expect(c.canonicalName, 'C');
    expect(c.intervals, {0, 4, 7});
    expect(c.isSlashChord, isFalse);

    final fSharpMinor = ParsedChord.tryParse('F#m')!;
    expect(fSharpMinor.canonicalName, 'F#m');
    expect(fSharpMinor.rootPitchClass, 6);
    expect(fSharpMinor.intervals, {0, 3, 7});

    final bbMaj7 = ParsedChord.tryParse('BbΔ7')!;
    expect(bbMaj7.canonicalName, 'Bbmaj7');
    expect(bbMaj7.preferFlats, isTrue);
    expect(bbMaj7.intervals, {0, 4, 7, 11});

    final dim7 = ParsedChord.tryParse('C°7')!;
    expect(dim7.intervals, {0, 3, 6, 9});

    final halfDim = ParsedChord.tryParse('Bø')!;
    expect(halfDim.intervals, {0, 3, 6, 10});

    final aug = ParsedChord.tryParse('G+')!;
    expect(aug.intervals, {0, 4, 8});

    final power = ParsedChord.tryParse('E5')!;
    expect(power.intervals, {0, 7});

    final sus2 = ParsedChord.tryParse('Dsus2')!;
    expect(sus2.intervals, {0, 2, 7});

    final sus4 = ParsedChord.tryParse('Asus4')!;
    expect(sus4.intervals, {0, 5, 7});

    final minMaj7 = ParsedChord.tryParse('CmMaj7')!;
    expect(minMaj7.intervals, {0, 3, 7, 11});
  });

  test('parses extensions, alterations, omissions, and slash chords', () {
    final slash = ParsedChord.tryParse('D/F#')!;
    expect(slash.canonicalName, 'D/F#');
    expect(slash.isSlashChord, isTrue);
    expect(slash.rootPitchClass, 2);
    expect(slash.bassPitchClass, 6);

    final altered = ParsedChord.tryParse('G7(#9,b13)')!;
    expect(altered.intervals, containsAll(<int>[0, 4, 10, 3, 8]));
    expect(altered.requiredIntervals, containsAll(<int>[0, 4, 10, 3, 8]));

    final alt = ParsedChord.tryParse('C7alt')!;
    expect(alt.intervals, containsAll(<int>[0, 4, 10, 1, 3, 6, 8]));

    final sixNine = ParsedChord.tryParse('C6/9')!;
    expect(sixNine.intervals, {0, 4, 7, 9, 2});

    final nine = ParsedChord.tryParse('A9')!;
    expect(nine.intervals, {0, 4, 7, 10, 2});

    final eleven = ParsedChord.tryParse('Dm11')!;
    expect(eleven.intervals, {0, 3, 7, 10, 2, 5});

    final thirteen = ParsedChord.tryParse('G13')!;
    expect(thirteen.intervals, {0, 4, 7, 10, 2, 5, 9});

    final addMod = ParsedChord.tryParse('Cadd9no5')!;
    expect(addMod.intervals, {0, 4, 2});

    final extraMods = ParsedChord.tryParse('Cadd2add4add11add13no3')!;
    expect(extraMods.intervals, containsAll(<int>[0, 2, 5, 7, 9]));

    final majExt = ParsedChord.tryParse('Cmaj9#11')!;
    expect(majExt.intervals, containsAll(<int>[0, 4, 11, 2, 6]));

    final flatFive = ParsedChord.tryParse('C7b5b9')!;
    expect(flatFive.intervals, containsAll(<int>[0, 4, 6, 10, 1]));

    final sharpFive = ParsedChord.tryParse('C7#5')!;
    expect(sharpFive.intervals, containsAll(<int>[0, 4, 8, 10]));

    final shortSus = ParsedChord.tryParse('C2')!;
    expect(shortSus.intervals, {0, 2, 7});
    final shortSus4 = ParsedChord.tryParse('C4')!;
    expect(shortSus4.intervals, {0, 5, 7});
    final plainSix = ParsedChord.tryParse('C6')!;
    expect(plainSix.intervals, {0, 4, 7, 9});
    final plainMaj = ParsedChord.tryParse('Cmaj')!;
    expect(plainMaj.intervals, {0, 4, 7});
    final majAfter = ParsedChord.tryParse('Cmmaj7')!;
    expect(majAfter.intervals, {0, 3, 7, 11});
    final maj9After = ParsedChord.tryParse('Cmmaj9')!;
    expect(maj9After.intervals, containsAll(<int>[0, 3, 11, 2]));
    final maj11After = ParsedChord.tryParse('Cmmaj11')!;
    expect(maj11After.intervals, containsAll(<int>[0, 3, 11, 5]));
    final maj13After = ParsedChord.tryParse('Cmmaj13')!;
    expect(maj13After.intervals, containsAll(<int>[0, 3, 11, 9]));

    // Minus-minor shorthand, maj#11, b11/#13 alterations, and parenthesized minor-major extensions.
    expect(ParsedChord.tryParse('C-')!.intervals, {0, 3, 7});
    expect(
      ParsedChord.tryParse('Cmaj#11')!.intervals,
      containsAll(<int>[0, 4, 7, 11, 6]),
    );
    expect(ParsedChord.tryParse('C7b11')!.intervals, {0, 4, 7, 10});
    expect(ParsedChord.tryParse('C7#13')!.intervals, {0, 4, 7, 10});
    expect(
      ParsedChord.tryParse('Cm(maj7)')!.intervals,
      containsAll(<int>[0, 3, 7, 11]),
    );
    expect(
      ParsedChord.tryParse('Cm(maj9)')!.intervals,
      containsAll(<int>[0, 3, 11, 2]),
    );
    expect(
      ParsedChord.tryParse('Cm(maj11)')!.intervals,
      containsAll(<int>[0, 3, 11, 5]),
    );
    expect(
      ParsedChord.tryParse('Cm(maj13)')!.intervals,
      containsAll(<int>[0, 3, 11, 9]),
    );
  });

  test('rejects invalid chord strings and formats interval labels', () {
    expect(ParsedChord.tryParse(''), isNull);
    expect(ParsedChord.tryParse('H7'), isNull);
    expect(ParsedChord.tryParse('Cfoobar'), isNull);
    expect(ParsedChord.normalizeChordKey('  Bb maj7 '), 'a#maj7');
    expect(ParsedChord.normalizeChordKey('  invalid chord '), 'invalidchord');

    expect(ParsedChord.intervalLabel(0), 'R');
    expect(ParsedChord.intervalLabel(1), 'b9');
    expect(ParsedChord.intervalLabel(2, chordIntervals: {0, 2, 7}), '2');
    expect(ParsedChord.intervalLabel(2, chordIntervals: {0, 4, 7, 2}), '9');
    expect(ParsedChord.intervalLabel(3, chordIntervals: {0, 4, 3}), '#9');
    expect(ParsedChord.intervalLabel(3, chordIntervals: {0, 3, 7}), 'b3');
    expect(ParsedChord.intervalLabel(5, chordIntervals: {0, 5, 7}), '4');
    expect(ParsedChord.intervalLabel(5, chordIntervals: {0, 4, 5}), '11');
    expect(ParsedChord.intervalLabel(6, chordIntervals: {0, 4, 7, 6}), '#11');
    expect(ParsedChord.intervalLabel(6, chordIntervals: {0, 3, 6}), 'b5');
    expect(ParsedChord.intervalLabel(8, chordIntervals: {0, 4, 7, 8}), 'b13');
    expect(ParsedChord.intervalLabel(8, chordIntervals: {0, 4, 8}), '#5');
    expect(ParsedChord.intervalLabel(9, chordIntervals: {0, 4, 10, 9}), '13');
    expect(ParsedChord.intervalLabel(9, chordIntervals: {0, 3, 6, 9}), 'bb7');
    expect(ParsedChord.intervalLabel(9, chordIntervals: {0, 4, 7, 9}), '6');
    expect(ParsedChord.intervalLabel(10), 'b7');
    expect(ParsedChord.intervalLabel(11), '7');
  });
}
