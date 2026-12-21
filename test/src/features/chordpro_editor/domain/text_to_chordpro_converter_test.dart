import 'package:bandmole/src/features/chordpro_editor/domain/text_to_chordpro_converter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TextToChordProConverter', () {
    test('converts header metadata lines and stops before song body', () {
      const source = '''
Title: Amazing Grace
Subtitle: Acoustic Arrangement
By: John Newton
Music: Traditional
Words: John Newton
Album: Hymns Live
Year: 2026
Key: G
Capo: 2nd fret
BPM: 96 bpm
Time Signature: 3/4
Tuning: Drop D

# Comment in preamble is preserved
{comment: Existing directive}

Verse 1:
G       C
Title: Not a metadata header anymore
''';
      final result = TextToChordProConverter.convert(source);
      final text = result.document.text;

      expect(result.metadataHeadersConverted, [
        'Title',
        'Subtitle',
        'Artist',
        'Composer',
        'Lyricist',
        'Album',
        'Year',
        'Key',
        'Capo',
        'Tempo',
        'Time',
        'Tuning',
      ]);
      expect(text, contains('{title: Amazing Grace}'));
      expect(text, contains('{subtitle: Acoustic Arrangement}'));
      expect(text, contains('{artist: John Newton}'));
      expect(text, contains('{composer: Traditional}'));
      expect(text, contains('{lyricist: John Newton}'));
      expect(text, contains('{album: Hymns Live}'));
      expect(text, contains('{year: 2026}'));
      expect(text, contains('{key: G}'));
      expect(text, contains('{capo: 2}'));
      expect(text, contains('{tempo: 96}'));
      expect(text, contains('{time: 3/4}'));
      expect(text, contains('{meta: tuning Drop D}'));
      expect(text, contains('# Comment in preamble is preserved'));
      expect(text, contains('{comment: Existing directive}'));
      // Body line starting with "Title:" must NOT be converted to {title: ...}.
      expect(text, contains('[G]Title: N[C]ot a metadata header anymore'));
    });

    test('converts plain-text chord definitions with accurate base-fret normalization', () {
      const source = '''
G: 320003
Am = x02210
Fmaj7 (xx3210)
D/F#: 200232
C  x32010
B: x24442
A: 577655
Dm7: x 5 7 5 6 5
E7: 0-2-0-1-0-0
C: 0003
G: 320003   D: xx0232
''';
      final result = TextToChordProConverter.convert(source);
      final lines = result.document.lines;

      expect(result.chordDefinitionsConverted, [
        'G',
        'Am',
        'Fmaj7',
        'D/F#',
        'C',
        'B',
        'A',
        'Dm7',
        'E7',
        'C',
        'G',
        'D',
      ]);
      expect(lines, contains('{define: G base-fret 1 frets 3 2 0 0 0 3}'));
      expect(lines, contains('{define: Am base-fret 1 frets x 0 2 2 1 0}'));
      expect(lines, contains('{define: Fmaj7 base-fret 1 frets x x 3 2 1 0}'));
      expect(lines, contains('{define: D/F# base-fret 1 frets 2 0 0 2 3 2}'));
      expect(lines, contains('{define: C base-fret 1 frets x 3 2 0 1 0}'));
      // High-fret movable voicings normalize base-fret and relative frets.
      expect(lines, contains('{define: B base-fret 2 frets x 1 3 3 3 1}'));
      expect(lines, contains('{define: A base-fret 5 frets 1 3 3 2 1 1}'));
      expect(lines, contains('{define: Dm7 base-fret 5 frets x 1 3 1 2 1}'));
      expect(lines, contains('{define: E7 base-fret 1 frets 0 2 0 1 0 0}'));
      // 4-string ukulele voicing.
      expect(lines, contains('{define: C base-fret 1 frets 0 0 0 3}'));
      expect(lines, contains('{define: D base-fret 1 frets x x 0 2 3 2}'));
    });

    test('wraps Intro, Verse, Pre-Chorus, Chorus, Chorus Recall, Bridge, Solo/Break, and Outro cleanly', () {
      const source = '''
[Intro]
| G | D | Em | C |

[Verse 1]
G          D
First line here

Pre-Chorus:
Em         C
Building up now

(Chorus)
G          C
Sing it loud

Middle 8:
Am         D
Bridge over troubled water

[Guitar Solo]
| G | D | Em | C | x2

(Chorus)

[Chorus x2]

Instrumental Break:
Em   D   C

Outro:
G          D
Fade away now


''';
      final result = TextToChordProConverter.convert(source);
      final text = result.document.text;

      expect(result.sectionsWrapped, [
        'Intro',
        'Verse 1',
        'Pre-Chorus',
        'Chorus',
        'Middle 8',
        'Guitar Solo',
        'Chorus',
        'Chorus x2',
        'Instrumental Break',
        'Outro',
      ]);
      expect(text, contains('{start_of_intro}\n[G]  [D]  [Em]  [C]\n{end_of_intro}'));
      expect(text, contains('{start_of_verse: Verse 1}\n[G]First line [D]here\n{end_of_verse}'));
      expect(text, contains('{start_of_part: Pre-Chorus}\n[Em]Building up[C] now\n{end_of_part}'));
      expect(text, contains('{start_of_chorus: Chorus}\n[G]Sing it lou[C]d\n{end_of_chorus}'));
      // Lyric line starting with "Bridge over troubled water" stays a lyric, not a section header!
      expect(
        text,
        contains('{start_of_bridge: Middle 8}\n[Am]Bridge over[D] troubled water\n{end_of_bridge}'),
      );
      expect(
        text,
        contains('{start_of_part: Guitar Solo}\n[G]  [D]  [Em]  [C]  x2\n{end_of_part}'),
      );
      // Subsequent body-less (Chorus) and [Chorus x2] emit recall directives.
      expect(text, contains('\n{chorus}\n'));
      expect(text, contains('\n{chorus: Chorus x2}\n'));
      expect(
        text,
        contains('{start_of_part: Instrumental Break}\n[Em] [D] [C]\n{end_of_part}'),
      );
      expect(
        text,
        contains('{start_of_outro}\n[G]Fade away n[D]ow\n{end_of_outro}\n\n'),
      );
    });

    test('wraps 6-string and 4-string ASCII tablature blocks verbatim without corrupting lines', () {
      const source = '''
[Intro]
e|---0---2---3---|
B|---1---3---0---|
G|---0---2---0---|
D|---2---0---0---|
A|---3-------2---|
E|-----------3---|

[Ukulele Riff]
A|--0--2h3--5--|
E|--0--0----3--|
C|--0--2----4--|
G|--0--0----0--|
''';
      final result = TextToChordProConverter.convert(source);
      final text = result.document.text;

      expect(result.tablatureBlocksWrapped, 2);
      expect(text, contains('{start_of_tab: Intro}\ne|---0---2---3---|'));
      expect(text, contains('E|-----------3---|\n{end_of_tab}'));
      expect(text, contains('{start_of_tab}\nA|--0--2h3--5--|'));
      expect(text, contains('G|--0--0----0--|\n{end_of_tab}'));
      // Empty {start_of_intro} should be merged into {start_of_tab: Intro}, not left empty.
      expect(text, isNot(contains('{start_of_intro}\n{end_of_intro}')));
      // Must NOT inject chord brackets inside tab lines.
      expect(text, isNot(contains('[A]|--')));
      expect(text, isNot(contains('[E]|--')));
    });

    test('wraps structured chord grid blocks in {start_of_grid} and preserves CRLF line endings', () {
      const source =
          '| G . D . | Em . C . |\r\n| G . D . | C . . . |\r\n';
      final result = TextToChordProConverter.convert(source);

      expect(result.gridBlocksWrapped, 1);
      expect(
        result.document.text,
        '{start_of_grid}\r\n| G . D . | Em . C . |\r\n| G . D . | C . . . |\r\n{end_of_grid}\r\n',
      );
    });

    test('respects selective TextToChordProOptions toggles and flags ambiguous lines', () {
      const source = '''
Title: Test Song
G: 320003
[Verse 1]
e|---0---|
B|---1---|
G|---0---|
D|---2---|
G     C
Hello world
A lonely road
''';
      final allOff = TextToChordProConverter.convert(
        source,
        options: const TextToChordProOptions(
          convertMetadataHeaders: false,
          convertChordDefinitions: false,
          wrapSections: false,
          wrapTablature: false,
          convertChords: false,
        ),
      );
      expect(allOff.document.text, source);
      expect(allOff.hasAnyDetectedChanges, isFalse);

      final onlyMetaAndDefs = TextToChordProConverter.convert(
        source,
        options: const TextToChordProOptions(
          convertMetadataHeaders: true,
          convertChordDefinitions: true,
          wrapSections: false,
          wrapTablature: false,
          convertChords: false,
        ),
      );
      expect(onlyMetaAndDefs.document.text, contains('{title: Test Song}'));
      expect(
        onlyMetaAndDefs.document.text,
        contains('{define: G base-fret 1 frets 3 2 0 0 0 3}'),
      );
      expect(onlyMetaAndDefs.document.text, isNot(contains('{start_of_verse')));
      expect(onlyMetaAndDefs.document.text, isNot(contains('{start_of_tab}')));
      expect(onlyMetaAndDefs.document.text, isNot(contains('[G]Hello')));

      final allOn = TextToChordProConverter.convert(source);
      expect(allOn.hasAnyDetectedChanges, isTrue);
      expect(allOn.ambiguousLines, [10]);
      expect(allOn.document.text, contains('A lonely road'));
    });

    test('supports standalone unbracketed section headings and custom Coda/Intro labels', () {
      const source = '''
Intro 1
G   D

Verse
C   G
Hello there

Coda
G   C
Ending line
''';
      final result = TextToChordProConverter.convert(source);
      expect(result.document.text, contains('{start_of_intro: Intro 1}'));
      expect(result.document.text, contains('{start_of_verse: Verse}'));
      expect(result.document.text, contains('{start_of_outro: Coda}'));
    });

    test('recognizes real-world Intro:, Bridge:, inline progressions, qualifiers, BOM, banners, and blank-line chorus bodies', () {
      const source =
          '\uFEFFIntro: G - D - Em - C\n'
          '\n'
          'INTRO (acoustic):\n'
          'G   D\n'
          '\n'
          'Bridge: Am / F / C / G (x2)\n'
          '\n'
          '--- Chorus ---\n'
          '\n'
          'G     C\n'
          'Sing loud\n'
          '\n'
          '[Bridge - Softly]:\n'
          'Dm    G\n'
          'Quiet line\n'
          '\n'
          'Guitar Break: | Em | D | C | G |\n'
          '\n'
          'Chorus:\n'
          '\n'
          'G     C\n'
          'Second chorus with blank line above\n'
          '\n'
          '*** Outro ***\n'
          'G -> D -> G\n';

      final result = TextToChordProConverter.convert(source);
      final text = result.document.text;

      expect(
        text,
        contains('{start_of_intro}\n[G]  [D]  [Em]  [C]\n{end_of_intro}'),
      );
      expect(
        text,
        contains('{start_of_intro: INTRO (acoustic)}\n[G] [D]\n{end_of_intro}'),
      );
      expect(
        text,
        contains(
          '{start_of_bridge: Bridge}\n[Am]  [F]  [C]  [G]  (x2)\n{end_of_bridge}',
        ),
      );
      expect(
        text,
        contains('{start_of_chorus: Chorus}\n\n[G]Sing l[C]oud\n{end_of_chorus}'),
      );
      expect(
        text,
        contains(
          '{start_of_bridge: Bridge - Softly}\n[Dm]Quiet [G]line\n{end_of_bridge}',
        ),
      );
      expect(
        text,
        contains(
          '{start_of_part: Guitar Break}\n[Em]  [D]  [C]  [G]\n{end_of_part}',
        ),
      );
      // Second chorus with a blank line before lyrics must stay a full chorus block, not {chorus} recall.
      expect(
        text,
        contains(
          '{start_of_chorus: Chorus}\n\n[G]Second[C] chorus with blank line above\n{end_of_chorus}',
        ),
      );
      expect(
        text,
        contains('{start_of_outro}\n[G]  [D]  [G]\n{end_of_outro}'),
      );
    });

    test('detects first-line "Title - Artist" header without false-triggering on chord progressions or body lines', () {
      const source = '''
I Feel The Earth Move - Carole King
Key: C
Capo: 2

Intro: Cm7  F7

Verse 1:
Cm7              F7
I feel the earth move under my feet
''';
      final result = TextToChordProConverter.convert(source);
      final text = result.document.text;

      expect(result.metadataHeadersConverted, ['Title', 'Artist', 'Key', 'Capo']);
      expect(text, startsWith('{title: I Feel The Earth Move}\n{artist: Carole King}\n{key: C}\n{capo: 2}\n'));
      expect(text, contains('{start_of_intro}\n[Cm7] [F7]\n{end_of_intro}'));

      // Supports en-dash / em-dash and UTF-8 BOM on line 1.
      final enDash = TextToChordProConverter.convert(
        '\uFEFFHotel California – Eagles\n\n[Intro]\nBm  F#',
      );
      expect(
        enDash.document.text,
        startsWith('{title: Hotel California}\n{artist: Eagles}\n'),
      );

      // Respects convertMetadataHeaders: false option.
      final disabled = TextToChordProConverter.convert(
        source,
        options: const TextToChordProOptions(convertMetadataHeaders: false),
      );
      expect(
        disabled.document.text,
        startsWith('I Feel The Earth Move - Carole King\n'),
      );

      // Chord progression on line 1 is NOT misclassified as Title - Artist.
      final chordLineFirst = TextToChordProConverter.convert('G - D - Em - C\nHello');
      expect(chordLineFirst.metadataHeadersConverted, isEmpty);
      expect(chordLineFirst.document.text, startsWith('[G]  [D]  [Em]  [C]\n'));
    });

    test('fixes TD-15 edge cases: BOM/NBSP indents, Unicode Title-Artist, colon-less Capo/Key, Chords header, spaced-dash headings, inline multi-line grids, tuning rows, and no double-counting', () {
      // 1. Leading BOM and NBSP must not leak into converted bar/separator lines.
      final bomBar = TextToChordProConverter.convert('\uFEFF| G | D | Em | C |');
      expect(bomBar.document.text, '[G]  [D]  [Em]  [C]');
      expect(bomBar.document.text.startsWith('\uFEFF'), isFalse);

      final nbspSep = TextToChordProConverter.convert('\u00A0G - D - Em - C');
      expect(nbspSep.document.text, ' [G]  [D]  [Em]  [C]');
      expect(nbspSep.document.text.contains('\u00A0'), isFalse);

      // 2. Unicode non-Latin Title - Artist works; long prose/punctuation rejected.
      final jp = TextToChordProConverter.convert('さくら - 森山直太朗\n\nG   D');
      expect(jp.document.text, startsWith('{title: さくら}\n{artist: 森山直太朗}\n'));

      final proseLine = TextToChordProConverter.convert(
        'I walked away - and never once looked back again today\nNext line',
      );
      expect(proseLine.metadataHeadersConverted, isEmpty);

      final questionLine = TextToChordProConverter.convert(
        'Why did you leave - where did you go?\nNext line',
      );
      expect(questionLine.metadataHeadersConverted, isEmpty);

      final bracketedFirst = TextToChordProConverter.convert(
        '[A] Something - Else\nNext',
      );
      expect(bracketedFirst.metadataHeadersConverted, isEmpty);

      final numericSide = TextToChordProConverter.convert('1234 - 5678\nNext');
      expect(numericSide.metadataHeadersConverted, isEmpty);

      // 3. Colon-less Capo / Key, Chords Used: header, spaced-dash headings,
      //    inline multi-line grid, and tuning row before tab.
      const complexSheet = '''
I Feel The Earth Move - Carole King
Capo 2nd fret
Key of F♯m

Chords Used:
Cm7: x35343
F7: 131211

Intro - G D Em C

Solo: | G . D . | Em . C . |
| G . D . | C . . . |

[Bridge]
E A D G B E
e|---0---|
B|---1---|
G|---0---|
D|---2---|
A|---3---|
E|-------|

[V1]:
G   C
Hello
''';
      final parsed = TextToChordProConverter.convert(complexSheet);
      final out = parsed.document.text;

      expect(out, contains('{capo: 2}'));
      expect(out, contains('{key: F#m}'));
      expect(out, contains('# Chords Used:'));
      expect(out, contains('{define: Cm7 base-fret 3 frets x 1 3 1 2 1}'));
      expect(out, contains('{start_of_intro}\n[G] [D] [Em] [C]\n{end_of_intro}'));
      expect(
        out,
        contains(
          '{start_of_grid: Solo}\n| G . D . | Em . C . |\n| G . D . | C . . . |\n{end_of_grid}',
        ),
      );
      // Tuning header above tab stays verbatim, not [E] [A] [D] [G] [B] [E].
      expect(out, contains('E A D G B E\n{end_of_bridge}\n{start_of_tab}\n'));
      expect(out, isNot(contains('[E] [A] [D] [G] [B] [E]')));
      expect(out, contains('{start_of_verse: V1}\n[G]Hell[C]o\n{end_of_verse}'));

      // Empty Intro: merged into {start_of_tab: Intro} must NOT double-count in sectionsWrapped.
      const tabUnderIntro = '''
Intro:
e|---0---|
B|---1---|
G|---0---|
D|---2---|
''';
      final merged = TextToChordProConverter.convert(tabUnderIntro);
      expect(merged.tablatureBlocksWrapped, 1);
      expect(merged.sectionsWrapped, isEmpty);
      expect(merged.document.text, contains('{start_of_tab: Intro}'));
    });

    test('covers invalid chord definitions, non-chord bars/grids/separators, and edge guards (TD-17)', () {
      const edgeCases = '''
Foo: 320003
G: xxxxxx
G: 30 0 0 0 0 0
G: 320003   BadChord: 123456
| hello | world |
|   |   |
| G . hello . |
A - Am
Bridge - over troubled water
Chords:
Not a chord definition line
''';
      final result = TextToChordProConverter.convert(edgeCases);
      expect(result.chordDefinitionsConverted, isEmpty);
      expect(result.gridBlocksWrapped, 0);
      expect(result.sectionsWrapped, isEmpty);
      expect(result.document.text, contains('Foo: 320003'));
      expect(result.document.text, contains('| hello | world |'));
      expect(result.document.text, contains('Bridge - over troubled water'));
    });
  });
}
