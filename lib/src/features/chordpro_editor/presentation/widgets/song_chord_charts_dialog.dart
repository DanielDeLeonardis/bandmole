import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_name_formatter.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_diagram_widget.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/instrument_l10n.dart';
import 'package:flutter/material.dart';

/// Resolved chord entry produced by scanning a [ChordProDocument]'s used chords.
class ScannedSongChordEntry {
  const ScannedSongChordEntry({
    required this.chordName,
    required this.alreadyDefined,
    required this.charts,
  });

  final String chordName;
  final bool alreadyDefined;
  final List<ChordChart> charts;

  bool get hasChart => charts.isNotEmpty;
}

/// Pure-Dart helpers for scanning chords in a ChordPro song and inserting
/// `{define: ...}` directives cleanly into the song's header block.
class SongChordChartScanner {
  const SongChordChartScanner._();

  static const Set<String> _headerDirectiveNames = <String>{
    'title',
    't',
    'subtitle',
    'st',
    'sorttitle',
    'artist',
    'composer',
    'lyricist',
    'arranger',
    'album',
    'year',
    'copyright',
    'key',
    'capo',
    'tempo',
    'time',
    'duration',
    'meta',
    'define',
    'chord',
    'tuning',
    'scroll_speed',
    'x_scroll_speed',
  };

  /// Returns normalized chord keys that already have a matching `{define}` or
  /// `{chord}` directive in [document] (respecting optional instrument selector
  /// suffixes such as `-ukulele` and scoping to [cursorOffset]'s `{new_song}` slice).
  static Set<String> existingDefinedChordKeys(
    ChordProDocument document, {
    Set<String>? activeSelectors,
    int? cursorOffset,
  }) {
    final slice = _sliceForOffset(document, cursorOffset);
    final keys = <String>{};
    for (final entry in document.directives) {
      if (slice != null &&
          (entry.line < slice.startLine || entry.line > slice.endLine)) {
        continue;
      }
      final parts = entry.normalizedName.split('-');
      final rawName = parts.first;
      if (rawName != 'define' && rawName != 'chord') continue;
      if (parts.length > 1 && activeSelectors != null) {
        final selector = parts.sublist(1).join('-').replaceAll('!', '');
        if (selector.isNotEmpty && !activeSelectors.contains(selector)) {
          continue;
        }
      }
      final value = entry.value?.trim() ?? '';
      if (value.isEmpty) continue;
      final chordToken = value.split(RegExp(r'\s+')).first.trim();
      if (chordToken.isEmpty) continue;
      keys.add(ParsedChord.normalizeChordKey(chordToken));
    }
    return keys;
  }

  static ChordProSongSlice? _sliceForOffset(
    ChordProDocument document,
    int? cursorOffset,
  ) {
    final slices = document.songSlices;
    if (slices.length <= 1 || cursorOffset == null) return null;
    final line = document.lineForOffset(cursorOffset);
    for (final slice in slices) {
      if (line >= slice.startLine && line <= slice.endLine) return slice;
    }
    return slices.first;
  }

  /// Scans [document] (scoped to [cursorOffset]'s active `{new_song}` slice)
  /// for all unique inline `[Chord]` tokens (excluding `[*annotation]` markers)
  /// and resolves voicings for the active instrument and tuning in [chartsState].
  static List<ScannedSongChordEntry> scan({
    required ChordProDocument document,
    required SongChartsState chartsState,
    required ChordChartSearchService searchService,
    int? cursorOffset,
  }) {
    final slice = _sliceForOffset(document, cursorOffset);
    final sliceDoc = slice == null
        ? document
        : ChordProDocument(
            document.lines
                .sublist(slice.startLine, slice.endLine + 1)
                .join(document.lineEnding),
          );
    final existingDefined = existingDefinedChordKeys(
      document,
      activeSelectors: chartsState.instrument.selectorAliases.toSet(),
      cursorOffset: cursorOffset,
    );
    final entries = <ScannedSongChordEntry>[];
    final seenNormalized = <String>{};

    for (final rawChord in sliceDoc.usedChords) {
      final trimmed = rawChord.trim();
      if (trimmed.isEmpty || trimmed.startsWith('*')) continue;
      final normalized = ParsedChord.normalizeChordKey(trimmed);
      if (!seenNormalized.add(normalized)) continue;

      final response = searchService.search(
        instrument: chartsState.instrument,
        tuning: chartsState.activeTuning,
        query: trimmed,
      );

      // Prefer exact/normalized matches; put saved favorites first.
      final ordered = <ChordChart>[
        ...response.charts.where(
          (chart) => chartsState.isFavorite(chart),
        ),
        ...response.charts.where(
          (chart) => !chartsState.isFavorite(chart),
        ),
      ];

      entries.add(
        ScannedSongChordEntry(
          chordName: trimmed,
          alreadyDefined: existingDefined.contains(normalized),
          charts: ordered.take(6).toList(growable: false),
        ),
      );
    }
    return entries;
  }

  /// Inserts [defines] into [text] cleanly after the leading metadata /
  /// existing `{define}` header block of the active `{new_song}` slice,
  /// replacing matching `{define}` directives in place and preserving any
  /// leading UTF-8 BOM (`\uFEFF`) and [lineEnding].
  static String insertDefinesIntoSong({
    required String text,
    required List<String> defines,
    required String lineEnding,
    int? cursorOffset,
  }) {
    final cleaned = defines
        .map((d) => d.trim())
        .where((d) => d.isNotEmpty)
        .toList(growable: false);
    if (cleaned.isEmpty) return text;

    final hasBom = text.startsWith('\uFEFF');
    final body = hasBom ? text.substring(1) : text;
    final adjustedCursor = cursorOffset == null
        ? null
        : (hasBom ? (cursorOffset - 1).clamp(0, body.length) : cursorOffset);

    final doc = ChordProDocument(body);
    final slice = _sliceForOffset(doc, adjustedCursor);
    final sliceStartLine = slice?.startLine ?? 0;
    final sliceEndLine = slice?.endLine ?? (doc.lines.length - 1);
    final lines = List<String>.from(doc.lines);
    final directivePattern = RegExp(
      r'^\s*\{([A-Za-z_][\w-]*!?)(?:(?::\s*|\s+)(.*?))?\}\s*$',
    );

    // Replace existing matching `{define: <chord> ...}` lines in place to avoid duplicates.
    final incomingByKey = <String, String>{};
    final orderedIncoming = <({String key, String line})>[];
    for (final def in cleaned) {
      final m = directivePattern.firstMatch(def);
      final rawVal = m?.group(2)?.trim() ?? '';
      final tok = rawVal.split(RegExp(r'\s+')).first.trim();
      final key = tok.isEmpty ? def : ParsedChord.normalizeChordKey(tok);
      incomingByKey[key] = def;
      orderedIncoming.add((key: key, line: def));
    }

    final replacedKeys = <String>{};
    for (var i = sliceStartLine; i <= sliceEndLine && i < lines.length; i++) {
      final m = directivePattern.firstMatch(lines[i].trim());
      if (m == null) continue;
      final base = m.group(1)!.toLowerCase();
      if (base != 'define') continue;
      final val = m.group(2)?.trim() ?? '';
      final tok = val.split(RegExp(r'\s+')).first.trim();
      if (tok.isEmpty) continue;
      final key = ParsedChord.normalizeChordKey(tok);
      final replacement = incomingByKey[key];
      if (replacement != null && replacedKeys.add(key)) {
        lines[i] = replacement;
      }
    }

    final toInsert = orderedIncoming
        .where((item) => !replacedKeys.contains(item.key))
        .map((item) => item.line)
        .toList(growable: false);

    if (toInsert.isEmpty) {
      final rebuilt = lines.join(lineEnding);
      return hasBom ? '\uFEFF$rebuilt' : rebuilt;
    }

    final workingText = lines.join(lineEnding);
    final workingDoc = ChordProDocument(workingText);
    var lastHeaderLine = -1;
    final scanStart = sliceStartLine == 0 ? 0 : sliceStartLine + 1;
    for (var i = scanStart; i <= sliceEndLine && i < lines.length; i++) {
      final trimmed = lines[i].trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) {
        continue;
      }
      final match = directivePattern.firstMatch(trimmed);
      if (match == null) break;
      final baseName = match.group(1)!.toLowerCase().split('-').first;
      if (_headerDirectiveNames.contains(baseName)) {
        lastHeaderLine = i;
        continue;
      }
      break;
    }

    final insertLineIndex = lastHeaderLine >= 0
        ? lastHeaderLine + 1
        : scanStart;
    final insertOffset = workingDoc.offsetForLine(insertLineIndex);
    final block = toInsert.join(lineEnding);

    String result;
    if (workingText.isEmpty) {
      result = '$block$lineEnding';
    } else if (insertOffset >= workingText.length) {
      final needsLeadingBreak =
          !workingText.endsWith('\n') && !workingText.endsWith('\r');
      result =
          '$workingText${needsLeadingBreak ? lineEnding : ''}$block$lineEnding';
    } else {
      result = workingText.replaceRange(
        insertOffset,
        insertOffset,
        '$block$lineEnding',
      );
    }
    return hasBom ? '\uFEFF$result' : result;
  }
}

/// Dialog that scans the open ChordPro song for all chords used, previews the
/// resolved diagrams for the active instrument & tuning, lets the user pick
/// voicings and toggle individual or all chords, and returns the selected
/// `{define: ...}` directives to insert.
class SongChordChartsDialog extends StatefulWidget {
  const SongChordChartsDialog({
    super.key,
    required this.entries,
    required this.chartsState,
    required this.l10n,
  });

  final List<ScannedSongChordEntry> entries;
  final SongChartsState chartsState;
  final AppLocalizations l10n;

  @override
  State<SongChordChartsDialog> createState() => _SongChordChartsDialogState();
}

class _SongChordChartsDialogState extends State<SongChordChartsDialog> {
  late final Set<String> _selectedChords;
  final Map<String, int> _voicingIndices = <String, int>{};

  @override
  void initState() {
    super.initState();
    // Default to selecting all missing chords that have a playable chart.
    _selectedChords = widget.entries
        .where((e) => e.hasChart && !e.alreadyDefined)
        .map((e) => e.chordName)
        .toSet();
  }

  ChordChart? _activeChartFor(ScannedSongChordEntry entry) {
    if (!entry.hasChart) return null;
    final idx = (_voicingIndices[entry.chordName] ?? 0).clamp(
      0,
      entry.charts.length - 1,
    );
    return entry.charts[idx];
  }

  void _selectMissing() {
    setState(() {
      _selectedChords
        ..clear()
        ..addAll(
          widget.entries
              .where((e) => e.hasChart && !e.alreadyDefined)
              .map((e) => e.chordName),
        );
    });
  }

  void _selectAll() {
    setState(() {
      _selectedChords
        ..clear()
        ..addAll(
          widget.entries.where((e) => e.hasChart).map((e) => e.chordName),
        );
    });
  }

  void _clearSelection() {
    setState(() => _selectedChords.clear());
  }

  void _submit() {
    final defines = <String>[];
    for (final entry in widget.entries) {
      if (!_selectedChords.contains(entry.chordName)) continue;
      final chart = _activeChartFor(entry);
      if (chart == null) continue;
      defines.add(chart.toChordProDefine());
    }
    Navigator.of(context).pop(defines);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final entries = widget.entries;
    final instrumentLabel = localizedInstrumentName(
      l10n,
      widget.chartsState.instrument,
    );
    final tuningLabel = widget.chartsState.activeTuning.name;

    return Dialog(
      key: const ValueKey<String>('song_chord_charts_dialog'),
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.editorScanChordsDialogTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.chartsClose,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                entries.isEmpty
                    ? l10n.editorScanChordsEmpty
                    : l10n.editorScanChordsSubtitle(
                        entries.length,
                        instrumentLabel,
                        tuningLabel,
                      ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              if (entries.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    TextButton.icon(
                      key: const ValueKey<String>(
                        'scan_chords_select_missing',
                      ),
                      onPressed: _selectMissing,
                      icon: const Icon(Icons.playlist_add_check, size: 18),
                      label: Text(l10n.editorScanChordsSelectMissing),
                    ),
                    TextButton.icon(
                      key: const ValueKey<String>('scan_chords_select_all'),
                      onPressed: _selectAll,
                      icon: const Icon(Icons.done_all, size: 18),
                      label: Text(l10n.editorScanChordsSelectAll),
                    ),
                    TextButton.icon(
                      key: const ValueKey<String>('scan_chords_clear'),
                      onPressed: _clearSelection,
                      icon: const Icon(Icons.deselect, size: 18),
                      label: Text(l10n.editorScanChordsClearSelection),
                    ),
                  ],
                ),
                const Divider(height: 8),
                Expanded(
                  child: ListView.separated(
                    key: const ValueKey<String>('scan_chords_list'),
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      final chart = _activeChartFor(entry);
                      final selected = _selectedChords.contains(
                        entry.chordName,
                      );
                      final voicingIdx = _voicingIndices[entry.chordName] ?? 0;
                      final fullName = ChordNameFormatter.fullNameForSymbol(
                        entry.chordName,
                      );

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Checkbox(
                                key: ValueKey<String>(
                                  'scan_chord_checkbox_${entry.chordName}',
                                ),
                                value: selected,
                                onChanged: entry.hasChart
                                    ? (value) {
                                        setState(() {
                                          if (value == true) {
                                            _selectedChords.add(
                                              entry.chordName,
                                            );
                                          } else {
                                            _selectedChords.remove(
                                              entry.chordName,
                                            );
                                          }
                                        });
                                      }
                                    : null,
                              ),
                              if (chart != null) ...[
                                SizedBox(
                                  width: chart.isKeyboard ? 120 : 88,
                                  height: chart.isKeyboard ? 68 : 98,
                                  child: FittedBox(
                                    fit: BoxFit.contain,
                                    child: ChordDiagramWidget(
                                      chart: chart,
                                      leftHanded: widget.chartsState.leftHanded,
                                      showFingers: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          entry.chordName,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        if (fullName.isNotEmpty)
                                          Text(
                                            fullName,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color: cs.onSurfaceVariant,
                                                ),
                                          ),
                                        if (entry.alreadyDefined)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: cs.secondaryContainer,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              l10n.editorScanChordsAlreadyDefined,
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                    color: cs
                                                        .onSecondaryContainer,
                                                  ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    if (chart == null)
                                      Text(
                                        l10n.editorScanChordsNoChartFound,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: cs.error,
                                            ),
                                      )
                                    else ...[
                                      Text(
                                        chart.toChordProDefine(),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              fontFamily: 'monospace',
                                              color: cs.onSurfaceVariant,
                                            ),
                                      ),
                                      if (entry.charts.length > 1)
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              key: ValueKey<String>(
                                                'scan_chord_prev_${entry.chordName}',
                                              ),
                                              tooltip:
                                                  l10n.editorScanChordsPrevVoicing,
                                              visualDensity:
                                                  VisualDensity.compact,
                                              icon: const Icon(
                                                Icons.chevron_left,
                                                size: 18,
                                              ),
                                              onPressed: () {
                                                setState(() {
                                                  _voicingIndices[entry
                                                      .chordName] = (voicingIdx -
                                                          1 +
                                                          entry.charts.length) %
                                                      entry.charts.length;
                                                });
                                              },
                                            ),
                                            Text(
                                              '${voicingIdx + 1}/${entry.charts.length}',
                                              style: theme.textTheme.labelSmall,
                                            ),
                                            IconButton(
                                              key: ValueKey<String>(
                                                'scan_chord_next_${entry.chordName}',
                                              ),
                                              tooltip:
                                                  l10n.editorScanChordsNextVoicing,
                                              visualDensity:
                                                  VisualDensity.compact,
                                              icon: const Icon(
                                                Icons.chevron_right,
                                                size: 18,
                                              ),
                                              onPressed: () {
                                                setState(() {
                                                  _voicingIndices[entry
                                                      .chordName] = (voicingIdx +
                                                          1) %
                                                      entry.charts.length;
                                                });
                                              },
                                            ),
                                          ],
                                        ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ] else
                const Spacer(),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 6,
                children: [
                  TextButton(
                    key: const ValueKey<String>('scan_chords_cancel_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel),
                  ),
                  if (entries.isNotEmpty)
                    FilledButton(
                      key: const ValueKey<String>('scan_chords_apply_button'),
                      onPressed: _selectedChords.isEmpty ? null : _submit,
                      child: Text(
                        l10n.editorScanChordsAddSelected(
                          _selectedChords.length,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
