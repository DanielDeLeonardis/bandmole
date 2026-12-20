import 'dart:convert';
import 'dart:io';

import 'package:bandmole/src/features/lyrics_scroller/data/song_asset_loader.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_inline_markup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('SongFormatter preserves plain lyrics without rich formatting', () {
    const rawText = 'Sample song lyrics text line 1\nLine 2';

    final result = SongFormatter.parse(rawText);

    expect(result.hasRichFormatting, isFalse);
    expect(result.rawText, rawText);
    expect(result.sections, hasLength(1));
    expect(result.sections.single.lines, hasLength(2));
    expect(result.sections.single.lines.first.plainText, 'Sample song lyrics text line 1');
  });

  test('SongFormatter parses ChordPro metadata, sections, and chords', () {
    const rawText = '''
{title: Amazing Grace}
{key: G}
{start_of_verse}
[G]Amazing [C]grace
how [D]sweet the [G]sound

{start_of_chorus}
[D]Praise [G]God
''';

    final result = SongFormatter.parse(rawText);

    expect(result.hasRichFormatting, isTrue);
    expect(result.title, 'Amazing Grace');
    expect(result.key, 'G');
    expect(result.sections, hasLength(2));

    final verse = result.sections.first;
    expect(verse.label, 'Verse');
    expect(verse.lines, hasLength(2));
    expect(verse.lines.first.hasChords, isTrue);
    expect(verse.lines.first.segments.first.chord, 'G');
    expect(verse.lines.first.segments.first.lyric, 'Amazing ');
    expect(verse.lines.first.segments[1].chord, 'C');
    expect(verse.lines.first.segments[1].lyric, 'grace');

    final chorus = result.sections.last;
    expect(chorus.label, 'Chorus');
    expect(chorus.lines.single.segments.first.chord, 'D');
  });

  test('SongFormatter does not render define directives as lyrics', () {
    final result = SongFormatter.parse(
      '{define: Am7 frets 0 0 2 0 1 0}\n{define: D7 base-fret 3 frets x 3 2 3 1 x}\n[C]Hello',
    );
    expect(result.hasRichFormatting, isTrue);
    expect(result.chordDefinitions, hasLength(2));
    expect(result.chordDefinitions.first.name, 'Am7');
    expect(result.chordDefinitions.first.frets, ['0', '0', '2', '0', '1', '0']);
    expect(result.chordDefinitions.last.baseFret, 3);
    expect(result.sections.single.lines.single.plainText, 'Hello');
  });

  test('SongFormatter parses selector-style define directives', () {
    final result = SongFormatter.parse(
      '{define-guitar: Am7 frets 0 0 2 0 1 0 fingers 0 0 2 0 1 0}\n[C]Hello',
    );

    expect(result.chordDefinitions, hasLength(1));
    expect(result.chordDefinitions.single.name, 'Am7');
    expect(result.chordDefinitions.single.fingers, ['0', '0', '2', '0', '1', '0']);
  });

  test('SongFormatter parses bracketed slash chords with hyphenated frets', () {
    final result = SongFormatter.parse(
      '{define: [F#/G#] base-fret 1 frets  4-x-4-3-2-2}\n'
      '{define: C#/G# base-fret 1 frets 4-x-6-6-6-4}\n'
      '{define: D#m/G# base-fret 1 frets 4-x-4-3-4-x}\n'
      '{define: G#m7 base-fret 1 frets 4-6-4-4-4-4}\n[C]Hello',
    );

    expect(result.chordDefinitions, hasLength(4));
    expect(result.chordDefinitions.first.name, 'F#/G#');
    expect(result.chordDefinitions.first.frets, ['4', 'x', '4', '3', '2', '2']);
    expect(result.chordDefinitions[1].name, 'C#/G#');
    expect(result.chordDefinitions[2].name, 'D#m/G#');
    expect(result.chordDefinitions.last.name, 'G#m7');
    expect(result.chordDefinitions.last.frets, ['4', '6', '4', '4', '4', '4']);
    expect(result.sections.single.lines.single.plainText, 'Hello');
  });

  test('SongFormatter copies chord diagrams from earlier definitions', () {
    final result = SongFormatter.parse(
      '{define: Am7 frets 0 0 2 0 1 0 fingers 0 0 2 0 1 0}\n{define: Am7sus4 copy Am7 frets 0 0 2 2 1 0}\n[C]Hello',
    );

    expect(result.chordDefinitions, hasLength(2));
    expect(result.chordDefinitions.last.name, 'Am7sus4');
    expect(result.chordDefinitions.last.frets, ['0', '0', '2', '2', '1', '0']);
    expect(result.chordDefinitions.last.fingers, ['0', '0', '2', '0', '1', '0']);
  });

  test('SongFormatter uses a labeled section in the preview', () {
    final result = SongFormatter.parse(
      '{sov: label="Verse 1"}\n[C]Hello\n{eov}',
    );
    expect(result.sections.single.label, 'Verse 1');
  });

  test('SongFormatter.transposeChord preserves suffixes and slash chords', () {
    expect(SongFormatter.transposeChord('Bbmaj7/F', 2), 'Cmaj7/G');
    expect(SongFormatter.transposeChord('Gm7', -2), 'Fm7');
    expect(SongFormatter.transposeChord('N.C.', 2), 'N.C.');
  });

  test('SongFormatter parses supported metadata, section aliases, and comments', () {
    const rawText = '''
{subtitle: Live version}
{artist: The Band}
{capo: 3}
{soc}
[C]Chorus
{eoc}
{sov}
Verse
{eov}
{start_of_bridge}
Bridge
{end_of_bridge}
{start_of_intro}
Intro
{end_of_intro}
{start_of_outro}
Outro
{end_of_outro}
{start_of_tab}
Tab
{end_of_tab}
{comment: Repeat the chorus}
''';

    final result = SongFormatter.parse(rawText);

    expect(result.subtitle, 'Live version');
    expect(result.artist, 'The Band');
    expect(result.capo, 3);
    expect(result.sections.map((section) => section.type), [
      SongSectionType.chorus,
      SongSectionType.verse,
      SongSectionType.bridge,
      SongSectionType.intro,
      SongSectionType.outro,
      SongSectionType.tab,
      SongSectionType.freeform,
    ]);
    expect(result.sections.last.lines.single.plainText, 'Repeat the chorus');
  });

  test('SongFormatter handles invalid capo and empty or malformed chord tokens', () {
    final invalidCapo = SongFormatter.parse('{capo:unknown}\nLyrics');
    expect(invalidCapo.capo, isNull);

    final empty = SongFormatter.parse('{title: No lyrics}');
    expect(empty.sections.single.type, SongSectionType.freeform);
    expect(empty.sections.single.lines, isEmpty);

    final malformedChord = SongFormatter.parse('[]plain [C]lyric[]tail');
    expect(
      malformedChord.sections.single.lines.single.plainText,
      '[]plain lyric[]tail',
    );
    final emptyChordTokens = SongFormatter.parse('[]plain');
    expect(emptyChordTokens.sections.single.lines.single.plainText, '[]plain');
    expect(
      SongFormatter.transposeChord('C/H', 2),
      'D',
    );
    expect(SongFormatter.transposeChord('Hmaj7', 2), 'Hmaj7');
  });

  test('SongFormatter supports all Release 3 metadata, styling, chorus recall, transpose, diagrams, and inline chords', () {
    const rawText = '''
# ChordPro comment
{t: Anthem}
{st: Acoustic}
{subtitle: Live}
{artist: Artist One}
{artist: Artist Two}
{composer: Comp A}
{composer: Comp B}
{lyricist: Lyr A}
{arranger: Arr A}
{album: Greatest Hits}
{year: 2026}
{duration: 3:45}
{tempo: 120}
{time: 4/4}
{key: G}
{transpose: 2}
{diagrams: bottom}
{titlefont: Serif}
{titlesize: 32}
{titlecolour: #ff0000}
{chordfont: Courier}
{chordsize: 110%}
{chordcolour: blue}
{define: Am base-fret 1 frets -1 0 2 2 1 0}
{define: Ckeys keys 0 4 7}
{start_of_verse: label='Verse 1'}
[G]Line one

[C]Line two after blank
{end_of_verse}
{soc}
[D]Chorus line
{eoc}
{chorus: Chorus Again}
{chord: Am}
{c: Plain note}
{ci: Italic note}
{cb: Boxed note}
[C][G][Am]
''';

    final result = SongFormatter.parse(rawText);

    expect(result.title, 'Anthem');
    expect(result.subtitles, ['Acoustic', 'Live']);
    expect(result.artists, ['Artist One', 'Artist Two']);
    expect(result.composers, ['Comp A', 'Comp B']);
    expect(result.lyricists, ['Lyr A']);
    expect(result.arrangers, ['Arr A']);
    expect(result.album, 'Greatest Hits');
    expect(result.year, '2026');
    expect(result.duration, '3:45');
    expect(result.tempo, '120');
    expect(result.time, '4/4');
    expect(result.key, 'A');
    expect(result.diagramsPlacement, SongDiagramsPlacement.bottom);
    expect(result.titleFont, 'Serif');
    expect(result.titleSize?.resolve(28), 32);
    expect(result.titleColourArgb, 0xFFFF0000);
    expect(result.chordFont, 'Courier');
    expect(result.chordSize?.resolve(20), 22);
    expect(result.chordColourArgb, 0xFF1565C0);

    expect(result.chordDefinitions.first.name, 'Bm');
    expect(result.chordDefinitions.first.frets, ['x', '2', '4', '4', '3', '2']);
    expect(result.chordDefinitions.last.name, 'Dkeys');
    expect(result.chordDefinitions.last.keys, [2, 6, 9]);

    final untransposedMute = SongFormatter.parse(
      '{define: Am base-fret 1 frets -1 0 2 2 1 0}\n[Am]Hi',
    );
    expect(
      untransposedMute.chordDefinitions.single.frets,
      ['-1', '0', '2', '2', '1', '0'],
    );

    final verse = result.sections.first;
    expect(verse.type, SongSectionType.verse);
    expect(verse.label, 'Verse 1');
    expect(verse.lines, hasLength(3));
    expect(verse.lines.first.segments.first.chord, 'A');

    final recalledChorus = result.sections[2];
    expect(recalledChorus.type, SongSectionType.chorus);
    expect(recalledChorus.label, 'Chorus Again');
    expect(recalledChorus.lines.single.plainText, 'Chorus line');

    final tail = result.sections.last;
    expect(tail.lines[0].inlineChord?.name, 'Bm');
    expect(tail.lines[1].style, SongLineStyle.comment);
    expect(tail.lines[2].style, SongLineStyle.commentItalic);
    expect(tail.lines[3].style, SongLineStyle.commentBox);
    expect(tail.lines[4].isBlank, isFalse);
    expect(tail.lines[4].hasChords, isTrue);
  });

  test('SongFormatter strips hash comments in chord-only ChordPro files and handles meta/diagrams off', () {
    final result = SongFormatter.parse('# hidden comment\n[C]Hello');
    expect(result.sections.single.lines, hasLength(1));
    expect(result.sections.single.lines.single.plainText, 'Hello');

    final metaResult = SongFormatter.parse(
      '{meta: artist Meta Band}\n{diagrams: off}\n{chorus}\n{sog}\n| C | G |\n{eog}',
    );
    expect(metaResult.artist, 'Meta Band');
    expect(metaResult.diagramsPlacement, SongDiagramsPlacement.none);
    expect(metaResult.sections.first.type, SongSectionType.chorus);
    expect(metaResult.sections.last.label, 'Grid');
    expect(metaResult.sections.last.isDefaultLabel, isTrue);
  });

  test('SongFormatter interpolates %{meta}, transposes inline chords, and scopes mid-song chord styles', () {
    const rawText = '''
{title: Amazing Grace}
{artist: Traditional}
{key: G}
{transpose: 2}
{subtitle: Performed by %{artist} in %{key}}
{define: G frets 3 2 0 0 0 3}
{chord: G}
{c: Song: %{title}}
{chordcolour: red}
[G]Red chord line
{chordcolour}
[C]Reset chord line
''';

    final result = SongFormatter.parse(rawText);
    expect(result.subtitle, 'Performed by Traditional in A');
    final section = result.sections.single;
    expect(section.lines[0].inlineChord?.label, 'A');
    expect(section.lines[1].plainText, 'Song: Amazing Grace');
    expect(section.lines[2].chordColourArgb, 0xFFD32F2F);
    expect(section.lines[3].chordColourArgb, isNull);
  });

  test('SongFormatter filters instrument-profile conditional directives', () {
    const rawText = '''
{define-guitar: C base-fret 1 frets x 3 2 0 1 0}
{define-ukulele: C base-fret 1 frets 0 0 0 3}
{define-uke: G base-fret 1 frets 0 2 3 2}
{define-bass: E base-fret 1 frets 0 2 2 1}
{define-guitar!: Am base-fret 1 frets 2 0 0 0}
{define-!ukulele: D base-fret 1 frets x x 0 2 3 2}
[C]Hello
''';

    final guitar = SongFormatter.parse(rawText, activeInstrument: 'guitar');
    expect(guitar.chordDefinitions.map((d) => d.name), containsAll(['C', 'D']));
    expect(guitar.chordDefinitions.map((d) => d.name), isNot(contains('Am')));
    expect(
      guitar.chordDefinitions.firstWhere((d) => d.name == 'C').frets.length,
      6,
    );

    final ukulele = SongFormatter.parse(rawText, activeInstrument: 'ukulele');
    expect(
      ukulele.chordDefinitions.map((d) => d.name),
      containsAll(['C', 'G', 'Am']),
    );
    expect(ukulele.chordDefinitions.map((d) => d.name), isNot(contains('D')));
    expect(
      ukulele.chordDefinitions.firstWhere((d) => d.name == 'C').frets.length,
      4,
    );

    final bass = SongFormatter.parse(rawText, activeInstrument: 'bass');
    expect(bass.chordDefinitions.map((d) => d.name), containsAll(['E', 'Am', 'D']));
  });

  test('SongFormatter handles keyboard/unknown selectors, diagram placement, textsize/color specs, define options, and blank brackets', () {
    const raw = '''
{diagrams: top}
{textsize:}
{textsize: 0%}
{textsize: abc%}
{textsize: -4pt}
{textcolour: #80FF0000}
{comment-keyboard: Keys cue}
{comment-guitar: Guitar cue}
{comment-banjo: Banjo cue}
{define:}
{define: C base-fret 1 frets x 3 2 0 1 0}
{define: C2 copyall C display "C major" diagram off format foo}
{start_of_verse}
[   ]
[C]Hello [   ]world
{end_of_verse}
''';

    final piano = SongFormatter.parse(raw, activeInstrument: 'piano');
    expect(piano.diagramsPlacement, SongDiagramsPlacement.top);
    expect(
      piano.sections.expand((s) => s.lines).any((l) => l.plainText == 'Keys cue'),
      isTrue,
    );
    expect(
      piano.sections.expand((s) => s.lines).any((l) => l.plainText == 'Guitar cue'),
      isFalse,
    );
    expect(piano.chordDefinitions.any((d) => d.name == 'C2'), isTrue);

    final banjo = SongFormatter.parse(raw, activeInstrument: 'banjo');
    expect(
      banjo.sections.expand((s) => s.lines).any((l) => l.plainText == 'Banjo cue'),
      isTrue,
    );
    expect(
      banjo.sections.expand((s) => s.lines).any((l) => l.plainText == 'Keys cue'),
      isFalse,
    );

    // Custom instrument profile 'kazoo' excludes keyboard/guitar/banjo-only cues (TD-12).
    final customInst = SongFormatter.parse(raw, activeInstrument: 'kazoo');
    expect(
      customInst.sections
          .expand((s) => s.lines)
          .any((l) => l.plainText == 'Keys cue'),
      isFalse,
    );
    expect(customInst.chordDefinitions.any((d) => d.name == 'C2'), isTrue);

    // Without any active instrument profile, conditional directives are shown.
    final noProfile = SongFormatter.parse(raw);
    expect(
      noProfile.sections
          .expand((s) => s.lines)
          .any((l) => l.plainText == 'Keys cue'),
      isTrue,
    );

    final verseLines = piano.sections
        .firstWhere((s) => s.type == SongSectionType.verse)
        .lines;
    expect(verseLines.any((l) => l.plainText.contains('Hello')), isTrue);
  });

  test('SongFormatter transposes {define} and {chord} diagrams for fretted, barre, keyboard, and resolved charts', () {
    const raw = '''
{define: G base-fret 1 frets 3 2 0 0 0 3 fingers 2 1 0 0 0 3}
{define: Abarre base-fret 5 frets 1 3 3 2 1 1 fingers 1 3 4 2 1 1}
{define: Ckeys keys 0 4 7}
{define: Muted base-fret 1 frets x x x x}
{chord: G}
[G]Hello
''';

    // 1. UI transpose +2 shifts names, frets, baseFret, and keyboard keys (clearing open-string fingers).
    final up2 = SongFormatter.parse(raw, transposeSemitones: 2);
    final defA = up2.chordDefinitions[0];
    expect(defA.name, 'A');
    expect(defA.baseFret, 2);
    expect(defA.frets, ['4', '3', '1', '1', '1', '4']);
    expect(defA.fingers, isEmpty);

    final defBarreUp = up2.chordDefinitions[1];
    expect(defBarreUp.name, 'Bbarre');
    expect(defBarreUp.baseFret, 7);
    expect(defBarreUp.frets, ['1', '3', '3', '2', '1', '1']);
    expect(defBarreUp.fingers, ['1', '3', '4', '2', '1', '1']);

    final defKeysUp = up2.chordDefinitions[2];
    expect(defKeysUp.name, 'Dkeys');
    expect(defKeysUp.keys, [2, 6, 9]);

    final defMuted = up2.chordDefinitions[3];
    expect(defMuted.frets, ['x', 'x', 'x', 'x']);

    // Inline {chord: G} also shifts frets, not just label.
    final inlineA = up2.sections.single.lines.first.inlineChord!;
    expect(inlineA.name, 'A');
    expect(inlineA.baseFret, 2);
    expect(inlineA.frets, ['4', '3', '1', '1', '1', '4']);

    // 2. Transpose -2 shifts movable 5th-fret barre directly down to 3rd fret, wraps open G cleanly, and shifts keys down.
    final down2 = SongFormatter.parse(raw, transposeSemitones: -2);
    expect(down2.chordDefinitions[0].name, 'F');
    expect(down2.chordDefinitions[0].baseFret, 10);
    expect(down2.chordDefinitions[1].name, 'Gbarre');
    expect(down2.chordDefinitions[1].baseFret, 3);
    expect(down2.chordDefinitions[1].fingers, ['1', '3', '4', '2', '1', '1']);

    final down1 = SongFormatter.parse('{define: C keys 0 4 7}\n[C]Hi', transposeSemitones: -1);
    expect(down1.chordDefinitions.single.name, 'B');
    expect(down1.chordDefinitions.single.keys, [11, 15, 18]);

    // 3. Header {define} before {transpose: 2} is also transposed.
    final defineBeforeTranspose = SongFormatter.parse(
      '{define: C base-fret 1 frets x 3 2 0 1 0 display "C"}\n{transpose: 2}\n[C]Hi',
    );
    expect(defineBeforeTranspose.chordDefinitions.single.name, 'D');
    expect(defineBeforeTranspose.chordDefinitions.single.label, 'D');

    // 4. Custom resolver overrides chromatic shift with musically playable voicing.
    final resolved = SongFormatter.parse(
      '{define: G base-fret 1 frets 3 2 0 0 0 3}\n[G]Hi',
      transposeSemitones: 2,
      resolveTransposedChordDefinition: (name, original) => SongChordDefinition(
        name: name,
        baseFret: 1,
        frets: const ['x', '0', '2', '2', '2', '0'],
        fingers: const ['0', '0', '1', '2', '3', '0'],
        diagramEnabled: true,
      ),
    );
    expect(resolved.chordDefinitions.single.name, 'A');
    expect(resolved.chordDefinitions.single.baseFret, 1);
    expect(resolved.chordDefinitions.single.frets, ['x', '0', '2', '2', '2', '0']);
    expect(resolved.chordDefinitions.single.fingers, ['0', '0', '1', '2', '3', '0']);
  });

  test('SongFormatter supports full ChordPro 6.101 directives, conditional %{key|t|f}, delegated blocks, and safe {image}', () {
    const raw = '''
{title: Phase 2 Song}
{sorttitle: Song, Phase 2}
{artist: Band}
{sortartist: Band, The}
{copyright: 2026 BandMole}
{tag: acoustic}
{meta: mood upbeat}
{key: G}
{columns: 2}
{pagetype: a4}
{titles: center}
{diagrams: right}
{textfont: Sans}
{textsize: 110%}
{textcolour: #336699}
{tabfont: Monospace}
{tabsize: 90%}
{tabcolour: green}
{gridfont: Monospace}
{gridsize: 95%}
{gridcolour: blue}
{footerfont: Serif}
{footersize: 80%}
{footercolour: gray}
{comment: Key %{key|in %{.}|unknown} | Missing %{album|has album|no album} | Mood %{mood|%{.}}}
{highlight: Watch the tempo!}
{image: src="diagrams/bridge.png"}
{image: src="../escape.png"}
{image: src="http://example.com/evil.png"}
{image: src="/abs/path.png"}
{image: src="diagrams/script.exe"}
{new_page}
{column_break}
{sop: Guitar Solo}
[G]Solo line
{eop}
{start_of_textblock}
Spoken intro text
{end_of_textblock}
{start_of_abc}
X:1
# preserved inside abc
K:G
G2 A2 |
{end_of_abc}
{start_of_ly}
\\relative c' { c4 d e f }
{end_of_ly}
{start_of_svg}
<svg viewBox="0 0 100 40"><rect x="2" y="2" width="40" height="20" fill="#1565c0" stroke="black"/><circle cx="70" cy="20" r="10" fill="red" stroke="white"/><line x1="0" y1="35" x2="100" y2="35" stroke="gray"/></svg>
{end_of_svg}
{new_song}
{title: Encore}
[C]Second song
''';
    final parsed = SongFormatter.parse(raw);
    expect(parsed.sortTitle, 'Song, Phase 2');
    expect(parsed.sortArtist, 'Band, The');
    expect(parsed.copyright, '2026 BandMole');
    expect(parsed.tags, ['acoustic']);
    expect(parsed.columns, 2);
    expect(parsed.pageType, 'a4');
    expect(parsed.titlesAlignment, 'center');
    expect(parsed.diagramsPlacement, SongDiagramsPlacement.right);
    expect(parsed.textFont, 'Sans');
    expect(parsed.textSize?.value, 110);
    expect(parsed.textColourArgb, 0xFF336699);
    expect(parsed.tabFont, 'Monospace');
    expect(parsed.tabColourArgb, isNotNull);
    expect(parsed.gridFont, 'Monospace');
    expect(parsed.gridColourArgb, isNotNull);
    expect(parsed.footerFont, 'Serif');
    expect(parsed.footerColourArgb, isNotNull);

    final allLines = parsed.sections.expand((s) => s.lines).toList();
    expect(
      allLines.any(
        (l) => l.plainText == 'Key in G | Missing no album | Mood upbeat',
      ),
      isTrue,
    );
    expect(allLines.any((l) => l.style == SongLineStyle.highlight), isTrue);
    expect(allLines.any((l) => l.style == SongLineStyle.pageBreak), isTrue);
    expect(allLines.any((l) => l.style == SongLineStyle.columnBreak), isTrue);

    final images = allLines
        .where((l) => l.style == SongLineStyle.image)
        .map((l) => l.imagePath)
        .toList();
    expect(images, ['diagrams/bridge.png']);

    expect(parsed.sections.any((s) => s.type == SongSectionType.part), isTrue);
    expect(
      parsed.sections.any((s) => s.type == SongSectionType.textblock),
      isTrue,
    );
    final abc = parsed.sections.firstWhere((s) => s.type == SongSectionType.abc);
    expect(abc.lines.map((l) => l.plainText), contains('# preserved inside abc'));
    expect(
      parsed.sections.any((s) => s.type == SongSectionType.lilypond),
      isTrue,
    );
    expect(parsed.sections.any((s) => s.type == SongSectionType.svg), isTrue);
  });

  test('SongFormatter isolates multi-song {new_song} metadata/chorus, parses image attrs, distinct grid/tab, and generic selectors', () {
    const raw = '''
{new_song}
{title: First Song}
{key: G}
{start_of_chorus}
[G]First chorus line
{end_of_chorus}
{start_of_grid: Intro Grid}
| G . C . |
{end_of_grid}
{start_of_abc}
{new_song}
X:1
{end_of_abc}
{image: src="diagrams/riff.png" width="240px" scale="150%" align="center"}
{image: src="diagrams/outro.svg" scale="0.75" align="right"}
{comment-guitar: Acoustic strumming}
{comment-vocal: Sing harmony}
{comment-vocal!: Instrumental break}
{new_song}
{title: Encore}
{key: D}
{chorus}
[D]Second song line
''';
    final parsed = SongFormatter.parse(raw, activeInstrument: 'guitar');
    expect(parsed.songs, hasLength(2));
    expect(parsed.title, 'First Song');
    expect(parsed.songs[0].title, 'First Song');
    expect(parsed.songs[0].key, 'G');
    expect(parsed.songs[1].title, 'Encore');
    expect(parsed.songs[1].key, 'D');
    // Song 2's {chorus} must NOT leak Song 1's chorus lines.
    final song2Text = parsed.songs[1].sections
        .expand((s) => s.lines)
        .map((l) => l.plainText)
        .join('\n');
    expect(song2Text, isNot(contains('First chorus line')));

    // Distinct grid section type even with custom label.
    final grid = parsed.songs[0].sections.firstWhere(
      (s) => s.label == 'Intro Grid',
    );
    expect(grid.type, SongSectionType.grid);

    // Image spec attributes parsed accurately.
    final imageLines = parsed.songs[0].sections
        .expand((s) => s.lines)
        .where((l) => l.style == SongLineStyle.image)
        .toList();
    expect(imageLines, hasLength(2));
    expect(imageLines[0].imageSpec?.width, 240.0);
    expect(imageLines[0].imageSpec?.scale, 1.5);
    expect(imageLines[0].imageSpec?.alignment, SongImageAlignment.center);
    expect(imageLines[1].imageSpec?.scale, 0.75);
    expect(imageLines[1].imageSpec?.alignment, SongImageAlignment.right);

    // Generic conditional selectors: with activeInstrument='guitar', -guitar and -vocal! match, -vocal is excluded.
    final song1Comments = parsed.songs[0].sections
        .expand((s) => s.lines)
        .where((l) => l.style == SongLineStyle.comment)
        .map((l) => l.plainText)
        .toList();
    expect(song1Comments, contains('Acoustic strumming'));
    expect(song1Comments, contains('Instrumental break'));
    expect(song1Comments, isNot(contains('Sing harmony')));

    // With activeSelectors={'vocal'}, -vocal matches and -vocal! is excluded.
    final vocalParsed = SongFormatter.parse(
      raw,
      activeInstrument: 'guitar',
      activeSelectors: const <String>{'vocal'},
    );
    final vocalComments = vocalParsed.songs[0].sections
        .expand((s) => s.lines)
        .where((l) => l.style == SongLineStyle.comment)
        .map((l) => l.plainText)
        .toList();
    expect(vocalComments, contains('Sing harmony'));
    expect(vocalComments, isNot(contains('Instrumental break')));
  });

  test('SongInlineMarkupParser decodes XML entities and unwinds mismatched tags; SimpleSvgParser handles viewBox offset and mixed unsupported tags', () {
    final entityRuns = SongInlineMarkupParser.parse(
      'Rock &amp; <b>Roll &lt;1&gt; &quot;live&quot; &apos;now&#39;</b>',
    );
    expect(
      entityRuns.map((r) => r.text).join(),
      'Rock & Roll <1> "live" \'now\'',
    );

    final mismatched = SongInlineMarkupParser.parse('<b><i>hi</b>plain');
    expect(mismatched.last.text, 'plain');
    expect(mismatched.last.bold, isFalse);
    expect(mismatched.last.italic, isFalse);

    final offsetSvg = SimpleSvgParser.tryParse(
      '<svg width="120" height="60" viewBox="10 20 60 30"><rect x="10" y="20" width="20" height="10" fill="red"/></svg>',
    );
    expect(offsetSvg, isNotNull);
    expect(offsetSvg!.viewBoxMinX, 10);
    expect(offsetSvg.viewBoxMinY, 20);
    expect(offsetSvg.viewBoxWidth, 60);
    expect(offsetSvg.viewBoxHeight, 30);

    // Mixed supported <rect> + unsupported <path> must return null so renderer falls back to monospace.
    final mixedSvg = SimpleSvgParser.tryParse(
      '<svg width="100" height="50"><rect x="0" y="0" width="10" height="10" fill="red"/><path d="M0 0 L10 10"/></svg>',
    );
    expect(mixedSvg, isNull);
  });

  test('loadSongAssetBytes loads safe files inside root and rejects traversal, missing, or SAF paths', () async {
    final tempDir = await Directory.systemTemp.createTemp('bandmole_asset_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });
    final diagrams = Directory('${tempDir.path}${Platform.pathSeparator}diagrams')
      ..createSync();
    final asset = File('${diagrams.path}${Platform.pathSeparator}shape.svg')
      ..writeAsBytesSync(utf8.encode('<svg width="40" height="20"></svg>'));

    final loaded = await loadSongAssetBytes(
      rootDirectory: tempDir.path,
      relativePath: 'diagrams/shape.svg',
    );
    expect(loaded, isNotNull);
    expect(utf8.decode(loaded!), contains('<svg'));

    expect(
      await loadSongAssetBytes(
        rootDirectory: tempDir.path,
        relativePath: '../escape.svg',
      ),
      isNull,
    );
    expect(
      await loadSongAssetBytes(
        rootDirectory: tempDir.path,
        relativePath: 'diagrams/missing.png',
      ),
      isNull,
    );
    expect(
      await loadSongAssetBytes(
        rootDirectory: 'content://tree/abc',
        relativePath: 'diagrams/shape.svg',
      ),
      isNull,
    );
    expect(
      await loadSongAssetBytes(
        rootDirectory: ' ',
        relativePath: 'diagrams/shape.svg',
      ),
      isNull,
    );
    expect(asset.existsSync(), isTrue);
  });
}
