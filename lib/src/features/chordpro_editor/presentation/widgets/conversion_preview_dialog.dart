import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/text_to_chordpro_converter.dart';
import 'package:flutter/material.dart';

/// Interactive review dialog shown before replacing a plain-text buffer with
/// converted ChordPro 6.101 markup.
///
/// Lets the user toggle individual deterministic heuristics, inspect live
/// diff-highlighted before/after previews, and jump directly to flagged
/// ambiguous lines before clicking **Apply Conversion**.
class ConversionPreviewDialog extends StatefulWidget {
  const ConversionPreviewDialog({
    super.key,
    required this.sourceText,
    required this.l10n,
  });

  final String sourceText;
  final AppLocalizations l10n;

  @override
  State<ConversionPreviewDialog> createState() =>
      _ConversionPreviewDialogState();
}

class _ConversionPreviewDialogState extends State<ConversionPreviewDialog> {
  static final RegExp _lineSplitRegExp = RegExp(r'\r\n|\r|\n');

  late final TextToChordProConversionSummary _baseline;
  late final List<String> _sourceLines;
  late final Set<String> _sourceLineSet;
  final ScrollController _beforeScrollController = ScrollController();

  TextToChordProOptions _options = const TextToChordProOptions();
  late TextToChordProConversionSummary _current;
  bool _showConverted = true;
  int? _focusedAmbiguousLine;

  @override
  void initState() {
    super.initState();
    _sourceLines = widget.sourceText.split(_lineSplitRegExp);
    _sourceLineSet = _sourceLines.toSet();
    _baseline = TextToChordProConverter.convert(
      widget.sourceText,
      options: _options,
    );
    _current = _baseline;
  }

  @override
  void dispose() {
    _beforeScrollController.dispose();
    super.dispose();
  }

  void _updateOptions(TextToChordProOptions next) {
    setState(() {
      _options = next;
      _current = TextToChordProConverter.convert(
        widget.sourceText,
        options: next,
      );
    });
  }

  void _jumpToAmbiguousLine(int lineNumber) {
    setState(() {
      _focusedAmbiguousLine = lineNumber;
      _showConverted = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_beforeScrollController.hasClients) return;
      final estimatedOffset = ((lineNumber - 1) * 18.0).clamp(
        0.0,
        _beforeScrollController.position.maxScrollExtent,
      );
      _beforeScrollController.animateTo(
        estimatedOffset,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  String _formatAmbiguousLineList(List<int> lines) {
    if (lines.length <= 6) return lines.join(', ');
    return '${lines.take(6).join(', ')}...';
  }

  String _formatItemPreview(List<String> items) {
    if (items.length <= 5) return items.join(', ');
    return '${items.take(5).join(', ')} (+${items.length - 5})';
  }

  TextSpan _buildOriginalSpan(TextStyle baseStyle, ColorScheme cs) {
    final ambiguousSet = _current.ambiguousLines.toSet();
    final children = <InlineSpan>[];
    for (var i = 0; i < _sourceLines.length; i++) {
      final lineNumber = i + 1;
      final isAmbiguous = ambiguousSet.contains(lineNumber);
      final isFocused = _focusedAmbiguousLine == lineNumber;
      final suffix = i + 1 < _sourceLines.length ? '\n' : '';
      children.add(
        TextSpan(
          text: '${_sourceLines[i]}$suffix',
          style: isAmbiguous
              ? baseStyle.copyWith(
                  backgroundColor: isFocused
                      ? cs.tertiaryContainer
                      : cs.secondaryContainer,
                  color: isFocused
                      ? cs.onTertiaryContainer
                      : cs.onSecondaryContainer,
                  fontWeight: isFocused ? FontWeight.w700 : FontWeight.w500,
                )
              : baseStyle,
        ),
      );
    }
    return TextSpan(style: baseStyle, children: children);
  }

  TextSpan _buildConvertedSpan(TextStyle baseStyle, ColorScheme cs) {
    final convertedLines = _current.document.text.split(_lineSplitRegExp);
    final children = <InlineSpan>[];
    for (var i = 0; i < convertedLines.length; i++) {
      final line = convertedLines[i];
      final trimmed = line.trim();
      final isChanged = !_sourceLineSet.contains(line);
      final suffix = i + 1 < convertedLines.length ? '\n' : '';
      TextStyle lineStyle = baseStyle;
      if (isChanged && trimmed.isNotEmpty) {
        if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
          lineStyle = baseStyle.copyWith(
            color: cs.primary,
            fontWeight: FontWeight.w700,
            backgroundColor: cs.primaryContainer.withValues(alpha: 0.35),
          );
        } else if (trimmed.contains('[')) {
          lineStyle = baseStyle.copyWith(
            color: cs.tertiary,
            backgroundColor: cs.tertiaryContainer.withValues(alpha: 0.25),
          );
        }
      }
      children.add(TextSpan(text: '$line$suffix', style: lineStyle));
    }
    return TextSpan(style: baseStyle, children: children);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final codeStyle =
        theme.textTheme.bodySmall?.copyWith(
          fontFamily: 'monospace',
          height: 1.4,
        ) ??
        const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.4);

    final baselineChordCount =
        _baseline.chordLinesConverted + _baseline.gridBlocksWrapped;
    final categoryChecks = <Widget>[
      if (_baseline.metadataHeadersConverted.isNotEmpty)
        FilterChip(
          key: const ValueKey<String>('conversion_toggle_metadata'),
          selected: _options.convertMetadataHeaders,
          label: Text(
            '${l10n.conversionCategoryMetadata(_baseline.metadataHeadersConverted.length)}: ${_formatItemPreview(_baseline.metadataHeadersConverted)}',
          ),
          onSelected: (value) =>
              _updateOptions(_options.copyWith(convertMetadataHeaders: value)),
        ),
      if (_baseline.chordDefinitionsConverted.isNotEmpty)
        FilterChip(
          key: const ValueKey<String>('conversion_toggle_chord_defs'),
          selected: _options.convertChordDefinitions,
          label: Text(
            '${l10n.conversionCategoryChordDefs(_baseline.chordDefinitionsConverted.length)}: ${_formatItemPreview(_baseline.chordDefinitionsConverted)}',
          ),
          onSelected: (value) =>
              _updateOptions(_options.copyWith(convertChordDefinitions: value)),
        ),
      if (_baseline.sectionsWrapped.isNotEmpty)
        FilterChip(
          key: const ValueKey<String>('conversion_toggle_sections'),
          selected: _options.wrapSections,
          label: Text(
            '${l10n.conversionCategorySections(_baseline.sectionsWrapped.length)}: ${_formatItemPreview(_baseline.sectionsWrapped)}',
          ),
          onSelected: (value) =>
              _updateOptions(_options.copyWith(wrapSections: value)),
        ),
      if (_baseline.tablatureBlocksWrapped > 0)
        FilterChip(
          key: const ValueKey<String>('conversion_toggle_tablature'),
          selected: _options.wrapTablature,
          label: Text(
            l10n.conversionCategoryTablature(_baseline.tablatureBlocksWrapped),
          ),
          onSelected: (value) =>
              _updateOptions(_options.copyWith(wrapTablature: value)),
        ),
      if (baselineChordCount > 0)
        FilterChip(
          key: const ValueKey<String>('conversion_toggle_chords'),
          selected: _options.convertChords,
          label: Text(l10n.conversionCategoryChords(baselineChordCount)),
          onSelected: (value) =>
              _updateOptions(_options.copyWith(convertChords: value)),
        ),
    ];

    Widget buildCodePane({
      required Key paneKey,
      required String heading,
      required TextSpan span,
      ScrollController? controller,
    }) {
      return Container(
        key: paneKey,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: cs.outlineVariant),
        ),
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              heading,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: SingleChildScrollView(
                controller: controller,
                child: SelectableText.rich(span),
              ),
            ),
          ],
        ),
      );
    }

    final beforeSpan = _buildOriginalSpan(codeStyle, cs);
    final afterSpan = _buildConvertedSpan(codeStyle, cs);

    return Dialog(
      key: const ValueKey<String>('conversion_preview_dialog'),
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880, maxHeight: 680),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide =
                constraints.maxWidth >= 640 && constraints.maxHeight >= 380;
            final isShort = constraints.maxHeight < 340;

            final summarySection = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.conversionPreviewSubtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                if (categoryChecks.isNotEmpty)
                  Wrap(spacing: 6, runSpacing: 6, children: categoryChecks)
                else
                  Text(
                    l10n.conversionNoChangesDetected,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontStyle: FontStyle.italic,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                if (_current.ambiguousLines.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    key: const ValueKey<String>('conversion_ambiguous_banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: cs.secondaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 16,
                              color: cs.onSecondaryContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.conversionAmbiguousNotice(
                                  _current.ambiguousLines.length,
                                  _formatAmbiguousLineList(
                                    _current.ambiguousLines,
                                  ),
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: cs.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: _current.ambiguousLines
                              .take(6)
                              .map(
                                (lineNum) => ActionChip(
                                  key: ValueKey<String>(
                                    'conversion_jump_ambiguous_$lineNum',
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  label: Text(l10n.editorLine(lineNum)),
                                  tooltip: l10n.charCheckJumpToLine(lineNum),
                                  onPressed: () =>
                                      _jumpToAmbiguousLine(lineNum),
                                ),
                              )
                              .toList(growable: false),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );

            final modeToggle = SegmentedButton<bool>(
              key: const ValueKey<String>('conversion_preview_mode_toggle'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment<bool>(
                  value: false,
                  label: Text(
                    l10n.conversionTabBefore,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment<bool>(
                  value: true,
                  label: Text(
                    l10n.conversionTabAfter,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selected: <bool>{_showConverted},
              onSelectionChanged: (s) =>
                  setState(() => _showConverted = s.first),
            );

            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.conversionPreviewTitle,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.cancel,
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (isShort)
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            summarySection,
                            const SizedBox(height: 8),
                            modeToggle,
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 160,
                              child: buildCodePane(
                                paneKey: ValueKey<String>(
                                  _showConverted
                                      ? 'conversion_preview_after'
                                      : 'conversion_preview_before',
                                ),
                                heading: _showConverted
                                    ? l10n.conversionTabAfter
                                    : l10n.conversionTabBefore,
                                span: _showConverted ? afterSpan : beforeSpan,
                                controller: _showConverted
                                    ? null
                                    : _beforeScrollController,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else ...[
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * 0.34,
                      ),
                      child: SingleChildScrollView(child: summarySection),
                    ),
                    const SizedBox(height: 10),
                    if (isWide)
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: buildCodePane(
                                paneKey: const ValueKey<String>(
                                  'conversion_preview_before',
                                ),
                                heading: l10n.conversionTabBefore,
                                span: beforeSpan,
                                controller: _beforeScrollController,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: buildCodePane(
                                paneKey: const ValueKey<String>(
                                  'conversion_preview_after',
                                ),
                                heading: l10n.conversionTabAfter,
                                span: afterSpan,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      modeToggle,
                      const SizedBox(height: 8),
                      Expanded(
                        child: buildCodePane(
                          paneKey: ValueKey<String>(
                            _showConverted
                                ? 'conversion_preview_after'
                                : 'conversion_preview_before',
                          ),
                          heading: _showConverted
                              ? l10n.conversionTabAfter
                              : l10n.conversionTabBefore,
                          span: _showConverted ? afterSpan : beforeSpan,
                          controller: _showConverted
                              ? null
                              : _beforeScrollController,
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        key: const ValueKey<String>('conversion_cancel_button'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(l10n.cancel),
                      ),
                      FilledButton(
                        key: const ValueKey<String>('conversion_apply_button'),
                        onPressed: () => Navigator.of(context).pop(_current),
                        child: Text(l10n.conversionApplyAction),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
