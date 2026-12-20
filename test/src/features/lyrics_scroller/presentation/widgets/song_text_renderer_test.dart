import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/song_text_renderer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../../helpers/test_app.dart';

void main() {
  testWidgets('renders plain lyrics without the rich layout', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SongTextRenderer(
            song: SongFormattingResult(
              rawText: 'Plain lyrics',
              hasRichFormatting: false,
              sections: [],
            ),
            fontSize: 18,
          ),
        ),
      ),
    );

    expect(find.text('Plain lyrics'), findsOneWidget);
    expect(find.text('Verse'), findsNothing);
  });

  testWidgets('renders defined chord diagrams in the preview header', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));

    final song = SongFormatter.parse(
      '{define: Am7 frets 0 0 2 0 1 0}\n[C]Hello',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox.expand(
            child: SongTextRenderer(song: song, fontSize: 18),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('chord-diagram-Am7')),
      findsOneWidget,
    );
    expect(find.text('Am7'), findsOneWidget);
  });

  testWidgets('renders the define directive chord diagrams from the preview header', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));

    final song = SongFormatter.parse(
      '{define: [F#/G#] base-fret 1 frets  4-x-4-3-2-2}\n'
      '{define: C#/G# base-fret 1 frets 4-x-6-6-6-4}\n'
      '{define: D#m/G# base-fret 1 frets 4-x-4-3-4-x}\n'
      '{define: G#m7 base-fret 1 frets 4-6-4-4-4-4}\n[C]Hello',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox.expand(
            child: SongTextRenderer(song: song, fontSize: 18),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('chord-diagram-F#/G#')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('chord-diagram-C#/G#')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('chord-diagram-D#m/G#')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('chord-diagram-G#m7')), findsOneWidget);
    expect(find.text('F#/G#'), findsOneWidget);
    expect(find.text('G#m7'), findsOneWidget);
  });

  testWidgets('renders rich metadata, blank lines, chords, and three columns', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1700, 1000));

    final song = SongFormattingResult(
      rawText: '',
      hasRichFormatting: true,
      title: 'Title',
      subtitle: 'Subtitle',
      artist: 'Artist',
      key: 'G',
      capo: 2,
      sections: const [
        SongSection(
          type: SongSectionType.verse,
          label: 'Verse 1',
          lines: [
            SongLine(segments: []),
            SongLine(segments: [SongLineSegment(lyric: 'Plain line')]),
            SongLine(
              segments: [
                SongLineSegment(lyric: 'before '),
                SongLineSegment(chord: 'G', lyric: 'chord'),
                SongLineSegment(chord: '', lyric: 'tail'),
              ],
            ),
          ],
        ),
        SongSection(
          type: SongSectionType.chorus,
          lines: [SongLine(segments: [SongLineSegment(lyric: 'No label')])],
        ),
        SongSection(
          type: SongSectionType.bridge,
          label: 'Bridge',
          lines: [SongLine(segments: [SongLineSegment(lyric: 'Bridge line')])],
        ),
        SongSection(
          type: SongSectionType.outro,
          label: 'Outro',
          lines: [SongLine(segments: [SongLineSegment(lyric: 'Outro line')])],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox.expand(
            child: SongTextRenderer(song: song, fontSize: 18),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Title'), findsOneWidget);
    expect(find.text('Subtitle'), findsOneWidget);
    expect(find.text('Key: G'), findsOneWidget);
    expect(find.text('Capo: 2'), findsOneWidget);
    expect(find.text('Artist: Artist'), findsOneWidget);
    expect(find.text('Verse 1'), findsOneWidget);
    expect(find.text('Plain line'), findsOneWidget);
    expect(find.text('G'), findsOneWidget);
    expect(find.text('Bridge line'), findsOneWidget);
    expect(find.text('Outro line'), findsOneWidget);
    expect(find.byType(Wrap), findsWidgets);
  });

  testWidgets('single-column mode stays narrow on wide screens', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1700, 1000));

    final song = SongFormattingResult(
      rawText: '',
      hasRichFormatting: true,
      sections: const [
        SongSection(type: SongSectionType.verse, lines: [SongLine(segments: [SongLineSegment(lyric: 'One')])]),
        SongSection(type: SongSectionType.chorus, lines: [SongLine(segments: [SongLineSegment(lyric: 'Two')])]),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox.expand(
            child: SongTextRenderer(
              song: song,
              fontSize: 18,
              allowMultiColumnLayout: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('song_text_renderer_narrow_layout')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('song_text_renderer_wide_layout')), findsNothing);
    expect(find.text('One'), findsOneWidget);
    expect(find.text('Two'), findsOneWidget);
  });

  testWidgets('wide layout falls back for zero or one section', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1600, 900));

    Widget render(List<SongSection> sections) => MaterialApp(
      home: Scaffold(
        body: SizedBox.expand(
          child: SongTextRenderer(
            song: SongFormattingResult(
              rawText: '',
              hasRichFormatting: true,
              sections: sections,
            ),
            fontSize: 18,
          ),
        ),
      ),
    );

    await tester.pumpWidget(render(const []));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      render(const [
        SongSection(
          type: SongSectionType.freeform,
          lines: [SongLine(segments: [SongLineSegment(lyric: 'One section')])],
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('One section'), findsOneWidget);
  });

  testWidgets('renders Release 3 metadata, styling, bottom/inline/keyboard diagrams, comments, and chord-only lines', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1000, 1200));

    final song = SongFormatter.parse('''
{title: Styled Song}
{subtitle: Sub 1}
{subtitle: Sub 2}
{album: Album Name}
{year: 2026}
{composer: Comp}
{lyricist: Lyr}
{arranger: Arr}
{tempo: 110}
{time: 3/4}
{duration: 4:00}
{titlecolour: #0f0}
{chordcolour: red}
{diagrams: bottom}
{define: PianoC keys 0 4 7 12}
{start_of_chorus}
[C][G][Am]
{end_of_chorus}
{chord: PianoC}
{c: Note}
{ci: Italic}
{cb: Boxed}
''');

    await tester.pumpWidget(
      buildLocalizedMaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SongTextRenderer(song: song, fontSize: 18),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Styled Song'), findsOneWidget);
    expect(find.text('Sub 1'), findsOneWidget);
    expect(find.text('Sub 2'), findsOneWidget);
    expect(find.text('Album: Album Name'), findsOneWidget);
    expect(find.text('Year: 2026'), findsOneWidget);
    expect(find.text('Composer: Comp'), findsOneWidget);
    expect(find.text('Lyricist: Lyr'), findsOneWidget);
    expect(find.text('Arranger: Arr'), findsOneWidget);
    expect(find.text('Tempo: 110'), findsOneWidget);
    expect(find.text('Time: 3/4'), findsOneWidget);
    expect(find.text('Duration: 4:00'), findsOneWidget);
    expect(find.text('C'), findsOneWidget);
    expect(find.text('G'), findsOneWidget);
    expect(find.text('Am'), findsOneWidget);
    expect(find.text('Note'), findsOneWidget);
    expect(find.text('Italic'), findsOneWidget);
    expect(find.text('Boxed'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('song_text_renderer_bottom_diagrams')),
      findsOneWidget,
    );
  });

  testWidgets('SongTextRenderer localizes default section headings, supports single-column wide layout, and repaints keyboard diagrams', (
    WidgetTester tester,
  ) async {
    const raw = '''
{define: PianoC keys 0 4 7}
{chord: PianoC}
{start_of_intro}
[C]Intro line
{end_of_intro}
{start_of_bridge}
[G]Bridge line
{end_of_bridge}
{start_of_outro}
[F]Outro line
{end_of_outro}
{start_of_grid}
| C . G . |
{end_of_grid}
{start_of_tab}
e|--0--|
{end_of_tab}
{start_of_part}
Part line
{end_of_part}
''';
    final song = SongFormatter.parse(raw);

    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      buildLocalizedMaterialApp(
        theme: ThemeData.light(),
        home: Scaffold(
          body: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: SongTextRenderer(
                song: song,
                fontSize: 16,
                allowMultiColumnLayout: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Intro'), findsOneWidget);
    expect(find.text('Bridge'), findsOneWidget);
    expect(find.text('Outro'), findsOneWidget);
    expect(find.text('Grid'), findsOneWidget);
    expect(find.text('Tab'), findsOneWidget);

    // Repaint with dark theme so _KeyboardDiagramPainter.shouldRepaint runs.
    await tester.pumpWidget(
      buildLocalizedMaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: SongTextRenderer(
                song: song,
                fontSize: 16,
                allowMultiColumnLayout: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bridge'), findsOneWidget);
  });

  testWidgets('SongTextRenderer renders Phase 2 inline markup, delegated ABC/LilyPond/SVG blocks, highlight, safe image, right diagrams, and copyright footer', (
    WidgetTester tester,
  ) async {
    const raw = '''
{title: Full 6.101 Showcase}
{copyright: © 2026 BandMole}
{diagrams: right}
{define: G base-fret 1 frets 3 2 0 0 0 3}
{highlight: Sing <b>loud</b> and <i>clear</i> with <u>hold</u> <s>skip</s> <span color="red" size="110%">cue</span>!}
{image: src="charts/riff.png"}
{new_page}
{column_break}
{start_of_abc}
X:1
K:G
G2 A2 |
{end_of_abc}
{start_of_ly}
c4 d4 e4 f4
{end_of_ly}
{start_of_svg}
<svg viewBox="0 0 100 40"><rect x="2" y="2" width="30" height="20" fill="blue" stroke="black"/><circle cx="60" cy="20" r="10" fill="green" stroke="white"/><line x1="0" y1="35" x2="100" y2="35" stroke="gray"/></svg>
{end_of_svg}
{start_of_svg}
<svg><path d="M0 0 L10 10"/></svg>
{end_of_svg}
[G]Play <b>strong</b> now
''';
    final song = SongFormatter.parse(raw);

    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      buildLocalizedMaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            child: SingleChildScrollView(
              child: SongTextRenderer(song: song, fontSize: 16),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('song_highlight_line')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('song_image_charts/riff.png')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('song_break_pageBreak')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('song_break_columnBreak')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('delegated_section_abc')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('delegated_section_lilypond')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('delegated_svg_canvas')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('song_text_renderer_right_diagrams')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('song_text_renderer_footer')), findsOneWidget);
    // Complex unsupported <path> SVG falls back cleanly to monospace text.
    expect(find.textContaining('<path d="M0 0 L10 10"/>'), findsOneWidget);
  });

  testWidgets('SongTextRenderer renders multi-song headers, title alignment, explicit column breaks, custom grid styles, and local raster/SVG images', (
    WidgetTester tester,
  ) async {
    // 1x1 valid transparent PNG.
    final pngBytes = Uint8List.fromList(<int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
      0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
      0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
    ]);
    final svgBytes = Uint8List.fromList(
      utf8.encode(
        '<svg viewBox="10 10 60 30"><rect x="10" y="10" width="30" height="20" fill="blue"/></svg>',
      ),
    );

    const raw = '''
{title: Song One}
{titles: center}
{columns: 2}
{gridcolour: red}
{start_of_grid: Intro Grid}
| G . C . |
{end_of_grid}
{image: src="diagrams/pic.png" width="120" align="center"}
{image: src="diagrams/vec.svg" scale="1.5" align="right"}
{image: src="diagrams/missing.png"}
{column_break}
{start_of_verse: Second Col}
[G]Right column line
{end_of_verse}
{new_song}
{title: Song Two}
{titles: right}
[D]Encore lyrics
''';
    final song = SongFormatter.parse(raw);

    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      buildLocalizedMaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1100,
            child: SingleChildScrollView(
              child: SongTextRenderer(
                song: song,
                fontSize: 16,
                allowMultiColumnLayout: true,
                imageLoader: (relativePath) async {
                  if (relativePath == 'diagrams/pic.png') return pngBytes;
                  if (relativePath == 'diagrams/vec.svg') return svgBytes;
                  return null;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('song_text_renderer_multi_song')),
      findsOneWidget,
    );
    expect(find.text('Song One'), findsOneWidget);
    expect(find.text('Song Two'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Song One')).textAlign,
      TextAlign.center,
    );
    expect(
      tester.widget<Text>(find.text('Song Two')).textAlign,
      TextAlign.end,
    );
    expect(
      find.byKey(const ValueKey<String>('song_wide_column_0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('song_wide_column_1')),
      findsOneWidget,
    );
    // Custom-labeled grid section uses gridColour (red) rather than tabStyle.
    final gridLineWidget = tester.widget<Text>(find.text('| G . C . |'));
    expect(gridLineWidget.style?.color, const Color(0xFFD32F2F));

    // Loaded PNG and SVG render visually; missing image falls back to badge.
    expect(
      find.byKey(const ValueKey<String>('song_image_rendered_diagrams/pic.png')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('song_image_rendered_diagrams/vec.svg')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('song_image_diagrams/missing.png')),
      findsOneWidget,
    );
  });
}
