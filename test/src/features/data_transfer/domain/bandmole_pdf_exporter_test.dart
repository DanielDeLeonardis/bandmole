import 'dart:convert';

import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/src/features/data_transfer/domain/bandmole_pdf_exporter.dart';
import 'package:bandmole/src/features/data_transfer/presentation/data_transfer_l10n.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/pedal_bindings_provider.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BandMolePdfExporter', () {
    test('exports a ChordPro song with metadata, fretted & keyboard diagrams, tabs, comments, and pagination', () {
      final longLyrics = List<String>.generate(
        55,
        (i) => '[G]Line $i with (parentheses) and “smart quotes” — [D7]end',
      ).join('\n');

      final chordPro = '''
{title: Stage Classic}
{subtitle: Acoustic Arrangement}
{artist: The Band}
{album: Live Studio}
{year: 1974}
{key: G}
{capo: 2}
{tempo: 112}
{time: 4/4}
{define: G base-fret 1 frets 3 2 0 0 0 3}
{define: D7 base-fret 5 frets x 1 3 1 3 1}
{define: C keys 0 4 7}
{comment: Play softly on intro}
{start_of_verse: Verse 1}
$longLyrics
{end_of_verse}
{start_of_tab}
e|---3---2---0---|
{end_of_tab}
{new_page}
{start_of_chorus}
Plain chorus line without chords
{end_of_chorus}
''';

      final pdfBytes = BandMolePdfExporter.exportSong(
        rawText: chordPro,
        fallbackTitle: 'Fallback',
        leftHanded: true,
      );
      final pdfText = latin1.decode(pdfBytes);

      expect(pdfText.startsWith('%PDF-1.4\n'), isTrue);
      expect(pdfText.trimRight().endsWith('%%EOF'), isTrue);
      expect(pdfText, contains('Stage Classic'));
      expect(pdfText, contains('Acoustic Arrangement'));
      expect(pdfText, contains('Artist: The Band'));
      expect(pdfText, contains('Capo: 2'));
      expect(pdfText, contains('Play softly on intro'));
      expect(pdfText, contains('Page 1 of '));
      expect(pdfText, contains('Page 2 of '));
      expect(pdfText, contains('5fr'));
      expect(pdfText, contains(r'\(parentheses\)'));
    });

    test('exports a multi-set Gig booklet with cover page, TOC page numbers, set dividers, and missing-song markers', () {
      final gig = Gig(
        id: 'gig-1',
        title: 'Friday Night Live',
        date: DateTime(2026, 12, 25),
        startTime: '20:00',
        venue: 'Blue Note Club',
        notes: 'Bring capo and spare strings for the acoustic encore set.',
        sets: const [
          SongSet(
            id: 'set-1',
            title: 'Opening Set',
            songs: [
              GigSong(id: 'gs-1', relativePath: 'rock/opener.chopro'),
              GigSong(id: 'gs-2', relativePath: 'rock/missing.chopro'),
            ],
          ),
          SongSet(
            id: 'set-2',
            title: 'Encore',
            songs: [
              GigSong(id: 'gs-3', relativePath: 'finale.txt'),
            ],
          ),
        ],
      );

      final pdfBytes = BandMolePdfExporter.exportGigSetlist(
        gig: gig,
        songContentsByRelativePath: const {
          'rock/opener.chopro': '{title: Big Opener}\n[E]Welcome tonight\n',
          'finale.txt': 'Thank you goodnight!',
        },
      );
      final pdfText = latin1.decode(pdfBytes);

      expect(pdfText.startsWith('%PDF-1.4\n'), isTrue);
      expect(pdfText, contains('Friday Night Live'));
      expect(pdfText, contains('Blue Note Club'));
      expect(pdfText, contains('Set 1: Opening Set'));
      expect(pdfText, contains('Set 2: Encore'));
      expect(pdfText, contains('Big Opener'));
      expect(pdfText, contains('[Missing file]'));
      expect(pdfText, contains('Thank you goodnight!'));
      expect(pdfText, contains('p. 2'));
      expect(pdfText, contains('p. 3'));
    });

    test('renders inline HTTP links as clickable PDF URI annotations without raw HTML tags', () {
      const chordPro = '''
{title: Rock &amp; Roll <b>Live</b>}
{subtitle: Acoustic Session}
{subtitle: <span href="https://www.youtube.com/watch?v=X1ZSZUSrXc8 ">YouTube Video</span>}
{comment: Watch <span href="https://www.youtube.com/watch?v=X1ZSZUSrXc8 ">YouTube Video</span> and <a href="https://example.com/song_(live)?a=1&amp;b=2">live notes</a>}
{comment_italic: <b>Bold italic</b> <s>strike</s> <span color="#cc3300">red</span> <u>under</u>}
{start_of_verse: Verse 1}
[G]Check <span href="https://example.com/chord-link">this riff</span> [D]out now
Plain <a href="https://example.com/plain">tutorial link</a> with verylongunbreakabletokenABCDEFGHIJKLMNOPQRSTUVWXYZ123456789012345678901234567890 wrapping across lines
{end_of_verse}
{start_of_chorus: Chorus}
[C]Sing it loud
{end_of_chorus}
''';

      final pdfBytes = BandMolePdfExporter.exportSong(
        rawText: chordPro,
        fallbackTitle: 'Fallback',
      );
      final pdfText = latin1.decode(pdfBytes);

      expect(pdfText.startsWith('%PDF-1.4\n'), isTrue);
      expect(pdfText.trimRight().endsWith('%%EOF'), isTrue);

      // Raw HTML/markup tags must never leak into rendered PDF text.
      expect(pdfText, isNot(contains('<span')));
      expect(pdfText, isNot(contains('</span>')));
      expect(pdfText, isNot(contains('<a ')));
      expect(pdfText, isNot(contains('</a>')));
      expect(pdfText, isNot(contains('<b>')));

      // Clean visible text & entities appear.
      expect(pdfText, contains('(Rock & Roll Live) Tj'));
      expect(pdfText, contains('(YouTube Video) Tj'));
      expect(pdfText, contains('(this riff) Tj'));
      expect(pdfText, contains('(tutorial link) Tj'));

      // Clickable PDF URI Link annotations are attached with trimmed/escaped URLs.
      expect(pdfText, contains('/Annots ['));
      expect(pdfText, contains('/Subtype /Link'));
      expect(
        pdfText,
        contains('/URI (https://www.youtube.com/watch?v=X1ZSZUSrXc8)'),
      );
      expect(
        pdfText,
        contains(r'/URI (https://example.com/song_\(live\)?a=1&b=2)'),
      );
      expect(pdfText, contains('/URI (https://example.com/chord-link)'));
      expect(pdfText, contains('/URI (https://example.com/plain)'));
      expect(pdfText, contains('0.08 0.34 0.72 rg'));
      expect(pdfText, contains('/F6 ')); // Bold-italic font used
    });

    test('inserts generous vertical white space between distinct song sections', () {
      const chordPro = '''
{title: Section Spacing Check}
{start_of_verse: Verse 1}
First verse line
{end_of_verse}
{start_of_chorus: Chorus}
First chorus line
{end_of_chorus}
''';

      final pdfBytes = BandMolePdfExporter.exportSong(
        rawText: chordPro,
        fallbackTitle: 'Fallback',
      );
      final pdfText = latin1.decode(pdfBytes);

      double extractY(String needle) {
        final match = RegExp(
          r'1 0 0 1 [\d.]+ ([\d.]+) Tm \(' + RegExp.escape(needle) + r'\) Tj',
        ).firstMatch(pdfText);
        expect(match, isNotNull, reason: 'Expected PDF text line "$needle"');
        return double.parse(match!.group(1)!);
      }

      final verseLineY = extractY('First verse line');
      final chorusHeaderY = extractY('CHORUS');
      final chorusLineY = extractY('First chorus line');

      // Baseline-to-baseline gap between last line of Verse 1 and CHORUS
      // heading should be at least sectionSpacing (22pt) + heading height (10pt).
      final sectionGap = verseLineY - chorusHeaderY;
      final headerToBodyGap = chorusHeaderY - chorusLineY;
      expect(sectionGap, greaterThanOrEqualTo(32.0));
      expect(sectionGap, greaterThan(headerToBodyGap * 1.8));
    });

    test('DataTransferL10n localizes stage foot-pedal bindings setting', () {
      final l10n = EnglishAppLocalizations();
      expect(
        DataTransferL10n.settingLabel(PedalBindingsController.storageKey, l10n),
        'Stage foot-pedal bindings',
      );
      expect(
        DataTransferL10n.settingValueSummary(
          PedalBindingsController.storageKey,
          '{}',
          l10n,
        ),
        'Custom configuration',
      );
    });
  });
}
