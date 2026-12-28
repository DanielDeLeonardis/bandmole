import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/theme/app_typography.dart';
import 'package:bandmole/src/core/widgets/fretboard_diagram_painter.dart';
import 'package:bandmole/src/core/widgets/keyboard_diagram_painter.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_inline_markup.dart';
import 'package:flutter/material.dart';

typedef SongAssetImageLoader = Future<Uint8List?> Function(String relativePath);

const double _largeScreenMinWidth = 960.0;
const double _extraWideScreenMinWidth = 1500.0;
const double _contentMaxWidth = 1440.0;

class SongTextRenderer extends StatelessWidget {
  const SongTextRenderer({
    super.key,
    required this.song,
    required this.fontSize,
    this.allowMultiColumnLayout = true,
    this.leftHanded = false,
    this.onChordTap,
    this.onLinkTap,
    this.imageLoader,
  });

  final SongFormattingResult song;
  final double fontSize;
  final bool allowMultiColumnLayout;
  final bool leftHanded;
  final ValueChanged<String>? onChordTap;
  final ValueChanged<String>? onLinkTap;
  final SongAssetImageLoader? imageLoader;

  @override
  Widget build(BuildContext context) {
    final allSongs = song.allSongs;
    if (allSongs.length == 1) {
      return _SingleSongDocument(
        song: allSongs.first,
        fontSize: fontSize,
        allowMultiColumnLayout: allowMultiColumnLayout,
        leftHanded: leftHanded,
        onChordTap: onChordTap,
        onLinkTap: onLinkTap,
        imageLoader: imageLoader,
      );
    }

    return Column(
      key: const ValueKey<String>('song_text_renderer_multi_song'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < allSongs.length; i++) ...[
          if (i > 0)
            const Divider(
              key: ValueKey<String>('song_break_pageBreak'),
              height: 28,
              thickness: 1.5,
            ),
          _SingleSongDocument(
            key: ValueKey<String>('song_document_$i'),
            song: allSongs[i],
            fontSize: fontSize,
            allowMultiColumnLayout: allowMultiColumnLayout,
            leftHanded: leftHanded,
            onChordTap: onChordTap,
            onLinkTap: onLinkTap,
            imageLoader: imageLoader,
          ),
        ],
      ],
    );
  }
}

class _SingleSongDocument extends StatelessWidget {
  const _SingleSongDocument({
    super.key,
    required this.song,
    required this.fontSize,
    required this.allowMultiColumnLayout,
    required this.leftHanded,
    this.onChordTap,
    this.onLinkTap,
    this.imageLoader,
  });

  final SongFormattingResult song;
  final double fontSize;
  final bool allowMultiColumnLayout;
  final bool leftHanded;
  final ValueChanged<String>? onChordTap;
  final ValueChanged<String>? onLinkTap;
  final SongAssetImageLoader? imageLoader;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final baseBodyStyle = AppTypography.monospaceStyle(
      base: theme.textTheme.bodyMedium,
      fontSize: fontSize,
      height: 1.45,
    );
    final bodyStyle = baseBodyStyle.copyWith(
      fontFamily: song.textFont ?? baseBodyStyle.fontFamily,
      fontSize: song.textSize?.resolve(fontSize) ?? fontSize,
      color: song.textColourArgb != null
          ? Color(song.textColourArgb!)
          : baseBodyStyle.color,
    );
    final chordStyle = baseBodyStyle.copyWith(
      fontFamily: song.chordFont ?? baseBodyStyle.fontFamily,
      fontSize: song.chordSize?.resolve(fontSize) ?? fontSize,
      color: song.chordColourArgb != null
          ? Color(song.chordColourArgb!)
          : theme.colorScheme.primary,
      fontWeight: FontWeight.w700,
      height: 1.1,
    );
    final tabStyle = baseBodyStyle.copyWith(
      fontFamily: song.tabFont ?? baseBodyStyle.fontFamily,
      fontSize: song.tabSize?.resolve(fontSize) ?? fontSize,
      color: song.tabColourArgb != null
          ? Color(song.tabColourArgb!)
          : baseBodyStyle.color,
    );
    final gridStyle = baseBodyStyle.copyWith(
      fontFamily: song.gridFont ?? baseBodyStyle.fontFamily,
      fontSize: song.gridSize?.resolve(fontSize) ?? fontSize,
      color: song.gridColourArgb != null
          ? Color(song.gridColourArgb!)
          : baseBodyStyle.color,
    );
    final footerStyle = baseBodyStyle.copyWith(
      fontFamily: song.footerFont ?? baseBodyStyle.fontFamily,
      fontSize: song.footerSize?.resolve(fontSize) ?? (fontSize * 0.8),
      color: song.footerColourArgb != null
          ? Color(song.footerColourArgb!)
          : theme.colorScheme.onSurfaceVariant,
    );
    final sectionStyle =
        theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ) ??
        const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.6);
    final titleStyle = sectionStyle.copyWith(
      fontFamily: song.titleFont ?? sectionStyle.fontFamily,
      fontSize: song.titleSize?.resolve(28.0) ?? 28.0,
      color: song.titleColourArgb != null
          ? Color(song.titleColourArgb!)
          : sectionStyle.color,
    );

    if (!song.hasRichFormatting) {
      return Text(song.rawText, style: bodyStyle);
    }

    final summaryDiagrams = song.diagramsPlacement == SongDiagramsPlacement.none
        ? const <SongChordDefinition>[]
        : song.chordDefinitions
              .where((definition) => definition.hasDiagram)
              .toList(growable: false);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wideLayout =
            allowMultiColumnLayout &&
            constraints.maxWidth >= _largeScreenMinWidth;
        final requestedColumns = song.columns;
        final columnCount = requestedColumns != null && allowMultiColumnLayout
            ? requestedColumns.clamp(1, 3)
            : allowMultiColumnLayout &&
                  constraints.maxWidth >= _extraWideScreenMinWidth
            ? 3
            : 2;
        final placeDiagramsRight =
            song.diagramsPlacement == SongDiagramsPlacement.right &&
            summaryDiagrams.isNotEmpty &&
            constraints.maxWidth >= 600;
        final placeDiagramsBottom =
            (song.diagramsPlacement == SongDiagramsPlacement.bottom ||
                (song.diagramsPlacement == SongDiagramsPlacement.right &&
                    !placeDiagramsRight)) &&
            summaryDiagrams.isNotEmpty;
        final sectionsBody = wideLayout
            ? _WideSongLayout(
                key: const ValueKey<String>('song_text_renderer_wide_layout'),
                song: song,
                bodyStyle: bodyStyle,
                chordStyle: chordStyle,
                sectionStyle: sectionStyle,
                tabStyle: tabStyle,
                gridStyle: gridStyle,
                columnCount: columnCount,
                leftHanded: leftHanded,
                onChordTap: onChordTap,
                onLinkTap: onLinkTap,
                imageLoader: imageLoader,
              )
            : _NarrowSongLayout(
                key: const ValueKey<String>('song_text_renderer_narrow_layout'),
                song: song,
                bodyStyle: bodyStyle,
                chordStyle: chordStyle,
                sectionStyle: sectionStyle,
                tabStyle: tabStyle,
                gridStyle: gridStyle,
                leftHanded: leftHanded,
                onChordTap: onChordTap,
                onLinkTap: onLinkTap,
                imageLoader: imageLoader,
              );
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SongHeader(
                    song: song,
                    titleStyle: titleStyle,
                    bodyStyle: bodyStyle,
                    leftHanded: leftHanded,
                    onLinkTap: onLinkTap,
                    topDiagrams:
                        song.diagramsPlacement == SongDiagramsPlacement.top
                        ? summaryDiagrams
                        : const <SongChordDefinition>[],
                  ),
                  const SizedBox(height: 16),
                  if (placeDiagramsRight)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: sectionsBody),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 172,
                          child: _ChordDiagramWrap(
                            key: const ValueKey<String>(
                              'song_text_renderer_right_diagrams',
                            ),
                            definitions: summaryDiagrams,
                            leftHanded: leftHanded,
                          ),
                        ),
                      ],
                    )
                  else
                    sectionsBody,
                  if (placeDiagramsBottom) ...[
                    const SizedBox(height: 16),
                    _ChordDiagramWrap(
                      key: const ValueKey<String>(
                        'song_text_renderer_bottom_diagrams',
                      ),
                      definitions: summaryDiagrams,
                      leftHanded: leftHanded,
                    ),
                  ],
                  if (song.copyright != null &&
                      song.copyright!.trim().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      song.copyright!,
                      key: const ValueKey<String>('song_text_renderer_footer'),
                      style: footerStyle,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SongHeader extends StatelessWidget {
  const _SongHeader({
    required this.song,
    required this.titleStyle,
    required this.bodyStyle,
    required this.topDiagrams,
    this.leftHanded = false,
    this.onLinkTap,
  });

  final SongFormattingResult song;
  final TextStyle titleStyle;
  final TextStyle bodyStyle;
  final List<SongChordDefinition> topDiagrams;
  final bool leftHanded;
  final ValueChanged<String>? onLinkTap;

  @override
  Widget build(BuildContext context) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        EnglishAppLocalizations();
    final metadata = <Widget>[];
    void addChip(String label, String? value, {bool emphasized = false}) {
      if (value != null && value.trim().isNotEmpty) {
        metadata.add(
          _MetadataChip(label: label, value: value, emphasized: emphasized),
        );
      }
    }

    addChip(l10n.metaKey, song.key, emphasized: true);
    addChip(l10n.metaCapo, song.capo?.toString(), emphasized: true);
    addChip(l10n.metaTempo, song.tempo, emphasized: true);
    addChip(l10n.metaTime, song.time, emphasized: true);
    addChip(
      l10n.metaArtist,
      song.artists.isNotEmpty ? song.artists.join(', ') : song.artist,
    );
    addChip(l10n.metaAlbum, song.album);
    addChip(l10n.metaYear, song.year);
    addChip(
      l10n.metaComposer,
      song.composers.isNotEmpty ? song.composers.join(', ') : null,
    );
    addChip(
      l10n.metaLyricist,
      song.lyricists.isNotEmpty ? song.lyricists.join(', ') : null,
    );
    addChip(
      l10n.metaArranger,
      song.arrangers.isNotEmpty ? song.arrangers.join(', ') : null,
    );
    addChip(l10n.metaDuration, song.duration);

    final subtitlesToShow = song.subtitles.isNotEmpty
        ? song.subtitles
        : song.subtitle != null
        ? <String>[song.subtitle!]
        : const <String>[];

    final alignMode = song.titlesAlignment?.trim().toLowerCase();
    final crossAxis = alignMode == 'center' || alignMode == 'centre'
        ? CrossAxisAlignment.center
        : alignMode == 'right'
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start;
    final textAlign = alignMode == 'center' || alignMode == 'centre'
        ? TextAlign.center
        : alignMode == 'right'
        ? TextAlign.end
        : TextAlign.start;
    final wrapAlign = alignMode == 'center' || alignMode == 'centre'
        ? WrapAlignment.center
        : alignMode == 'right'
        ? WrapAlignment.end
        : WrapAlignment.start;

    return Column(
      crossAxisAlignment: crossAxis,
      children: [
        if (song.title != null)
          Text(song.title!, style: titleStyle, textAlign: textAlign),
        for (final subtitle in subtitlesToShow) ...[
          const SizedBox(height: 4),
          _buildStyledText(
            context,
            subtitle,
            bodyStyle.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: textAlign,
            onLinkTap: onLinkTap,
          ),
        ],
        if (metadata.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            alignment: wrapAlign,
            spacing: 6,
            runSpacing: 6,
            children: metadata,
          ),
        ],
        if (topDiagrams.isNotEmpty) ...[
          const SizedBox(height: 16),
          _ChordDiagramWrap(definitions: topDiagrams, leftHanded: leftHanded),
        ],
      ],
    );
  }
}

class _ChordDiagramWrap extends StatelessWidget {
  const _ChordDiagramWrap({
    super.key,
    required this.definitions,
    this.leftHanded = false,
  });

  final List<SongChordDefinition> definitions;
  final bool leftHanded;

  @override
  Widget build(BuildContext context) {
    final nameCounts = <String, int>{};
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: definitions
          .map((definition) {
            final count = (nameCounts[definition.name] ?? 0) + 1;
            nameCounts[definition.name] = count;
            final cardKey = count == 1
                ? 'chord-diagram-${definition.name}'
                : 'chord-diagram-${definition.name}-$count';
            return _ChordDiagramCard(
              cardKey: cardKey,
              definition: definition,
              leftHanded: leftHanded,
            );
          })
          .toList(growable: false),
    );
  }
}

class _MetadataChip extends StatelessWidget {
  const _MetadataChip({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final bg = emphasized ? cs.secondaryContainer : cs.surfaceContainerHigh;
    final border = emphasized
        ? cs.primary.withValues(alpha: 0.35)
        : cs.outlineVariant.withValues(alpha: 0.7);
    final fg = emphasized ? cs.onSecondaryContainer : cs.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Text(
        '$label: $value',
        style:
            theme.textTheme.labelSmall?.copyWith(
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w600,
              color: fg,
            ) ??
            TextStyle(
              fontSize: 12,
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w600,
              color: fg,
            ),
      ),
    );
  }
}

class _ChordDiagramCard extends StatelessWidget {
  const _ChordDiagramCard({
    required this.definition,
    this.leftHanded = false,
    this.cardKey,
  });

  final SongChordDefinition definition;
  final bool leftHanded;
  final String? cardKey;

  List<int> _parseRelativeFrets(List<String> rawFrets) {
    return rawFrets
        .map((raw) {
          final value = raw.trim().toLowerCase();
          if (value.isEmpty || value == 'x' || value == 'n' || value == '-1') {
            return -1;
          }
          if (value == '0') return 0;
          return int.tryParse(value) ?? -1;
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle =
        theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700) ??
        const TextStyle(fontWeight: FontWeight.w700);
    final isKeyboard = definition.frets.isEmpty && definition.keys.isNotEmpty;

    return Container(
      key: ValueKey<String>(cardKey ?? 'chord-diagram-${definition.name}'),
      width: 156,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(definition.label, style: titleStyle),
          const SizedBox(height: 8),
          SizedBox(
            width: 144,
            height: isKeyboard ? 96 : 176,
            child: CustomPaint(
              painter: isKeyboard
                  ? KeyboardDiagramPainter(
                      keys: definition.keys,
                      lineColor: theme.colorScheme.outline,
                      activeColor: theme.colorScheme.primary,
                      onActiveColor: theme.colorScheme.onPrimary,
                      preferFlats:
                          definition.label.contains('b') ||
                          definition.label.contains('♭'),
                    )
                  : FretboardDiagramPainter(
                      spec: FretboardDiagramSpec(
                        relativeFrets: _parseRelativeFrets(definition.frets),
                        baseFret: definition.baseFret,
                        fingers: definition.fingers,
                        barres: definition.barres
                            .map(
                              (barre) => FretboardBarreSpec(
                                relativeFret: barre.relativeFret,
                                startString: barre.startString,
                                endString: barre.endString,
                              ),
                            )
                            .toList(growable: false),
                        leftHanded: leftHanded,
                      ),
                      showFingers: true,
                      lineColor: theme.colorScheme.outline,
                      noteColor: theme.colorScheme.primary,
                      onNoteColor: theme.colorScheme.onPrimary,
                      mutedTextColor: theme.colorScheme.onSurfaceVariant,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NarrowSongLayout extends StatelessWidget {
  const _NarrowSongLayout({
    super.key,
    required this.song,
    required this.bodyStyle,
    required this.chordStyle,
    required this.sectionStyle,
    required this.tabStyle,
    required this.gridStyle,
    this.leftHanded = false,
    this.onChordTap,
    this.onLinkTap,
    this.imageLoader,
  });

  final SongFormattingResult song;
  final TextStyle bodyStyle;
  final TextStyle chordStyle;
  final TextStyle sectionStyle;
  final TextStyle tabStyle;
  final TextStyle gridStyle;
  final bool leftHanded;
  final ValueChanged<String>? onChordTap;
  final ValueChanged<String>? onLinkTap;
  final SongAssetImageLoader? imageLoader;

  @override
  Widget build(BuildContext context) {
    final sectionSpacing = ((bodyStyle.fontSize ?? 18.0) * 1.9).clamp(
      30.0,
      48.0,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < song.sections.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i == song.sections.length - 1 ? 12.0 : sectionSpacing,
            ),
            child: _SongSectionView(
              section: song.sections[i],
              bodyStyle: bodyStyle,
              chordStyle: chordStyle,
              sectionStyle: sectionStyle,
              tabStyle: tabStyle,
              gridStyle: gridStyle,
              leftHanded: leftHanded,
              onChordTap: onChordTap,
              onLinkTap: onLinkTap,
              imageLoader: imageLoader,
            ),
          ),
      ],
    );
  }
}

class _WideSongLayout extends StatelessWidget {
  const _WideSongLayout({
    super.key,
    required this.song,
    required this.bodyStyle,
    required this.chordStyle,
    required this.sectionStyle,
    required this.tabStyle,
    required this.gridStyle,
    required this.columnCount,
    this.leftHanded = false,
    this.onChordTap,
    this.onLinkTap,
    this.imageLoader,
  });

  final SongFormattingResult song;
  final TextStyle bodyStyle;
  final TextStyle chordStyle;
  final TextStyle sectionStyle;
  final TextStyle tabStyle;
  final TextStyle gridStyle;
  final int columnCount;
  final bool leftHanded;
  final ValueChanged<String>? onChordTap;
  final ValueChanged<String>? onLinkTap;
  final SongAssetImageLoader? imageLoader;

  @override
  Widget build(BuildContext context) {
    final explicitColumns = _splitSectionsByExplicitColumnBreaks(
      song.sections,
      maxColumns: columnCount.clamp(1, 3),
    );
    if (explicitColumns != null && explicitColumns.length > 1) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < explicitColumns.length; index++) ...[
            Expanded(
              child: _SectionColumn(
                key: ValueKey<String>('song_wide_column_$index'),
                sections: explicitColumns[index],
                bodyStyle: bodyStyle,
                chordStyle: chordStyle,
                sectionStyle: sectionStyle,
                tabStyle: tabStyle,
                gridStyle: gridStyle,
                leftHanded: leftHanded,
                onChordTap: onChordTap,
                onLinkTap: onLinkTap,
                imageLoader: imageLoader,
              ),
            ),
            if (index != explicitColumns.length - 1) const SizedBox(width: 24),
          ],
        ],
      );
    }

    if (song.sections.length <= 1) {
      return _NarrowSongLayout(
        song: song,
        bodyStyle: bodyStyle,
        chordStyle: chordStyle,
        sectionStyle: sectionStyle,
        tabStyle: tabStyle,
        gridStyle: gridStyle,
        leftHanded: leftHanded,
        onChordTap: onChordTap,
        onLinkTap: onLinkTap,
        imageLoader: imageLoader,
      );
    }

    final actualColumnCount = columnCount > song.sections.length
        ? song.sections.length
        : columnCount;
    if (actualColumnCount <= 1) {
      return _NarrowSongLayout(
        song: song,
        bodyStyle: bodyStyle,
        chordStyle: chordStyle,
        sectionStyle: sectionStyle,
        tabStyle: tabStyle,
        gridStyle: gridStyle,
        leftHanded: leftHanded,
        onChordTap: onChordTap,
        onLinkTap: onLinkTap,
        imageLoader: imageLoader,
      );
    }

    final columns = _splitSectionsIntoColumns(song.sections, actualColumnCount);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < columns.length; index++) ...[
          Expanded(
            child: _SectionColumn(
              key: ValueKey<String>('song_wide_column_$index'),
              sections: columns[index],
              bodyStyle: bodyStyle,
              chordStyle: chordStyle,
              sectionStyle: sectionStyle,
              tabStyle: tabStyle,
              gridStyle: gridStyle,
              leftHanded: leftHanded,
              onChordTap: onChordTap,
              onLinkTap: onLinkTap,
              imageLoader: imageLoader,
            ),
          ),
          if (index != columns.length - 1) const SizedBox(width: 24),
        ],
      ],
    );
  }
}

List<List<SongSection>>? _splitSectionsByExplicitColumnBreaks(
  List<SongSection> sections, {
  required int maxColumns,
}) {
  final hasBreak = sections.any(
    (s) => s.lines.any((l) => l.style == SongLineStyle.columnBreak),
  );
  if (!hasBreak) return null;

  final buckets = <List<SongSection>>[<SongSection>[]];
  for (final section in sections) {
    final containsBreak = section.lines.any(
      (l) => l.style == SongLineStyle.columnBreak,
    );
    if (!containsBreak) {
      buckets.last.add(section);
      continue;
    }
    var pendingLines = <SongLine>[];
    var isFirstChunk = true;
    for (final line in section.lines) {
      if (line.style == SongLineStyle.columnBreak) {
        if (pendingLines.isNotEmpty) {
          buckets.last.add(
            SongSection(
              type: section.type,
              label: isFirstChunk ? section.label : null,
              isDefaultLabel: isFirstChunk ? section.isDefaultLabel : false,
              lines: pendingLines,
            ),
          );
          pendingLines = <SongLine>[];
          isFirstChunk = false;
        }
        if (buckets.length < maxColumns) {
          buckets.add(<SongSection>[]);
        } else {
          // Exceeds maxColumns; preserve divider inside the last column.
          pendingLines.add(line);
        }
      } else {
        pendingLines.add(line);
      }
    }
    if (pendingLines.isNotEmpty) {
      buckets.last.add(
        SongSection(
          type: section.type,
          label: isFirstChunk ? section.label : null,
          isDefaultLabel: isFirstChunk ? section.isDefaultLabel : false,
          lines: pendingLines,
        ),
      );
    }
  }
  return buckets.where((b) => b.isNotEmpty).toList(growable: false);
}

List<List<SongSection>> _splitSectionsIntoColumns(
  List<SongSection> sections,
  int columnCount,
) {
  final columns = <List<SongSection>>[];
  final baseSize = sections.length ~/ columnCount;
  final remainder = sections.length % columnCount;
  var startIndex = 0;

  for (var columnIndex = 0; columnIndex < columnCount; columnIndex++) {
    final chunkSize = baseSize + (columnIndex < remainder ? 1 : 0);
    final endIndex = startIndex + chunkSize;
    columns.add(sections.sublist(startIndex, endIndex));
    startIndex = endIndex;
  }

  return columns;
}

class _SectionColumn extends StatelessWidget {
  const _SectionColumn({
    super.key,
    required this.sections,
    required this.bodyStyle,
    required this.chordStyle,
    required this.sectionStyle,
    required this.tabStyle,
    required this.gridStyle,
    this.leftHanded = false,
    this.onChordTap,
    this.onLinkTap,
    this.imageLoader,
  });

  final List<SongSection> sections;
  final TextStyle bodyStyle;
  final TextStyle chordStyle;
  final TextStyle sectionStyle;
  final TextStyle tabStyle;
  final TextStyle gridStyle;
  final bool leftHanded;
  final ValueChanged<String>? onChordTap;
  final ValueChanged<String>? onLinkTap;
  final SongAssetImageLoader? imageLoader;

  @override
  Widget build(BuildContext context) {
    final sectionSpacing = ((bodyStyle.fontSize ?? 18.0) * 1.9).clamp(
      30.0,
      48.0,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sections.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i == sections.length - 1 ? 12.0 : sectionSpacing,
            ),
            child: _SongSectionView(
              section: sections[i],
              bodyStyle: bodyStyle,
              chordStyle: chordStyle,
              sectionStyle: sectionStyle,
              tabStyle: tabStyle,
              gridStyle: gridStyle,
              leftHanded: leftHanded,
              onChordTap: onChordTap,
              onLinkTap: onLinkTap,
              imageLoader: imageLoader,
            ),
          ),
      ],
    );
  }
}

class _SongSectionView extends StatelessWidget {
  const _SongSectionView({
    required this.section,
    required this.bodyStyle,
    required this.chordStyle,
    required this.sectionStyle,
    required this.tabStyle,
    required this.gridStyle,
    this.leftHanded = false,
    this.onChordTap,
    this.onLinkTap,
    this.imageLoader,
  });

  final SongSection section;
  final TextStyle bodyStyle;
  final TextStyle chordStyle;
  final TextStyle sectionStyle;
  final TextStyle tabStyle;
  final TextStyle gridStyle;
  final bool leftHanded;
  final ValueChanged<String>? onChordTap;
  final ValueChanged<String>? onLinkTap;
  final SongAssetImageLoader? imageLoader;

  String? _resolvedSectionLabel(AppLocalizations l10n) {
    final raw = section.label;
    if (raw == null) return null;
    if (!section.isDefaultLabel) return raw;
    switch (section.type) {
      case SongSectionType.verse:
        return l10n.sectionVerse;
      case SongSectionType.chorus:
        return l10n.sectionChorus;
      case SongSectionType.bridge:
        return l10n.sectionBridge;
      case SongSectionType.intro:
        return l10n.sectionIntro;
      case SongSectionType.outro:
        return l10n.sectionOutro;
      case SongSectionType.tab:
        return l10n.sectionTab;
      case SongSectionType.grid:
        return l10n.sectionGrid;
      case SongSectionType.part:
      case SongSectionType.textblock:
      case SongSectionType.abc:
      case SongSectionType.lilypond:
      case SongSectionType.svg:
      case SongSectionType.freeform:
        return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        EnglishAppLocalizations();
    final theme = Theme.of(context);
    final heading = _resolvedSectionLabel(l10n);

    if (section.type == SongSectionType.abc ||
        section.type == SongSectionType.lilypond ||
        section.type == SongSectionType.svg) {
      final rawSource = section.lines.map((l) => l.plainText).join('\n');
      final svgDoc = section.type == SongSectionType.svg
          ? SimpleSvgParser.tryParse(rawSource)
          : null;
      return Container(
        key: ValueKey<String>('delegated_section_${section.type.name}'),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (heading != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(heading, style: sectionStyle),
              ),
            if (svgDoc != null)
              SizedBox(
                width: svgDoc.width,
                height: svgDoc.height,
                child: CustomPaint(
                  key: const ValueKey<String>('delegated_svg_canvas'),
                  painter: _SimpleSvgPainter(svgDoc),
                ),
              )
            else
              Text(
                rawSource,
                style: tabStyle.copyWith(fontFamily: 'monospace'),
              ),
          ],
        ),
      );
    }

    final effectiveBodyStyle = section.type == SongSectionType.grid
        ? gridStyle
        : section.type == SongSectionType.tab
        ? tabStyle
        : bodyStyle;

    final children = <Widget>[];
    if (heading != null) {
      final isChorus = section.type == SongSectionType.chorus;
      final isBridgeOrPart =
          section.type == SongSectionType.bridge ||
          section.type == SongSectionType.part;
      final pillBg = isChorus
          ? theme.colorScheme.primaryContainer
          : isBridgeOrPart
          ? theme.colorScheme.tertiaryContainer
          : theme.colorScheme.surfaceContainerHighest;
      final pillFg = isChorus
          ? theme.colorScheme.onPrimaryContainer
          : isBridgeOrPart
          ? theme.colorScheme.onTertiaryContainer
          : theme.colorScheme.onSurfaceVariant;
      final pillBorder = isChorus
          ? theme.colorScheme.primary.withValues(alpha: 0.4)
          : isBridgeOrPart
          ? theme.colorScheme.tertiary.withValues(alpha: 0.45)
          : theme.colorScheme.outlineVariant.withValues(alpha: 0.7);
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: pillBorder),
            ),
            child: Text(
              heading,
              style: sectionStyle.copyWith(
                fontSize: 12,
                letterSpacing: 0.8,
                color: pillFg,
              ),
            ),
          ),
        ),
      );
    }

    children.addAll(
      section.lines.map(
        (line) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _SongLineView(
            line: line,
            bodyStyle: effectiveBodyStyle,
            chordStyle: chordStyle,
            leftHanded: leftHanded,
            onChordTap: onChordTap,
            onLinkTap: onLinkTap,
            imageLoader: imageLoader,
          ),
        ),
      ),
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );

    if (section.type == SongSectionType.chorus) {
      return Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withValues(alpha: 0.06),
          borderRadius: const BorderRadius.only(
            topRight: Radius.circular(8),
            bottomRight: Radius.circular(8),
          ),
          border: Border(
            left: BorderSide(color: theme.colorScheme.primary, width: 3),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 10, 4),
        child: content,
      );
    }

    if (section.type == SongSectionType.bridge) {
      return Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.tertiary.withValues(alpha: 0.06),
          borderRadius: const BorderRadius.only(
            topRight: Radius.circular(8),
            bottomRight: Radius.circular(8),
          ),
          border: Border(
            left: BorderSide(color: theme.colorScheme.tertiary, width: 3),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 10, 4),
        child: content,
      );
    }

    return content;
  }
}

class _SimpleSvgPainter extends CustomPainter {
  const _SimpleSvgPainter(this.document);

  final SimpleSvgDocument document;

  @override
  void paint(Canvas canvas, Size size) {
    final vbWidth = document.viewBoxWidth ?? document.width;
    final vbHeight = document.viewBoxHeight ?? document.height;
    final sx = size.width / vbWidth;
    final sy = size.height / vbHeight;
    canvas.save();
    canvas.scale(sx, sy);
    if (document.viewBoxMinX != 0 || document.viewBoxMinY != 0) {
      canvas.translate(-document.viewBoxMinX, -document.viewBoxMinY);
    }
    for (final element in document.elements) {
      if (element.fillArgb != null) {
        final paint = Paint()
          ..style = PaintingStyle.fill
          ..color = Color(element.fillArgb!);
        if (element is SimpleSvgRect) {
          canvas.drawRect(
            Rect.fromLTWH(element.x, element.y, element.width, element.height),
            paint,
          );
        } else if (element is SimpleSvgCircle) {
          canvas.drawCircle(Offset(element.cx, element.cy), element.r, paint);
        }
      }
      if (element.strokeArgb != null) {
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..color = Color(element.strokeArgb!)
          ..strokeWidth = element.strokeWidth;
        if (element is SimpleSvgRect) {
          canvas.drawRect(
            Rect.fromLTWH(element.x, element.y, element.width, element.height),
            paint,
          );
        } else if (element is SimpleSvgCircle) {
          canvas.drawCircle(Offset(element.cx, element.cy), element.r, paint);
        } else if (element is SimpleSvgLine) {
          canvas.drawLine(
            Offset(element.x1, element.y1),
            Offset(element.x2, element.y2),
            paint,
          );
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SimpleSvgPainter oldDelegate) =>
      oldDelegate.document != document;
}

Widget _buildStyledText(
  BuildContext context,
  String text,
  TextStyle baseStyle, {
  TextAlign? textAlign,
  ValueChanged<String>? onLinkTap,
}) {
  if (!SongInlineMarkupParser.hasMarkup(text)) {
    return Text(text, style: baseStyle, textAlign: textAlign);
  }
  final runs = SongInlineMarkupParser.parse(text);
  final baseFontSize = baseStyle.fontSize ?? 18.0;
  final linkAccent = Theme.of(context).colorScheme.primary;
  return Text.rich(
    TextSpan(
      style: baseStyle,
      children: runs
          .map<InlineSpan>((run) {
            final decorations = <TextDecoration>[
              if (run.underline || run.href != null) TextDecoration.underline,
              if (run.strikethrough) TextDecoration.lineThrough,
            ];
            final effectiveSize =
                run.fontSize?.resolve(baseFontSize) ?? baseStyle.fontSize;
            final runColor = run.colourArgb != null
                ? Color(run.colourArgb!)
                : (run.href != null ? linkAccent : baseStyle.color);
            final runStyle = baseStyle.copyWith(
              fontWeight: run.bold ? FontWeight.w700 : baseStyle.fontWeight,
              fontStyle: run.italic ? FontStyle.italic : baseStyle.fontStyle,
              decoration: decorations.isEmpty
                  ? baseStyle.decoration
                  : TextDecoration.combine(decorations),
              decorationColor: run.href != null ? runColor : null,
              color: runColor,
              fontSize: effectiveSize,
            );
            final href = run.href;
            if (href != null) {
              final iconSize = ((effectiveSize ?? baseFontSize) * 0.78).clamp(
                12.0,
                18.0,
              );
              return WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: Tooltip(
                  message: href,
                  child: InkWell(
                    key: ValueKey<String>('song_inline_link_$href'),
                    borderRadius: BorderRadius.circular(4),
                    onTap: onLinkTap == null ? null : () => onLinkTap(href),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: run.text, style: runStyle),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 3),
                                child: Icon(
                                  Icons.open_in_new,
                                  size: iconSize,
                                  color: runColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }
            return TextSpan(text: run.text, style: runStyle);
          })
          .toList(growable: false),
    ),
    textAlign: textAlign,
  );
}

class _SongLineView extends StatelessWidget {
  const _SongLineView({
    required this.line,
    required this.bodyStyle,
    required this.chordStyle,
    this.leftHanded = false,
    this.onChordTap,
    this.onLinkTap,
    this.imageLoader,
  });

  final SongLine line;
  final TextStyle bodyStyle;
  final TextStyle chordStyle;
  final bool leftHanded;
  final ValueChanged<String>? onChordTap;
  final ValueChanged<String>? onLinkTap;
  final SongAssetImageLoader? imageLoader;

  @override
  Widget build(BuildContext context) {
    if (line.inlineChord != null) {
      return _ChordDiagramCard(
        definition: line.inlineChord!,
        leftHanded: leftHanded,
      );
    }

    if (line.style == SongLineStyle.pageBreak ||
        line.style == SongLineStyle.columnBreak) {
      return Divider(
        key: ValueKey<String>('song_break_${line.style.name}'),
        height: 20,
        thickness: line.style == SongLineStyle.pageBreak ? 1.5 : 1.0,
      );
    }

    if (line.style == SongLineStyle.image && line.imagePath != null) {
      return _SongImageView(
        imagePath: line.imagePath!,
        spec: line.imageSpec,
        bodyStyle: bodyStyle,
        imageLoader: imageLoader,
      );
    }

    if (line.isBlank) {
      return const SizedBox(height: 12);
    }

    final effectiveBodyStyle = bodyStyle.copyWith(
      fontFamily: line.textFont ?? bodyStyle.fontFamily,
      fontSize:
          line.textSize?.resolve(bodyStyle.fontSize ?? 18.0) ??
          bodyStyle.fontSize,
      color: line.textColourArgb != null
          ? Color(line.textColourArgb!)
          : bodyStyle.color,
    );

    if (!line.hasChords) {
      if (line.style == SongLineStyle.commentBox) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).colorScheme.outline),
            borderRadius: BorderRadius.circular(4),
          ),
          child: _buildStyledText(
            context,
            line.plainText,
            effectiveBodyStyle,
            onLinkTap: onLinkTap,
          ),
        );
      }
      if (line.style == SongLineStyle.highlight) {
        final cs = Theme.of(context).colorScheme;
        return Container(
          key: const ValueKey<String>('song_highlight_line'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(6),
          ),
          child: _buildStyledText(
            context,
            line.plainText,
            effectiveBodyStyle.copyWith(
              color: cs.onPrimaryContainer,
              fontWeight: FontWeight.w600,
            ),
            onLinkTap: onLinkTap,
          ),
        );
      }
      if (line.style == SongLineStyle.commentItalic) {
        return _buildStyledText(
          context,
          line.plainText,
          effectiveBodyStyle.copyWith(fontStyle: FontStyle.italic),
          onLinkTap: onLinkTap,
        );
      }
      if (line.style == SongLineStyle.comment) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(4),
          ),
          child: _buildStyledText(
            context,
            line.plainText,
            effectiveBodyStyle,
            onLinkTap: onLinkTap,
          ),
        );
      }
      return _buildStyledText(
        context,
        line.plainText,
        effectiveBodyStyle,
        onLinkTap: onLinkTap,
      );
    }

    final effectiveChordStyle = chordStyle.copyWith(
      fontFamily: line.chordFont ?? chordStyle.fontFamily,
      fontSize:
          line.chordSize?.resolve(effectiveBodyStyle.fontSize ?? 18.0) ??
          chordStyle.fontSize,
      color: line.chordColourArgb != null
          ? Color(line.chordColourArgb!)
          : chordStyle.color,
    );

    final hasLyrics = line.segments.any(
      (segment) => segment.lyric.trim().isNotEmpty,
    );

    return Wrap(
      spacing: 0,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: line.segments
          .map(
            (segment) => _ChordLyricSegment(
              segment: segment,
              bodyStyle: effectiveBodyStyle,
              chordStyle: effectiveChordStyle,
              chordOnlyLine: !hasLyrics,
              onChordTap: onChordTap,
              onLinkTap: onLinkTap,
            ),
          )
          .toList(growable: false),
    );
  }
}

class _ChordLyricSegment extends StatelessWidget {
  const _ChordLyricSegment({
    required this.segment,
    required this.bodyStyle,
    required this.chordStyle,
    required this.chordOnlyLine,
    this.onChordTap,
    this.onLinkTap,
  });

  final SongLineSegment segment;
  final TextStyle bodyStyle;
  final TextStyle chordStyle;
  final bool chordOnlyLine;
  final ValueChanged<String>? onChordTap;
  final ValueChanged<String>? onLinkTap;

  Widget _buildChordLabel(String chord) {
    final text = Text(chord, style: chordStyle);
    final callback = onChordTap;
    if (callback == null) return text;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: () => callback(chord),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        child: text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (segment.chord == null || segment.chord!.isEmpty) {
      return _buildStyledText(
        context,
        segment.lyric,
        bodyStyle,
        onLinkTap: onLinkTap,
      );
    }

    if (chordOnlyLine && segment.lyric.trim().isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: _buildChordLabel(segment.chord!),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: _buildChordLabel(segment.chord!),
        ),
        _buildStyledText(
          context,
          segment.lyric,
          bodyStyle,
          onLinkTap: onLinkTap,
        ),
      ],
    );
  }
}

class _SongImageView extends StatefulWidget {
  const _SongImageView({
    required this.imagePath,
    required this.bodyStyle,
    this.spec,
    this.imageLoader,
  });

  final String imagePath;
  final SongImageSpec? spec;
  final TextStyle bodyStyle;
  final SongAssetImageLoader? imageLoader;

  @override
  State<_SongImageView> createState() => _SongImageViewState();
}

class _SongImageViewState extends State<_SongImageView> {
  Future<Uint8List?>? _bytesFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _SongImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath ||
        oldWidget.imageLoader != widget.imageLoader) {
      _load();
    }
  }

  void _load() {
    final loader = widget.imageLoader;
    _bytesFuture = loader == null ? null : loader(widget.imagePath);
  }

  Alignment _alignment() {
    switch (widget.spec?.alignment) {
      case SongImageAlignment.center:
        return Alignment.center;
      case SongImageAlignment.right:
        return Alignment.centerRight;
      case SongImageAlignment.left:
      case null:
        return Alignment.centerLeft;
    }
  }

  Widget _buildFallbackBadge(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: ValueKey<String>('song_image_${widget.imagePath}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.image_outlined,
            size: 18,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              widget.imagePath,
              overflow: TextOverflow.ellipsis,
              style: widget.bodyStyle,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final future = _bytesFuture;
    if (future == null) {
      return Align(
        alignment: _alignment(),
        child: _buildFallbackBadge(context),
      );
    }

    return FutureBuilder<Uint8List?>(
      future: future,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) {
          return Align(
            alignment: _alignment(),
            child: _buildFallbackBadge(context),
          );
        }

        final scale = widget.spec?.scale ?? 1.0;
        if (widget.imagePath.toLowerCase().endsWith('.svg')) {
          final svgDoc = SimpleSvgParser.tryParse(
            utf8.decode(bytes, allowMalformed: true),
          );
          if (svgDoc == null) {
            return Align(
              alignment: _alignment(),
              child: _buildFallbackBadge(context),
            );
          }
          final targetWidth = (widget.spec?.width ?? (svgDoc.width * scale))
              .clamp(24.0, 640.0);
          final aspectRatio = svgDoc.height / svgDoc.width;
          final targetHeight = (targetWidth * aspectRatio).clamp(24.0, 480.0);
          return Align(
            alignment: _alignment(),
            child: SizedBox(
              key: ValueKey<String>('song_image_rendered_${widget.imagePath}'),
              width: targetWidth,
              height: targetHeight,
              child: CustomPaint(painter: _SimpleSvgPainter(svgDoc)),
            ),
          );
        }

        final targetWidth = widget.spec?.width != null
            ? (widget.spec!.width! * scale).clamp(24.0, 1200.0)
            : null;
        return Align(
          alignment: _alignment(),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: targetWidth ?? 640.0,
              maxHeight: 480.0,
            ),
            child: Image.memory(
              bytes,
              key: ValueKey<String>('song_image_rendered_${widget.imagePath}'),
              width: targetWidth,
              scale: targetWidth == null ? (1.0 / scale) : 1.0,
              fit: BoxFit.contain,
              errorBuilder: (context, _, _) => _buildFallbackBadge(context),
            ),
          ),
        );
      },
    );
  }
}
