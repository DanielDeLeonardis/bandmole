import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_inline_markup.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';

/// Pure-Dart PDF 1.4 generator producing printable A4 song sheets and gig
/// setlist booklets (cover page, set dividers, vector chord diagrams, aligned
/// chords over lyrics, clickable URI link annotations, and page numbers) with
/// zero external native plugins.
class BandMolePdfExporter {
  const BandMolePdfExporter._();

  static const double pageWidth = 595.0; // A4 portrait width (pt)
  static const double pageHeight = 842.0; // A4 portrait height (pt)
  static const double marginX = 44.0;
  static const double marginTop = 48.0;
  static const double marginBottom = 50.0;
  static const double contentWidth = pageWidth - marginX * 2;
  static const double sectionSpacing = 22.0;

  /// Exports a single song (ChordPro or plain-text) to a portable PDF 1.4 file.
  static Uint8List exportSong({
    required String rawText,
    required String fallbackTitle,
    int transposeSemitones = 0,
    bool leftHanded = false,
    String? activeInstrument,
  }) {
    final doc = _PdfDocBuilder();
    final parsed = SongFormatter.parse(
      rawText,
      transposeSemitones: transposeSemitones,
      activeInstrument: activeInstrument,
    );
    _renderParsedSongs(
      doc,
      parsed: parsed,
      fallbackTitle: fallbackTitle,
      leftHanded: leftHanded,
    );
    return doc.build();
  }

  /// Exports a complete [Gig] setlist booklet with a cover page, Table of
  /// Contents with page numbers, set dividers, and every available song.
  static Uint8List exportGigSetlist({
    required Gig gig,
    required Map<String, String> songContentsByRelativePath,
    bool leftHanded = false,
    String? activeInstrument,
  }) {
    // Pass 1: Render sets & songs to record exact page numbers for the TOC.
    final bodyDoc = _PdfDocBuilder(startEmpty: true);
    final tocEntries =
        <({int setNumber, String setTitle, String songTitle, int? page, bool missing})>[];

    for (var s = 0; s < gig.sets.length; s++) {
      final set = gig.sets[s];
      final setNum = s + 1;
      var startedSet = false;

      for (final gigSong in set.songs) {
        final content = _lookupSongContent(
          songContentsByRelativePath,
          gigSong.relativePath,
        );
        final fallbackName = _basenameWithoutExt(gigSong.relativePath);
        if (content == null) {
          tocEntries.add((
            setNumber: setNum,
            setTitle: set.title,
            songTitle: fallbackName,
            page: null,
            missing: true,
          ));
          continue;
        }

        bodyDoc.addPage();
        // Page number after prepending 1 cover page:
        final pageNumber = bodyDoc.pageCount + 1;
        if (!startedSet) {
          startedSet = true;
          bodyDoc.drawBanner(
            'Set $setNum: ${set.title}',
            runningHeader: '${gig.title}  |  Set $setNum: ${set.title}',
          );
        } else {
          bodyDoc.setRunningHeader('${gig.title}  |  Set $setNum: ${set.title}');
        }

        final parsed = SongFormatter.parse(
          content,
          activeInstrument: activeInstrument,
        );
        final displayTitle = parsed.title?.trim().isNotEmpty == true
            ? _stripInlineMarkup(parsed.title!.trim())
            : fallbackName;
        tocEntries.add((
          setNumber: setNum,
          setTitle: set.title,
          songTitle: displayTitle,
          page: pageNumber,
          missing: false,
        ));
        _renderParsedSongs(
          bodyDoc,
          parsed: parsed,
          fallbackTitle: fallbackName,
          leftHanded: leftHanded,
          startFirstOnCurrentPage: true,
        );
      }
    }

    // Pass 2: Build the cover page and prepend it ahead of body pages via a
    // shared builder so multi-page covers keep identical layout (including
    // notes and spacing) when shifting TOC pages.
    final coverDoc = _buildGigCoverDoc(
      gig: gig,
      tocEntries: tocEntries,
      pageOffset: 0,
    );
    final extraCoverPages = coverDoc.pageCount - 1;
    if (extraCoverPages > 0) {
      final shiftedCover = _buildGigCoverDoc(
        gig: gig,
        tocEntries: tocEntries,
        pageOffset: extraCoverPages,
      );
      shiftedCover.appendPagesFrom(bodyDoc);
      return shiftedCover.build();
    }

    coverDoc.appendPagesFrom(bodyDoc);
    return coverDoc.build();
  }

  static _PdfDocBuilder _buildGigCoverDoc({
    required Gig gig,
    required List<
      ({
        int setNumber,
        String setTitle,
        String songTitle,
        int? page,
        bool missing,
      })
    >
    tocEntries,
    required int pageOffset,
  }) {
    final doc = _PdfDocBuilder();
    doc.drawWrappedText(
      gig.title,
      font: 'F2',
      size: 22,
      spacingAfter: 10,
      maxChars: 42,
    );
    final metaParts = <String>[
      if (gig.date != null)
        '${gig.date!.year}-${gig.date!.month.toString().padLeft(2, '0')}-${gig.date!.day.toString().padLeft(2, '0')}',
      if (gig.startTime != null && gig.startTime!.trim().isNotEmpty)
        gig.startTime!.trim(),
      if (gig.venue != null && gig.venue!.trim().isNotEmpty) gig.venue!.trim(),
    ];
    if (metaParts.isNotEmpty) {
      doc.drawWrappedText(
        metaParts.join('  |  '),
        font: 'F1',
        size: 11,
        gray: 0.3,
        spacingAfter: 8,
        maxChars: 82,
      );
    }
    if (gig.notes != null && gig.notes!.trim().isNotEmpty) {
      doc.drawWrappedText(
        gig.notes!.trim(),
        font: 'F1',
        size: 10,
        gray: 0.35,
        spacingAfter: 10,
      );
    }
    doc.drawRule(spacingAfter: 14);
    doc.drawText('Setlist', font: 'F2', size: 15, spacingAfter: 8);

    int? lastSet;
    var songIndexInSet = 0;
    for (final entry in tocEntries) {
      if (lastSet != entry.setNumber) {
        lastSet = entry.setNumber;
        songIndexInSet = 0;
        doc.ensureSpace(26);
        doc.drawWrappedText(
          'Set ${entry.setNumber}: ${entry.setTitle}',
          font: 'F2',
          size: 12,
          spacingAfter: 4,
          maxChars: 74,
        );
      }
      songIndexInSet++;
      final suffix = entry.missing
          ? '  [Missing file]'
          : '  .....  p. ${entry.page! + pageOffset}';
      doc.drawWrappedText(
        '  $songIndexInSet. ${entry.songTitle}$suffix',
        font: 'F1',
        size: 10.5,
        gray: entry.missing ? 0.55 : 0.1,
        spacingAfter: 4,
        maxChars: 82,
      );
    }
    return doc;
  }

  static void _renderParsedSongs(
    _PdfDocBuilder doc, {
    required SongFormattingResult parsed,
    required String fallbackTitle,
    required bool leftHanded,
    bool startFirstOnCurrentPage = false,
  }) {
    final songs = parsed.allSongs;
    for (var s = 0; s < songs.length; s++) {
      if (s > 0 || (!startFirstOnCurrentPage && doc.pageCount == 0)) {
        doc.addPage();
      }
      final song = songs[s];
      final title = song.title?.trim().isNotEmpty == true
          ? _stripInlineMarkup(song.title!.trim())
          : fallbackTitle;
      doc.drawWrappedText(
        title,
        font: 'F2',
        size: 18,
        spacingAfter: 4,
        maxChars: 52,
      );
      final subtitlesToShow = song.subtitles.isNotEmpty
          ? song.subtitles
          : song.subtitle != null
          ? <String>[song.subtitle!]
          : const <String>[];
      for (final rawSubtitle in subtitlesToShow) {
        final trimmed = rawSubtitle.trim();
        if (trimmed.isEmpty) continue;
        doc.drawMarkupWrappedText(
          trimmed,
          baseFont: 'F1',
          size: 11,
          gray: 0.35,
          spacingAfter: 4,
        );
      }

      final meta = <String>[
        if (song.artist != null && song.artist!.trim().isNotEmpty)
          'Artist: ${song.artist!.trim()}',
        if (song.album != null && song.album!.trim().isNotEmpty)
          'Album: ${song.album!.trim()}',
        if (song.year != null && song.year!.trim().isNotEmpty)
          'Year: ${song.year!.trim()}',
        if (song.key != null && song.key!.trim().isNotEmpty)
          'Key: ${song.key!.trim()}',
        if (song.capo != null) 'Capo: ${song.capo}',
        if (song.tempo != null && song.tempo!.trim().isNotEmpty)
          'Tempo: ${song.tempo!.trim()}',
        if (song.time != null && song.time!.trim().isNotEmpty)
          'Time: ${song.time!.trim()}',
      ];
      if (meta.isNotEmpty) {
        doc.drawWrappedText(
          meta.join('   |   '),
          font: 'F1',
          size: 9.5,
          gray: 0.3,
          spacingAfter: 6,
        );
      }
      doc.drawRule(spacingAfter: 12);

      // Vector chord diagrams row (when {define} diagrams exist)
      final diagrams = song.chordDefinitions
          .where((d) => d.hasDiagram)
          .toList(growable: false);
      if (diagrams.isNotEmpty &&
          song.diagramsPlacement != SongDiagramsPlacement.none) {
        doc.drawChordDiagramRow(diagrams, leftHanded: leftHanded);
      }

      var renderedAnySection = false;
      for (final section in song.sections) {
        final label = section.label?.trim();
        final hasLabel = label != null && label.isNotEmpty;
        if (!hasLabel && section.lines.isEmpty) continue;

        final startsWithPageBreak =
            section.lines.isNotEmpty &&
            section.lines.first.style == SongLineStyle.pageBreak;
        if (renderedAnySection && !startsWithPageBreak && !doc.isAtPageTop) {
          doc.advance(sectionSpacing);
        }

        if (hasLabel) {
          doc.ensureSpace(40);
          doc.drawText(
            _stripInlineMarkup(label).toUpperCase(),
            font: 'F2',
            size: 10,
            gray: 0.25,
            spacingAfter: 6,
          );
        }

        final isMonoSection =
            section.type == SongSectionType.tab ||
            section.type == SongSectionType.grid ||
            section.type == SongSectionType.abc ||
            section.type == SongSectionType.lilypond;

        for (final line in section.lines) {
          if (line.style == SongLineStyle.pageBreak) {
            doc.addPage();
            continue;
          }
          if (line.isBlank) {
            doc.advance(10);
            continue;
          }
          if (line.style == SongLineStyle.comment ||
              line.style == SongLineStyle.commentItalic ||
              line.style == SongLineStyle.commentBox ||
              line.style == SongLineStyle.highlight) {
            doc.drawMarkupWrappedText(
              line.plainText,
              baseFont: line.style == SongLineStyle.commentItalic ? 'F5' : 'F2',
              size: 10,
              gray: 0.35,
              spacingAfter: 4,
            );
            continue;
          }
          if (isMonoSection) {
            doc.drawText(
              line.plainText,
              font: 'F3',
              size: 9,
              spacingAfter: 2,
            );
            continue;
          }
          if (line.hasChords) {
            doc.drawChordLyricLine(line);
          } else {
            doc.drawMarkupWrappedText(
              line.plainText,
              baseFont: 'F1',
              size: 10.5,
              spacingAfter: 3,
            );
          }
        }
        renderedAnySection = true;
      }
    }
  }

  static String _stripInlineMarkup(String input) {
    if (!SongInlineMarkupParser.hasMarkup(input)) return input;
    return SongInlineMarkupParser.parse(input).map((run) => run.text).join();
  }

  static String? _lookupSongContent(
    Map<String, String> map,
    String relativePath,
  ) {
    final direct = map[relativePath];
    if (direct != null) return direct;
    final lower = relativePath.replaceAll('\\', '/').toLowerCase();
    for (final entry in map.entries) {
      if (entry.key.replaceAll('\\', '/').toLowerCase() == lower) {
        return entry.value;
      }
    }
    return null;
  }

  static String _basenameWithoutExt(String relativePath) {
    final last = relativePath.replaceAll('\\', '/').split('/').last;
    return last.replaceFirst(RegExp(r'\.[^.]+$'), '');
  }
}

class _PdfLinkAnnotation {
  const _PdfLinkAnnotation({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.uri,
  });

  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final String uri;
}

class _PdfInlineSegment {
  const _PdfInlineSegment({
    required this.text,
    required this.font,
    required this.underline,
    required this.strikethrough,
    this.colourArgb,
    this.href,
  });

  final String text;
  final String font;
  final bool underline;
  final bool strikethrough;
  final int? colourArgb;
  final String? href;
}

class _PdfPageStream {
  final StringBuffer buffer = StringBuffer();
  final List<_PdfLinkAnnotation> annotations = <_PdfLinkAnnotation>[];
  String? runningHeader;
}

class _PdfDocBuilder {
  _PdfDocBuilder({bool startEmpty = false}) {
    if (!startEmpty) {
      addPage();
    }
  }

  final List<_PdfPageStream> _pages = <_PdfPageStream>[];
  double _cursorY = BandMolePdfExporter.pageHeight - BandMolePdfExporter.marginTop;

  int get pageCount => _pages.length;

  bool get isAtPageTop =>
      (_cursorY -
              (BandMolePdfExporter.pageHeight - BandMolePdfExporter.marginTop))
          .abs() <
      0.5;

  _PdfPageStream get _current {
    if (_pages.isEmpty) addPage();
    return _pages.last;
  }

  void addPage() {
    _pages.add(_PdfPageStream());
    _cursorY = BandMolePdfExporter.pageHeight - BandMolePdfExporter.marginTop;
  }

  void setRunningHeader(String header) {
    _current.runningHeader = header;
  }

  void appendPagesFrom(_PdfDocBuilder other) {
    _pages.addAll(other._pages);
  }

  void ensureSpace(double requiredHeight) {
    if (_cursorY - requiredHeight < BandMolePdfExporter.marginBottom) {
      final header = _current.runningHeader;
      addPage();
      _current.runningHeader = header;
    }
  }

  void advance(double amount) {
    _cursorY -= amount;
  }

  void drawBanner(String title, {String? runningHeader}) {
    ensureSpace(28);
    if (runningHeader != null) {
      _current.runningHeader = runningHeader;
    }
    final rectY = _cursorY - 18;
    _current.buffer.writeln(
      '0.92 g ${BandMolePdfExporter.marginX.toStringAsFixed(1)} '
      '${rectY.toStringAsFixed(1)} '
      '${BandMolePdfExporter.contentWidth.toStringAsFixed(1)} 20 re f 0 g',
    );
    _writeTextLine(
      title,
      x: BandMolePdfExporter.marginX + 6,
      y: _cursorY - 12,
      font: 'F2',
      size: 11,
      gray: 0.1,
    );
    _cursorY -= 26;
  }

  void drawRule({double spacingAfter = 8}) {
    ensureSpace(spacingAfter + 4);
    final y = _cursorY - 2;
    _current.buffer.writeln(
      '0.75 G 0.6 w ${BandMolePdfExporter.marginX.toStringAsFixed(1)} '
      '${y.toStringAsFixed(1)} m '
      '${(BandMolePdfExporter.pageWidth - BandMolePdfExporter.marginX).toStringAsFixed(1)} '
      '${y.toStringAsFixed(1)} l S 0 G',
    );
    _cursorY -= spacingAfter + 4;
  }

  void drawText(
    String text, {
    required String font,
    required double size,
    double gray = 0.0,
    double spacingAfter = 4,
  }) {
    ensureSpace(size + spacingAfter + 2);
    _writeTextLine(
      text,
      x: BandMolePdfExporter.marginX,
      y: _cursorY - size,
      font: font,
      size: size,
      gray: gray,
    );
    _cursorY -= size + spacingAfter;
  }

  void drawWrappedText(
    String text, {
    required String font,
    required double size,
    double gray = 0.0,
    double spacingAfter = 4,
    int? maxChars,
  }) {
    final resolvedMaxChars =
        maxChars ??
        math.max(
          24,
          (BandMolePdfExporter.contentWidth / (size * 0.54)).floor(),
        );
    final lines = _wrapText(text, resolvedMaxChars);
    for (var i = 0; i < lines.length; i++) {
      drawText(
        lines[i],
        font: font,
        size: size,
        gray: gray,
        spacingAfter: i == lines.length - 1 ? spacingAfter : 2,
      );
    }
  }

  void drawMarkupWrappedText(
    String text, {
    required String baseFont,
    required double size,
    double gray = 0.0,
    double spacingAfter = 4,
  }) {
    if (!SongInlineMarkupParser.hasMarkup(text)) {
      drawWrappedText(
        text,
        font: baseFont,
        size: size,
        gray: gray,
        spacingAfter: spacingAfter,
      );
      return;
    }

    final runs = SongInlineMarkupParser.parse(text);
    final wrappedLines = _wrapMarkupRuns(
      runs,
      baseFont: baseFont,
      size: size,
      maxWidth: BandMolePdfExporter.contentWidth,
    );
    for (var i = 0; i < wrappedLines.length; i++) {
      final lineSegments = wrappedLines[i];
      final after = i == wrappedLines.length - 1 ? spacingAfter : 2.0;
      ensureSpace(size + after + 2);
      final baselineY = _cursorY - size;
      var cursorX = BandMolePdfExporter.marginX;
      for (final seg in lineSegments) {
        if (seg.text.isEmpty) continue;
        final segWidth = _measureTextWidth(
          seg.text,
          font: seg.font,
          size: size,
        );
        _writeStyledTextSpan(
          seg.text,
          x: cursorX,
          y: baselineY,
          font: seg.font,
          size: size,
          gray: gray,
          colourArgb: seg.colourArgb,
          isLink: seg.href != null,
        );
        if (seg.underline || seg.href != null) {
          _drawDecorationRule(
            x1: cursorX,
            x2: cursorX + segWidth,
            y: baselineY - 1.5,
            isLink: seg.href != null,
            gray: gray,
            colourArgb: seg.colourArgb,
          );
        }
        if (seg.strikethrough) {
          _drawDecorationRule(
            x1: cursorX,
            x2: cursorX + segWidth,
            y: baselineY + size * 0.32,
            isLink: seg.href != null,
            gray: gray,
            colourArgb: seg.colourArgb,
          );
        }
        if (seg.href != null && seg.text.trim().isNotEmpty) {
          _current.annotations.add(
            _PdfLinkAnnotation(
              x1: cursorX,
              y1: baselineY - 2.0,
              x2: cursorX + segWidth,
              y2: baselineY + size + 1.0,
              uri: seg.href!,
            ),
          );
        }
        cursorX += segWidth;
      }
      _cursorY -= size + after;
    }
  }

  void drawChordLyricLine(SongLine line) {
    // Render aligned chords on top row and lyrics on bottom row using Courier
    // so horizontal chord-to-syllable alignment stays exact in any PDF viewer.
    final chordBuf = StringBuffer();
    final lyricBuf = StringBuffer();
    final linkSpans = <({int start, int end, String uri})>[];
    for (final segment in line.segments) {
      final chord = segment.chord?.trim() ?? '';
      final rawLyric = segment.lyric;
      final String visibleLyric;
      if (SongInlineMarkupParser.hasMarkup(rawLyric)) {
        final runs = SongInlineMarkupParser.parse(rawLyric);
        final visibleBuf = StringBuffer();
        for (final run in runs) {
          final spanStart = lyricBuf.length + visibleBuf.length;
          visibleBuf.write(run.text);
          final spanEnd = lyricBuf.length + visibleBuf.length;
          if (run.href != null && run.text.trim().isNotEmpty) {
            linkSpans.add((start: spanStart, end: spanEnd, uri: run.href!));
          }
        }
        visibleLyric = visibleBuf.toString();
      } else {
        visibleLyric = rawLyric;
      }
      final width = math.max(
        chord.isEmpty ? 0 : chord.length + 1,
        visibleLyric.length,
      );
      chordBuf.write(chord.padRight(width));
      lyricBuf.write(visibleLyric.padRight(width));
    }
    final chordLine = chordBuf.toString().trimRight();
    final lyricLine = lyricBuf.toString().trimRight();

    const maxCols = 80;
    final totalLen = math.max(chordLine.length, lyricLine.length);
    if (totalLen <= maxCols) {
      _drawChordLyricChunk(
        chordLine,
        lyricLine,
        chunkOffset: 0,
        linkSpans: linkSpans,
      );
      return;
    }

    var offset = 0;
    while (offset < totalLen) {
      var nextEnd = math.min(totalLen, offset + maxCols);
      if (nextEnd < totalLen) {
        var splitAt = -1;
        for (var p = nextEnd; p > offset + 20; p--) {
          final chordOk = p >= chordLine.length || chordLine[p] == ' ';
          final lyricOk = p >= lyricLine.length || lyricLine[p] == ' ';
          if (chordOk && lyricOk) {
            splitAt = p;
            break;
          }
        }
        if (splitAt > offset) nextEnd = splitAt;
      }
      final cSlice = offset < chordLine.length
          ? chordLine
                .substring(offset, math.min(nextEnd, chordLine.length))
                .trimRight()
          : '';
      final lSlice = offset < lyricLine.length
          ? lyricLine
                .substring(offset, math.min(nextEnd, lyricLine.length))
                .trimRight()
          : '';
      _drawChordLyricChunk(
        cSlice,
        lSlice,
        chunkOffset: offset,
        linkSpans: linkSpans,
      );
      offset = nextEnd;
      while (offset < totalLen &&
          (offset >= chordLine.length || chordLine[offset] == ' ') &&
          (offset >= lyricLine.length || lyricLine[offset] == ' ')) {
        offset++;
      }
    }
  }

  void _drawChordLyricChunk(
    String chordLine,
    String lyricLine, {
    int chunkOffset = 0,
    List<({int start, int end, String uri})> linkSpans = const [],
  }) {
    ensureSpace(26);
    if (chordLine.isNotEmpty) {
      _writeTextLine(
        chordLine,
        x: BandMolePdfExporter.marginX,
        y: _cursorY - 9.5,
        font: 'F4',
        size: 9.5,
        gray: 0.15,
      );
      _cursorY -= 11.5;
    }
    if (lyricLine.isNotEmpty) {
      final baselineY = _cursorY - 10.0;
      final overlapping = <({int start, int end, String uri})>[];
      for (final span in linkSpans) {
        final relStart = math.max(0, span.start - chunkOffset);
        final relEnd = math.min(lyricLine.length, span.end - chunkOffset);
        if (relEnd > relStart) {
          overlapping.add((start: relStart, end: relEnd, uri: span.uri));
        }
      }
      if (overlapping.isEmpty) {
        _writeTextLine(
          lyricLine,
          x: BandMolePdfExporter.marginX,
          y: baselineY,
          font: 'F3',
          size: 10.0,
          gray: 0.0,
        );
      } else {
        const charWidth = 6.0; // Exact Courier 10pt advance (0.600 * 10)
        var col = 0;
        for (final span in overlapping) {
          if (span.start > col) {
            final plain = lyricLine.substring(col, span.start);
            _writeTextLine(
              plain,
              x: BandMolePdfExporter.marginX + col * charWidth,
              y: baselineY,
              font: 'F3',
              size: 10.0,
              gray: 0.0,
            );
          }
          final linkText = lyricLine.substring(span.start, span.end);
          final x1 = BandMolePdfExporter.marginX + span.start * charWidth;
          final x2 = BandMolePdfExporter.marginX + span.end * charWidth;
          _writeStyledTextSpan(
            linkText,
            x: x1,
            y: baselineY,
            font: 'F3',
            size: 10.0,
            gray: 0.0,
            isLink: true,
          );
          _drawDecorationRule(
            x1: x1,
            x2: x2,
            y: baselineY - 1.5,
            isLink: true,
            gray: 0.0,
          );
          _current.annotations.add(
            _PdfLinkAnnotation(
              x1: x1,
              y1: baselineY - 2.0,
              x2: x2,
              y2: baselineY + 11.0,
              uri: span.uri,
            ),
          );
          col = span.end;
        }
        if (col < lyricLine.length) {
          _writeTextLine(
            lyricLine.substring(col),
            x: BandMolePdfExporter.marginX + col * charWidth,
            y: baselineY,
            font: 'F3',
            size: 10.0,
            gray: 0.0,
          );
        }
      }
      _cursorY -= 13.5;
    } else {
      _cursorY -= 3.0;
    }
  }

  void drawChordDiagramRow(
    List<SongChordDefinition> definitions, {
    required bool leftHanded,
  }) {
    const cellW = 76.0;
    const cellH = 74.0;
    final perRow = (BandMolePdfExporter.contentWidth / cellW).floor().clamp(1, 7);

    for (var start = 0; start < definitions.length; start += perRow) {
      ensureSpace(cellH + 8);
      final rowEnd = math.min(definitions.length, start + perRow);
      for (var i = start; i < rowEnd; i++) {
        final col = i - start;
        final x = BandMolePdfExporter.marginX + col * cellW;
        final def = definitions[i];
        if (def.frets.isEmpty && def.keys.isNotEmpty) {
          _drawKeyboardBox(def, x, _cursorY);
        } else {
          _drawFretboardBox(def, x, _cursorY, leftHanded: leftHanded);
        }
      }
      _cursorY -= cellH + 8;
    }
  }

  void _drawFretboardBox(
    SongChordDefinition def,
    double x,
    double topY, {
    required bool leftHanded,
  }) {
    if (def.frets.isEmpty) return;
    final buf = _current.buffer;
    _writeTextLine(
      def.label,
      x: x + 4,
      y: topY - 10,
      font: 'F2',
      size: 9.5,
      gray: 0.0,
    );
    final stringCount = math.min(def.frets.length, 7);
    var maxRelFret = 5;
    for (var s = 0; s < stringCount; s++) {
      final parsed = int.tryParse(def.frets[s].trim());
      if (parsed != null && parsed > maxRelFret) {
        maxRelFret = parsed.clamp(5, 7);
      }
    }
    const gridW = 50.0;
    const gridH = 44.0;
    final fretRows = maxRelFret;
    final left = x + 12;
    final gridTop = topY - 22;
    final stringStep = stringCount <= 1 ? 0.0 : gridW / (stringCount - 1);
    final fretStep = gridH / fretRows;

    // Nut or base-fret label
    if (def.baseFret <= 1) {
      buf.writeln(
        '0 G 1.8 w ${left.toStringAsFixed(1)} ${gridTop.toStringAsFixed(1)} m '
        '${(left + gridW).toStringAsFixed(1)} ${gridTop.toStringAsFixed(1)} l S',
      );
    } else {
      _writeTextLine(
        '${def.baseFret}fr',
        x: x,
        y: gridTop - 9,
        font: 'F1',
        size: 7,
        gray: 0.3,
      );
    }

    // Strings & fret wires
    buf.writeln('0.35 G 0.6 w');
    for (var s = 0; s < stringCount; s++) {
      final sx = left + s * stringStep;
      buf.writeln(
        '${sx.toStringAsFixed(1)} ${gridTop.toStringAsFixed(1)} m '
        '${sx.toStringAsFixed(1)} ${(gridTop - gridH).toStringAsFixed(1)} l S',
      );
    }
    for (var f = 0; f <= fretRows; f++) {
      final fy = gridTop - f * fretStep;
      buf.writeln(
        '${left.toStringAsFixed(1)} ${fy.toStringAsFixed(1)} m '
        '${(left + gridW).toStringAsFixed(1)} ${fy.toStringAsFixed(1)} l S',
      );
    }

    // Finger dots / open / mute markers
    for (var s = 0; s < stringCount; s++) {
      final displayIdx = leftHanded ? (stringCount - 1 - s) : s;
      final sx = left + displayIdx * stringStep;
      final raw = def.frets[s].trim().toLowerCase();
      if (raw == 'x' || raw == 'n' || raw == '-1') {
        _writeTextLine('x', x: sx - 2, y: gridTop + 3, font: 'F1', size: 7);
      } else {
        final fret = int.tryParse(raw);
        if (fret == 0) {
          _writeTextLine('o', x: sx - 2, y: gridTop + 3, font: 'F1', size: 7);
        } else if (fret != null && fret >= 1 && fret <= fretRows) {
          final cy = gridTop - (fret - 0.5) * fretStep;
          _fillCircle(sx, cy, 2.8);
        }
      }
    }
    buf.writeln('0 G 0 g');
  }

  void _drawKeyboardBox(SongChordDefinition def, double x, double topY) {
    final buf = _current.buffer;
    _writeTextLine(
      def.label,
      x: x + 4,
      y: topY - 10,
      font: 'F2',
      size: 9.5,
      gray: 0.0,
    );
    final isTwoOctave = def.keys.any((k) => k >= 12);
    final octaves = isTwoOctave ? 2 : 1;
    final whiteCount = 7 * octaves;
    final keyW = isTwoOctave ? 4.8 : 9.0;
    const keyH = 38.0;
    final left = x + 4;
    final bottom = topY - 18 - keyH;
    final activeKeys = isTwoOctave
        ? def.keys.map((k) => k % 24).toSet()
        : def.keys.map((k) => k % 12).toSet();
    const whitePcs = <int>[0, 2, 4, 5, 7, 9, 11];
    const blackSpecs = <({int pc, double offset})>[
      (pc: 1, offset: 0.65),
      (pc: 3, offset: 1.65),
      (pc: 6, offset: 3.65),
      (pc: 8, offset: 4.65),
      (pc: 10, offset: 5.65),
    ];

    for (var i = 0; i < whiteCount; i++) {
      final oct = i ~/ 7;
      final noteIdx = oct * 12 + whitePcs[i % 7];
      final kx = left + i * keyW;
      final active = activeKeys.contains(noteIdx);
      buf.writeln(
        '${active ? '0.68' : '1.0'} g 0.3 G 0.5 w '
        '${kx.toStringAsFixed(1)} ${bottom.toStringAsFixed(1)} '
        '${keyW.toStringAsFixed(1)} ${keyH.toStringAsFixed(1)} re B',
      );
    }
    for (var oct = 0; oct < octaves; oct++) {
      for (final b in blackSpecs) {
        final noteIdx = oct * 12 + b.pc;
        final bx = left + (oct * 7 + b.offset) * keyW;
        final active = activeKeys.contains(noteIdx);
        final bw = keyW * 0.68;
        final bh = keyH * 0.62;
        final by = bottom + keyH * 0.38;
        buf.writeln(
          '0.12 g '
          '${bx.toStringAsFixed(1)} ${by.toStringAsFixed(1)} '
          '${bw.toStringAsFixed(1)} ${bh.toStringAsFixed(1)} re f',
        );
        if (active) {
          buf.writeln('1.0 g');
          final cx = bx + bw / 2;
          final cy = by + 5.5;
          final r = isTwoOctave ? 1.3 : 1.9;
          buf.writeln(
            '${(cx - r).toStringAsFixed(1)} ${(cy - r).toStringAsFixed(1)} '
            '${(r * 2).toStringAsFixed(1)} ${(r * 2).toStringAsFixed(1)} re f',
          );
        }
      }
    }
    buf.writeln('0 G 0 g');
  }

  void _fillCircle(double cx, double cy, double r) {
    final k = r * 0.5523;
    final buf = _current.buffer;
    buf.writeln('0 g');
    buf.writeln('${(cx + r).toStringAsFixed(2)} ${cy.toStringAsFixed(2)} m');
    buf.writeln(
      '${(cx + r).toStringAsFixed(2)} ${(cy + k).toStringAsFixed(2)} '
      '${(cx + k).toStringAsFixed(2)} ${(cy + r).toStringAsFixed(2)} '
      '${cx.toStringAsFixed(2)} ${(cy + r).toStringAsFixed(2)} c',
    );
    buf.writeln(
      '${(cx - k).toStringAsFixed(2)} ${(cy + r).toStringAsFixed(2)} '
      '${(cx - r).toStringAsFixed(2)} ${(cy + k).toStringAsFixed(2)} '
      '${(cx - r).toStringAsFixed(2)} ${cy.toStringAsFixed(2)} c',
    );
    buf.writeln(
      '${(cx - r).toStringAsFixed(2)} ${(cy - k).toStringAsFixed(2)} '
      '${(cx - k).toStringAsFixed(2)} ${(cy - r).toStringAsFixed(2)} '
      '${cx.toStringAsFixed(2)} ${(cy - r).toStringAsFixed(2)} c',
    );
    buf.writeln(
      '${(cx + k).toStringAsFixed(2)} ${(cy - r).toStringAsFixed(2)} '
      '${(cx + r).toStringAsFixed(2)} ${(cy - k).toStringAsFixed(2)} '
      '${(cx + r).toStringAsFixed(2)} ${cy.toStringAsFixed(2)} c f',
    );
  }

  void _writeTextLine(
    String text, {
    required double x,
    required double y,
    required String font,
    required double size,
    double gray = 0.0,
    StringBuffer? target,
  }) {
    final out = target ?? _current.buffer;
    final escaped = _escapePdfText(text);
    out.writeln(
      'BT /$font ${size.toStringAsFixed(1)} Tf ${gray.toStringAsFixed(2)} g '
      '1 0 0 1 ${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} Tm ($escaped) Tj ET',
    );
  }

  void _writeStyledTextSpan(
    String text, {
    required double x,
    required double y,
    required String font,
    required double size,
    required double gray,
    int? colourArgb,
    bool isLink = false,
  }) {
    final escaped = _escapePdfText(text);
    final colorOp = _fillColorOp(
      isLink: isLink,
      colourArgb: colourArgb,
      gray: gray,
    );
    _current.buffer.writeln(
      'BT /$font ${size.toStringAsFixed(1)} Tf $colorOp '
      '1 0 0 1 ${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} Tm ($escaped) Tj ET 0 g',
    );
  }

  void _drawDecorationRule({
    required double x1,
    required double x2,
    required double y,
    required bool isLink,
    required double gray,
    int? colourArgb,
  }) {
    final strokeOp = _strokeColorOp(
      isLink: isLink,
      colourArgb: colourArgb,
      gray: gray,
    );
    _current.buffer.writeln(
      '$strokeOp 0.6 w ${x1.toStringAsFixed(1)} ${y.toStringAsFixed(1)} m '
      '${x2.toStringAsFixed(1)} ${y.toStringAsFixed(1)} l S 0 G',
    );
  }

  static String _fillColorOp({
    required bool isLink,
    required double gray,
    int? colourArgb,
  }) {
    if (isLink) return '0.08 0.34 0.72 rg';
    if (colourArgb != null) {
      final r = ((colourArgb >> 16) & 0xFF) / 255.0;
      final g = ((colourArgb >> 8) & 0xFF) / 255.0;
      final b = (colourArgb & 0xFF) / 255.0;
      return '${r.toStringAsFixed(2)} ${g.toStringAsFixed(2)} ${b.toStringAsFixed(2)} rg';
    }
    return '${gray.toStringAsFixed(2)} g';
  }

  static String _strokeColorOp({
    required bool isLink,
    required double gray,
    int? colourArgb,
  }) {
    if (isLink) return '0.08 0.34 0.72 RG';
    if (colourArgb != null) {
      final r = ((colourArgb >> 16) & 0xFF) / 255.0;
      final g = ((colourArgb >> 8) & 0xFF) / 255.0;
      final b = (colourArgb & 0xFF) / 255.0;
      return '${r.toStringAsFixed(2)} ${g.toStringAsFixed(2)} ${b.toStringAsFixed(2)} RG';
    }
    return '${gray.toStringAsFixed(2)} G';
  }

  static String _resolveRunFont(
    SongMarkupRun run, {
    required String baseFont,
  }) {
    final baseBold = baseFont == 'F2' || baseFont == 'F6';
    final baseItalic = baseFont == 'F5' || baseFont == 'F6';
    final isBold = baseBold || run.bold;
    final isItalic = baseItalic || run.italic;
    if (isBold && isItalic) return 'F6';
    if (isBold) return 'F2';
    if (isItalic) return 'F5';
    return 'F1';
  }

  static double _measureTextWidth(
    String text, {
    required String font,
    required double size,
  }) {
    if (text.isEmpty) return 0.0;
    if (font == 'F3' || font == 'F4') {
      return text.length * size * 0.600;
    }
    final boldScale = (font == 'F2' || font == 'F6') ? 1.04 : 1.0;
    var units = 0.0;
    for (final code in text.codeUnits) {
      if (code == 0x20) {
        units += 0.278;
      } else if (code == 0x69 ||
          code == 0x6C ||
          code == 0x49 ||
          code == 0x21 ||
          code == 0x2E ||
          code == 0x2C ||
          code == 0x3A ||
          code == 0x3B ||
          code == 0x27 ||
          code == 0x7C) {
        units += 0.278;
      } else if (code == 0x66 ||
          code == 0x6A ||
          code == 0x72 ||
          code == 0x74 ||
          code == 0x28 ||
          code == 0x29 ||
          code == 0x5B ||
          code == 0x5D ||
          code == 0x2F ||
          code == 0x2D) {
        units += 0.333;
      } else if (code == 0x6D ||
          code == 0x77 ||
          code == 0x4D ||
          code == 0x57 ||
          code == 0x40 ||
          code == 0x25) {
        units += 0.833;
      } else if (code >= 0x41 && code <= 0x5A) {
        units += 0.667;
      } else {
        units += 0.556;
      }
    }
    return units * size * boldScale;
  }

  static List<List<_PdfInlineSegment>> _wrapMarkupRuns(
    List<SongMarkupRun> runs, {
    required String baseFont,
    required double size,
    required double maxWidth,
  }) {
    final lines = <List<_PdfInlineSegment>>[];
    var currentLine = <_PdfInlineSegment>[];
    var currentWidth = 0.0;

    void flushLine() {
      lines.add(currentLine);
      currentLine = <_PdfInlineSegment>[];
      currentWidth = 0.0;
    }

    void appendPiece(_PdfInlineSegment piece, double width) {
      if (currentLine.isNotEmpty) {
        final prev = currentLine.last;
        if (prev.font == piece.font &&
            prev.underline == piece.underline &&
            prev.strikethrough == piece.strikethrough &&
            prev.colourArgb == piece.colourArgb &&
            prev.href == piece.href) {
          currentLine[currentLine.length - 1] = _PdfInlineSegment(
            text: prev.text + piece.text,
            font: prev.font,
            underline: prev.underline,
            strikethrough: prev.strikethrough,
            colourArgb: prev.colourArgb,
            href: prev.href,
          );
          currentWidth += width;
          return;
        }
      }
      currentLine.add(piece);
      currentWidth += width;
    }

    final tokenRegex = RegExp(r'\S+|\s+');
    for (final run in runs) {
      final font = _resolveRunFont(run, baseFont: baseFont);
      final normalized = run.text.replaceAll('\r\n', '\n');
      final paragraphs = normalized.split('\n');
      for (var p = 0; p < paragraphs.length; p++) {
        if (p > 0) flushLine();
        final paragraph = paragraphs[p];
        for (final match in tokenRegex.allMatches(paragraph)) {
          final token = match.group(0)!;
          final isWhitespace = token.trim().isEmpty;
          if (isWhitespace && currentLine.isEmpty) continue;
          final tokenWidth = _measureTextWidth(token, font: font, size: size);
          if (!isWhitespace &&
              currentLine.isNotEmpty &&
              currentWidth + tokenWidth > maxWidth) {
            flushLine();
          }
          if (!isWhitespace && tokenWidth > maxWidth) {
            final approxChars = math.max(
              8,
              (maxWidth / (size * 0.62)).floor(),
            );
            for (var i = 0; i < token.length; i += approxChars) {
              if (i > 0) flushLine();
              final chunk = token.substring(
                i,
                math.min(token.length, i + approxChars),
              );
              final chunkWidth = _measureTextWidth(
                chunk,
                font: font,
                size: size,
              );
              appendPiece(
                _PdfInlineSegment(
                  text: chunk,
                  font: font,
                  underline: run.underline,
                  strikethrough: run.strikethrough,
                  colourArgb: run.colourArgb,
                  href: run.href,
                ),
                chunkWidth,
              );
            }
          } else {
            appendPiece(
              _PdfInlineSegment(
                text: token,
                font: font,
                underline: run.underline,
                strikethrough: run.strikethrough,
                colourArgb: run.colourArgb,
                href: run.href,
              ),
              tokenWidth,
            );
          }
        }
      }
    }
    if (currentLine.isNotEmpty || lines.isEmpty) {
      lines.add(currentLine);
    }
    return lines;
  }

  static String _escapePdfUri(String uri) {
    final out = StringBuffer();
    for (final unit in uri.codeUnits) {
      if (unit == 0x28 || unit == 0x29 || unit == 0x5C) {
        out
          ..write('\\')
          ..writeCharCode(unit);
      } else if (unit >= 0x21 && unit <= 0x7E) {
        out.writeCharCode(unit);
      }
    }
    return out.toString();
  }

  static List<String> _wrapText(String text, int maxChars) {
    final limit = math.max(12, maxChars);
    final lines = <String>[];
    for (final rawParagraph in text.replaceAll('\r\n', '\n').split('\n')) {
      final words = rawParagraph.trim().split(RegExp(r'\s+'));
      if (words.isEmpty || (words.length == 1 && words.first.isEmpty)) {
        lines.add('');
        continue;
      }
      final current = StringBuffer();
      for (final word in words) {
        if (word.isEmpty) continue;
        if (word.length > limit) {
          if (current.isNotEmpty) {
            lines.add(current.toString());
            current.clear();
          }
          for (var i = 0; i < word.length; i += limit) {
            lines.add(word.substring(i, math.min(word.length, i + limit)));
          }
          continue;
        }
        if (current.isEmpty) {
          current.write(word);
        } else if (current.length + 1 + word.length <= limit) {
          current
            ..write(' ')
            ..write(word);
        } else {
          lines.add(current.toString());
          current
            ..clear()
            ..write(word);
        }
      }
      if (current.isNotEmpty) {
        lines.add(current.toString());
      }
    }
    return lines.isEmpty ? const <String>[''] : lines;
  }

  static String _escapePdfText(String raw) {
    final sanitized = raw
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2014', '-')
        .replaceAll('\u2026', '...')
        .replaceAll('\u2192', '->')
        .replaceAll('\u2022', '*')
        .replaceAll('\u00B7', '|')
        .replaceAll('\u266D', 'b')
        .replaceAll('\u266F', '#')
        .replaceAll('\u266E', '')
        .replaceAll('\u00F8', 'm7b5')
        .replaceAll('\u2205', 'm7b5')
        .replaceAll('\u0394', 'maj7')
        .replaceAll('\u25B3', 'maj7');
    final out = StringBuffer();
    for (final unit in sanitized.codeUnits) {
      if (unit == 0x28 || unit == 0x29 || unit == 0x5C) {
        out
          ..write('\\')
          ..writeCharCode(unit);
      } else if (unit >= 0x20 && unit <= 0x7E) {
        out.writeCharCode(unit);
      } else if (unit >= 0xA0 && unit <= 0xFF) {
        out
          ..write('\\')
          ..write(unit.toRadixString(8).padLeft(3, '0'));
      } else if (unit == 0x20AC) {
        out.write(r'\200');
      } else {
        out.write(' ');
      }
    }
    return out.toString();
  }

  Uint8List build() {
    if (_pages.isEmpty) addPage();
    final totalPages = _pages.length;

    // Objects:
    // 1: Catalog
    // 2: Pages
    // 3..8: Fonts F1..F6 (WinAnsiEncoding for full Latin-1 / European accents)
    // For each page i (0..totalPages-1):
    //   pageObjId, contentObjId, followed by optional Link annotation objects
    final objects = <String>[];
    final pageIds = <int>[];
    final contentIds = <int>[];
    final pageAnnotIds = <List<int>>[];
    var nextObjId = 9;
    for (var i = 0; i < totalPages; i++) {
      pageIds.add(nextObjId++);
      contentIds.add(nextObjId++);
      final annotCount = _pages[i].annotations.length;
      pageAnnotIds.add(<int>[
        for (var a = 0; a < annotCount; a++) nextObjId++,
      ]);
    }

    objects.add('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
    objects.add(
      '2 0 obj\n<< /Type /Pages /Kids [${pageIds.map((id) => '$id 0 R').join(' ')}] /Count $totalPages >>\nendobj\n',
    );
    objects.add(
      '3 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>\nendobj\n',
    );
    objects.add(
      '4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>\nendobj\n',
    );
    objects.add(
      '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Courier /Encoding /WinAnsiEncoding >>\nendobj\n',
    );
    objects.add(
      '6 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Courier-Bold /Encoding /WinAnsiEncoding >>\nendobj\n',
    );
    objects.add(
      '7 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Oblique /Encoding /WinAnsiEncoding >>\nendobj\n',
    );
    objects.add(
      '8 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-BoldOblique /Encoding /WinAnsiEncoding >>\nendobj\n',
    );

    for (var i = 0; i < totalPages; i++) {
      final page = _pages[i];
      final streamBuf = StringBuffer(page.buffer.toString());
      if (page.runningHeader != null && page.runningHeader!.isNotEmpty) {
        _writeTextLine(
          page.runningHeader!,
          x: BandMolePdfExporter.marginX,
          y: BandMolePdfExporter.pageHeight - 28,
          font: 'F1',
          size: 8.5,
          gray: 0.45,
          target: streamBuf,
        );
      }
      _writeTextLine(
        'BandMole  |  Page ${i + 1} of $totalPages',
        x: BandMolePdfExporter.marginX,
        y: 26,
        font: 'F1',
        size: 8.5,
        gray: 0.45,
        target: streamBuf,
      );

      final streamStr = streamBuf.toString();
      final streamLen = latin1.encode(streamStr).length;
      final pageObjId = pageIds[i];
      final contentObjId = contentIds[i];
      final annotIds = pageAnnotIds[i];
      final annotsEntry = annotIds.isEmpty
          ? ''
          : '/Annots [${annotIds.map((id) => '$id 0 R').join(' ')}] ';

      objects.add(
        '$pageObjId 0 obj\n'
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${BandMolePdfExporter.pageWidth.toInt()} ${BandMolePdfExporter.pageHeight.toInt()}] '
        '/Resources << /Font << /F1 3 0 R /F2 4 0 R /F3 5 0 R /F4 6 0 R /F5 7 0 R /F6 8 0 R >> >> '
        '$annotsEntry/Contents $contentObjId 0 R >>\nendobj\n',
      );
      objects.add(
        '$contentObjId 0 obj\n<< /Length $streamLen >>\nstream\n$streamStr\nendstream\nendobj\n',
      );
      for (var a = 0; a < page.annotations.length; a++) {
        final annot = page.annotations[a];
        final annotId = annotIds[a];
        objects.add(
          '$annotId 0 obj\n'
          '<< /Type /Annot /Subtype /Link '
          '/Rect [${annot.x1.toStringAsFixed(1)} ${annot.y1.toStringAsFixed(1)} '
          '${annot.x2.toStringAsFixed(1)} ${annot.y2.toStringAsFixed(1)}] '
          '/Border [0 0 0] '
          '/A << /Type /Action /S /URI /URI (${_escapePdfUri(annot.uri)}) >> >>\n'
          'endobj\n',
        );
      }
    }

    final bytes = BytesBuilder();
    bytes.add(latin1.encode('%PDF-1.4\n'));
    final offsets = <int>[0];
    for (final obj in objects) {
      offsets.add(bytes.length);
      bytes.add(latin1.encode(obj));
    }

    final xrefOffset = bytes.length;
    final xref = StringBuffer()
      ..writeln('xref')
      ..writeln('0 ${objects.length + 1}')
      ..writeln('0000000000 65535 f ');
    for (var i = 1; i < offsets.length; i++) {
      xref.writeln('${offsets[i].toString().padLeft(10, '0')} 00000 n ');
    }
    xref
      ..writeln('trailer')
      ..writeln('<< /Size ${objects.length + 1} /Root 1 0 R >>')
      ..writeln('startxref')
      ..writeln('$xrefOffset')
      ..writeln('%%EOF');
    bytes.add(latin1.encode(xref.toString()));
    return bytes.toBytes();
  }
}
