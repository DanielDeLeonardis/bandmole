import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_directive_catalog.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChordProDirectiveCatalog', () {
    test('catalogues all ChordPro 6.101 categories, aliases, and smart templates', () {
      for (final category in ChordProDirectiveCategory.values) {
        final specs = ChordProDirectiveCatalog.specsForCategory(category);
        expect(specs, isNotEmpty, reason: 'Category $category should not be empty');
      }

      // Spot-check every category and key aliases.
      expect(ChordProDirectiveCatalog.lookup('ns')?.name, 'new_song');
      expect(ChordProDirectiveCatalog.lookup('t')?.name, 'title');
      expect(ChordProDirectiveCatalog.lookup('st')?.name, 'subtitle');
      expect(ChordProDirectiveCatalog.lookup('sop')?.name, 'start_of_part');
      expect(ChordProDirectiveCatalog.lookup('eop')?.name, 'end_of_part');
      expect(ChordProDirectiveCatalog.lookup('cb')?.name, 'comment_box');
      expect(ChordProDirectiveCatalog.lookup('np')?.name, 'new_page');
      expect(ChordProDirectiveCatalog.lookup('npp')?.name, 'new_physical_page');
      expect(ChordProDirectiveCatalog.lookup('colb')?.name, 'column_break');
      expect(ChordProDirectiveCatalog.lookup('col')?.name, 'columns');
      expect(ChordProDirectiveCatalog.lookup('tf')?.name, 'textfont');
      expect(ChordProDirectiveCatalog.lookup('ts')?.name, 'textsize');
      expect(ChordProDirectiveCatalog.lookup('tc')?.name, 'textcolour');
      expect(ChordProDirectiveCatalog.lookup('textcolor')?.name, 'textcolour');
      expect(ChordProDirectiveCatalog.lookup('cf')?.name, 'chordfont');
      expect(ChordProDirectiveCatalog.lookup('x_scroll_speed')?.name, 'scroll_speed');
      expect(ChordProDirectiveCatalog.lookup('start_of_abc')?.category, ChordProDirectiveCategory.delegated);
      expect(ChordProDirectiveCatalog.lookup('start_of_ly')?.category, ChordProDirectiveCategory.delegated);
      expect(ChordProDirectiveCatalog.lookup('start_of_svg')?.category, ChordProDirectiveCategory.delegated);
      expect(ChordProDirectiveCatalog.lookup('start_of_textblock')?.isPaired, isTrue);
      expect(ChordProDirectiveCatalog.isBuiltIn('sorttitle'), isTrue);
      expect(ChordProDirectiveCatalog.isBuiltIn('copyright'), isTrue);
      expect(ChordProDirectiveCatalog.isBuiltIn('pagetype'), isTrue);
      expect(ChordProDirectiveCatalog.isBuiltIn('titles'), isTrue);
      expect(ChordProDirectiveCatalog.isBuiltIn('image'), isTrue);
      expect(ChordProDirectiveCatalog.isBuiltIn('highlight'), isTrue);
      expect(ChordProDirectiveCatalog.isBuiltIn('tabfont'), isTrue);
      expect(ChordProDirectiveCatalog.isBuiltIn('gridcolour'), isTrue);
      expect(ChordProDirectiveCatalog.isBuiltIn('footerfont'), isTrue);
      expect(ChordProDirectiveCatalog.isBuiltIn('x_unknown_custom'), isFalse);

      // Templates: paired, valueless, default value, plain value.
      final verseTpl = ChordProDocument.directiveTemplate('start_of_verse', lineEnding: '\r\n');
      expect(verseTpl.text, '{start_of_verse}\r\n\r\n{end_of_verse}');
      expect(verseTpl.cursorOffset, '{start_of_verse}\r\n'.length);

      final newSongTpl = ChordProDocument.directiveTemplate('new_song');
      expect(newSongTpl.text, '{new_song}');

      final imageTpl = ChordProDocument.directiveTemplate('image');
      expect(imageTpl.text, '{image: src="diagram.png"}');
      expect(imageTpl.cursorOffset, '{image: '.length);

      final customTpl = ChordProDocument.directiveTemplate('x_stage_cue');
      expect(customTpl.text, '{x_stage_cue: }');
      expect(customTpl.cursorOffset, '{x_stage_cue: '.length);

      // Query matching and tooltip formatting.
      final cbSpec = ChordProDirectiveCatalog.lookup('comment_box')!;
      expect(cbSpec.matchesQuery(''), isTrue);
      expect(cbSpec.matchesQuery('box'), isTrue);
      expect(cbSpec.matchesQuery('cb'), isTrue);
      expect(cbSpec.matchesQuery('callout'), isTrue);
      expect(cbSpec.matchesQuery('nonexistent_xyz'), isFalse);
      expect(cbSpec.tooltipText(), contains('comment_box (cb)'));

      // Custom directive inclusion in specsForCategory & allSpecs.
      final customSpecs = ChordProDirectiveCatalog.specsForCategory(
        ChordProDirectiveCategory.custom,
        customNames: const ['x_band_cue', 'scroll_speed', ''],
      );
      expect(customSpecs.map((s) => s.name), containsAll(['scroll_speed', 'x_band_cue']));
      final allWithCustom = ChordProDirectiveCatalog.allSpecs(
        customNames: const ['x_band_cue'],
      );
      expect(allWithCustom.any((s) => s.name == 'x_band_cue'), isTrue);
    });

    test('computes diatonic key chords for major, minor, flat, sharp, and invalid keys', () {
      expect(
        ChordProDirectiveCatalog.diatonicChordsForKey('G'),
        ['G', 'Am', 'Bm', 'C', 'D', 'Em', 'F#dim'],
      );
      expect(
        ChordProDirectiveCatalog.diatonicChordsForKey('Bb'),
        ['Bb', 'Cm', 'Dm', 'Eb', 'F', 'Gm', 'Adim'],
      );
      expect(
        ChordProDirectiveCatalog.diatonicChordsForKey('Am'),
        ['Am', 'Bdim', 'C', 'Dm', 'Em', 'F', 'G'],
      );
      expect(
        ChordProDirectiveCatalog.diatonicChordsForKey('Dmin'),
        ['Dm', 'Edim', 'F', 'Gm', 'Am', 'Bb', 'C'],
      );
      expect(
        ChordProDirectiveCatalog.diatonicChordsForKey('F♯m'),
        ['F#m', 'G#dim', 'A', 'Bm', 'C#m', 'D', 'E'],
      );
      expect(
        ChordProDirectiveCatalog.diatonicChordsForKey('E♭'),
        ['Eb', 'Fm', 'Gm', 'Ab', 'Bb', 'Cm', 'Ddim'],
      );
      // Extreme sharp/flat keys use textbook enharmonic spelling (TD-13).
      expect(
        ChordProDirectiveCatalog.diatonicChordsForKey('F#'),
        ['F#', 'G#m', 'A#m', 'B', 'C#', 'D#m', 'E#dim'],
      );
      expect(
        ChordProDirectiveCatalog.diatonicChordsForKey('Gb'),
        ['Gb', 'Abm', 'Bbm', 'Cb', 'Db', 'Ebm', 'Fdim'],
      );
      expect(
        ChordProDirectiveCatalog.diatonicChordsForKey('C#'),
        ['C#', 'D#m', 'E#m', 'F#', 'G#', 'A#m', 'B#dim'],
      );
      expect(
        ChordProDirectiveCatalog.diatonicChordsForKey('Cb'),
        ['Cb', 'Dbm', 'Ebm', 'Fb', 'Gb', 'Abm', 'Bbdim'],
      );
      expect(
        ChordProDirectiveCatalog.diatonicChordsForKey('D#m'),
        ['D#m', 'E#dim', 'F#', 'G#m', 'A#m', 'B', 'C#'],
      );
      expect(ChordProDirectiveCatalog.diatonicChordsForKey(null), isEmpty);
      expect(ChordProDirectiveCatalog.diatonicChordsForKey(''), isEmpty);
      expect(ChordProDirectiveCatalog.diatonicChordsForKey('Hmaj'), isEmpty);
    });

    test('ChordProDocument parses multi-song slices, key, new sections, and skips chords in delegated blocks', () {
      const multi = '''
{title: First Song}
{key: G}
{sop: Solo}
[G]Lead [D]line
{eop}
{start_of_abc}
X:1
[K:G] G2 A2 |
{end_of_abc}
{start_of_ly}
[F#] ignored in lilypond
{end_of_ly}
{start_of_svg}
<svg width="40" height="20"><rect x="0" y="0" width="20" height="10" fill="red"/></svg>
{end_of_svg}
{new_song}
{t: Second Song}
{start_of_textblock}
Notes here
{end_of_textblock}
{ns}
No title third song
''';
      final doc = ChordProDocument(multi);
      expect(doc.key, 'G');
      expect(doc.usedChords, ['G', 'D']);
      expect(doc.songSlices, hasLength(3));
      expect(doc.songSlices[0].title, 'First Song');
      expect(doc.songSlices[1].title, 'Second Song');
      expect(doc.songSlices[2].title, 'Song 3');
      expect(doc.sections.map((s) => s.label), containsAll(['Solo', 'Abc', 'Ly', 'Svg', 'Textblock']));
    });

    test('ChordProDocument isolates multi-song moveSection, resolves cursor key, and skips delegated block internals', () {
      const multi = '''
{title: Song One}
{key: G}
{start_of_verse: V1}
[G]Line 1
{end_of_verse}
{start_of_chorus: C1}
[C]Chorus 1
{end_of_chorus}
{start_of_ly}
{ c4 d4 e4 f4 }
{start_of_verse}
{new_song}
{end_of_ly}
{new_song}
{title: Song Two}
{key: D}
{start_of_verse: V2}
[D]Line 2
{end_of_verse}
''';
      final doc = ChordProDocument(multi);
      expect(doc.songSlices, hasLength(2));
      expect(doc.directives.any((d) => d.name.contains('c4')), isFalse);
      // Delegated LilyPond block should not spawn inner sections or extra song slices.
      expect(doc.sections.map((s) => s.label), ['V1', 'C1', 'Ly', 'V2']);
      expect(doc.sections.map((s) => s.songIndex), [0, 0, 0, 1]);

      // Cursor-aware key resolution.
      expect(doc.keyForOffset(0), 'G');
      final song2Offset = multi.indexOf('Line 2');
      expect(doc.keyForOffset(song2Offset), 'D');

      // Moving within song 0 succeeds.
      final movedWithin = doc.moveSection(0, 1);
      expect(movedWithin.sections.map((s) => s.label), ['C1', 'V1', 'Ly', 'V2']);

      // Attempting to move across {new_song} boundary is blocked safely.
      final blocked = doc.moveSection(0, 3);
      expect(blocked.text, doc.text);

      // Templates attach directiveName for drag-drop Recent tracking.
      expect(
        ChordProDocument.directiveTemplate('comment_box').directiveName,
        'comment_box',
      );
      expect(
        ChordProDocument.directiveTemplate('start_of_verse').directiveName,
        'start_of_verse',
      );
      expect(
        ChordProDocument.directiveTemplate('new_song').directiveName,
        'new_song',
      );
    });
  });
}
