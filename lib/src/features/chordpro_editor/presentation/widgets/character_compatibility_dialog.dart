import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/theme/app_typography.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/text_compatibility_scanner.dart';
import 'package:flutter/material.dart';

class CharacterCompatibilityDialog extends StatefulWidget {
  const CharacterCompatibilityDialog({
    super.key,
    required this.report,
    required this.l10n,
    this.isReadOnlyPlainText = false,
    this.onJumpToLocation,
  });

  final TextCompatibilityReport report;
  final AppLocalizations l10n;
  final bool isReadOnlyPlainText;
  final void Function(int lineNumber, int column)? onJumpToLocation;

  @override
  State<CharacterCompatibilityDialog> createState() =>
      _CharacterCompatibilityDialogState();
}

sealed class _DialogRow {
  const _DialogRow();
}

class _CategoryHeaderRow extends _DialogRow {
  const _CategoryHeaderRow(this.category, this.issues);
  final TextCompatibilityCategory category;
  final List<TextCompatibilityIssue> issues;
}

class _IssueRow extends _DialogRow {
  const _IssueRow(this.issue);
  final TextCompatibilityIssue issue;
}

class _CharacterCompatibilityDialogState
    extends State<CharacterCompatibilityDialog> {
  late final Set<String> _selectedIds;
  late final List<_DialogRow> _rows;
  final Map<String, String> _customReplacements = <String, String>{};
  final Map<String, TextEditingController> _customControllers =
      <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    _selectedIds = widget.report.issues
        .where((issue) => issue.isSafeAutoFix)
        .map((issue) => issue.id)
        .toSet();
    final grouped = widget.report.issuesByCategory;
    _rows = <_DialogRow>[
      for (final category in TextCompatibilityCategory.values)
        if (grouped.containsKey(category)) ...[
          _CategoryHeaderRow(category, grouped[category]!),
          for (final issue in grouped[category]!) _IssueRow(issue),
        ],
    ];
  }

  @override
  void dispose() {
    for (final controller in _customControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(TextCompatibilityIssue issue) {
    return _customControllers.putIfAbsent(
      issue.id,
      () => TextEditingController(
        text: _customReplacements[issue.id] ?? issue.suggestedReplacement,
      ),
    );
  }

  void _selectAllSafe() {
    setState(() {
      _selectedIds
        ..clear()
        ..addAll(
          widget.report.issues
              .where((issue) => issue.isSafeAutoFix)
              .map((issue) => issue.id),
        );
    });
  }

  void _clearSelection() {
    setState(() => _selectedIds.clear());
  }

  void _toggleCategory(List<TextCompatibilityIssue> issues) {
    final allSelected = issues.every((i) => _selectedIds.contains(i.id));
    setState(() {
      if (allSelected) {
        for (final issue in issues) {
          _selectedIds.remove(issue.id);
        }
      } else {
        for (final issue in issues) {
          _selectedIds.add(issue.id);
        }
      }
    });
  }

  String _categoryLabel(TextCompatibilityCategory category) {
    final l10n = widget.l10n;
    switch (category) {
      case TextCompatibilityCategory.encoding:
        return l10n.charCheckCategoryEncoding;
      case TextCompatibilityCategory.syntaxBreaking:
        return l10n.charCheckCategorySyntax;
      case TextCompatibilityCategory.typography:
        return l10n.charCheckCategoryTypography;
      case TextCompatibilityCategory.lineEndings:
        return l10n.charCheckCategoryLineEndings;
    }
  }

  String _issueDescription(TextCompatibilityIssueType type) {
    final l10n = widget.l10n;
    switch (type) {
      case TextCompatibilityIssueType.utf16EncodedFile:
        return l10n.charCheckDescUtf16;
      case TextCompatibilityIssueType.invalidUtf8Byte:
        return l10n.charCheckDescInvalidUtf8;
      case TextCompatibilityIssueType.replacementCharacter:
        return l10n.charCheckDescReplacementChar;
      case TextCompatibilityIssueType.zeroWidthOrInvisible:
        return l10n.charCheckDescZeroWidth;
      case TextCompatibilityIssueType.controlCharacter:
        return l10n.charCheckDescControlChar;
      case TextCompatibilityIssueType.nonBreakingSpace:
        return l10n.charCheckDescNbsp;
      case TextCompatibilityIssueType.fullWidthDelimiter:
        return l10n.charCheckDescFullWidth;
      case TextCompatibilityIssueType.smartQuote:
        return l10n.charCheckDescSmartQuote;
      case TextCompatibilityIssueType.typographicDash:
        return l10n.charCheckDescTypographicDash;
      case TextCompatibilityIssueType.horizontalEllipsis:
        return l10n.charCheckDescEllipsis;
      case TextCompatibilityIssueType.unicodeAccidentalInChord:
        return l10n.charCheckDescUnicodeAccidental;
      case TextCompatibilityIssueType.legacyOrMixedLineEnding:
        return l10n.charCheckDescLineEnding;
      case TextCompatibilityIssueType.trailingWhitespace:
        return l10n.charCheckDescTrailingWhitespace;
    }
  }

  String _formatReplacementLabel(TextCompatibilityIssue issue) {
    final l10n = widget.l10n;
    if (issue.type == TextCompatibilityIssueType.utf16EncodedFile) {
      return l10n.charCheckConvertUtf16(issue.codePoint);
    }
    final effective = _customReplacements[issue.id] ?? issue.suggestedReplacement;
    if (effective.isEmpty) {
      return l10n.charCheckRemove;
    }
    if (effective == '\n') {
      return l10n.charCheckReplaceWith('LF (\\n)');
    }
    if (effective == '\r\n') {
      return l10n.charCheckReplaceWith('CRLF (\\r\\n)');
    }
    if (effective == ' ') {
      return l10n.charCheckReplaceWith('space');
    }
    return l10n.charCheckReplaceWith('"$effective"');
  }

  IconData _severityIcon(TextCompatibilitySeverity severity) {
    switch (severity) {
      case TextCompatibilitySeverity.error:
        return Icons.error_outline;
      case TextCompatibilitySeverity.warning:
        return Icons.warning_amber_outlined;
      case TextCompatibilitySeverity.info:
        return Icons.info_outline;
    }
  }

  Color _severityColor(
    TextCompatibilitySeverity severity,
    ColorScheme colorScheme,
  ) {
    switch (severity) {
      case TextCompatibilitySeverity.error:
        return colorScheme.error;
      case TextCompatibilitySeverity.warning:
        return colorScheme.tertiary;
      case TextCompatibilitySeverity.info:
        return colorScheme.primary;
    }
  }

  Widget _buildHighlightedSnippet(
    TextCompatibilityIssue issue,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final baseStyle = AppTypography.monospaceStyle(
      base: theme.textTheme.bodySmall,
      color: colorScheme.onSurfaceVariant,
    );
    final snippet = issue.originalSnippet;
    final start = issue.snippetHighlightStart;
    final end = issue.snippetHighlightEnd;
    if (start < 0 || end <= start || end > snippet.length) {
      return Text(
        snippet,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }
    final highlightBg = issue.severity == TextCompatibilitySeverity.error
        ? colorScheme.errorContainer
        : colorScheme.tertiaryContainer;
    final highlightFg = issue.severity == TextCompatibilitySeverity.error
        ? colorScheme.onErrorContainer
        : colorScheme.onTertiaryContainer;
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          if (start > 0) TextSpan(text: snippet.substring(0, start)),
          TextSpan(
            text: snippet.substring(start, end),
            style: baseStyle.copyWith(
              backgroundColor: highlightBg,
              color: highlightFg,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (end < snippet.length) TextSpan(text: snippet.substring(end)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = widget.l10n;
    final report = widget.report;
    final maxDialogHeight = MediaQuery.sizeOf(context).height * 0.88;

    return Dialog(
      key: const ValueKey<String>('character_compatibility_dialog'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: maxDialogHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.charCheckDialogTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.editorClose,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (!report.hasIssues)
                Flexible(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_outline,
                            size: 40,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.charCheckNoIssues,
                            key: const ValueKey<String>(
                              'char_check_clean_message',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                Flexible(
                  child: CustomScrollView(
                    key: const ValueKey<String>('char_check_issues_list'),
                    shrinkWrap: true,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (widget.isReadOnlyPlainText) ...[
                              Container(
                                key: const ValueKey<String>(
                                  'char_check_readonly_note',
                                ),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: colorScheme.secondaryContainer,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  l10n.charCheckReadOnlyPlainTextNote,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSecondaryContainer,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                            ],
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                TextButton.icon(
                                  key: const ValueKey<String>(
                                    'char_check_select_all_safe',
                                  ),
                                  onPressed: _selectAllSafe,
                                  icon: const Icon(Icons.done_all, size: 18),
                                  label: Text(l10n.charCheckSelectAllSafe),
                                ),
                                TextButton.icon(
                                  key: const ValueKey<String>(
                                    'char_check_clear_selection',
                                  ),
                                  onPressed: _clearSelection,
                                  icon: const Icon(Icons.deselect, size: 18),
                                  label: Text(l10n.charCheckClearSelection),
                                ),
                              ],
                            ),
                            const Divider(height: 8),
                          ],
                        ),
                      ),
                      SliverList.builder(
                        itemCount: _rows.length,
                        itemBuilder: (context, index) {
                      final row = _rows[index];
                      switch (row) {
                        case _CategoryHeaderRow(:final category, :final issues):
                          final selectedCount = issues
                              .where((i) => _selectedIds.contains(i.id))
                              .length;
                          final bool? triState = selectedCount == 0
                              ? false
                              : selectedCount == issues.length
                              ? true
                              : null;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6, bottom: 2),
                            child: Row(
                              children: [
                                Checkbox(
                                  key: ValueKey<String>(
                                    'char_check_category_${category.name}',
                                  ),
                                  tristate: true,
                                  visualDensity: VisualDensity.compact,
                                  value: triState,
                                  semanticLabel: l10n.charCheckToggleCategory,
                                  onChanged: (_) => _toggleCategory(issues),
                                ),
                                Expanded(
                                  child: Text(
                                    '${_categoryLabel(category)} (${issues.length})',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        case _IssueRow(:final issue):
                          return CheckboxListTile(
                            key: ValueKey<String>('char_check_item_${issue.id}'),
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: _selectedIds.contains(issue.id),
                            onChanged: (checked) {
                              setState(() {
                                if (checked == true) {
                                  _selectedIds.add(issue.id);
                                } else {
                                  _selectedIds.remove(issue.id);
                                }
                              });
                            },
                            secondary: widget.onJumpToLocation == null
                                ? null
                                : IconButton(
                                    key: ValueKey<String>(
                                      'char_check_jump_${issue.id}',
                                    ),
                                    tooltip: l10n.charCheckJumpToLine(
                                      issue.lineNumber,
                                    ),
                                    icon: const Icon(
                                      Icons.my_location,
                                      size: 18,
                                    ),
                                    onPressed: () {
                                      Navigator.of(context).pop();
                                      widget.onJumpToLocation!(
                                        issue.lineNumber,
                                        issue.column,
                                      );
                                    },
                                  ),
                            title: Row(
                              children: [
                                Icon(
                                  _severityIcon(issue.severity),
                                  size: 16,
                                  color: _severityColor(
                                    issue.severity,
                                    colorScheme,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    l10n.charCheckLineCol(
                                      issue.lineNumber,
                                      issue.column,
                                      issue.codePoint,
                                    ),
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _issueDescription(issue.type),
                                  style: theme.textTheme.bodySmall,
                                ),
                                if (issue.originalSnippet.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: _buildHighlightedSnippet(
                                      issue,
                                      theme,
                                      colorScheme,
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    _formatReplacementLabel(issue),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (!issue.isSafeAutoFix)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: TextField(
                                      key: ValueKey<String>(
                                        'char_check_custom_replacement_${issue.id}',
                                      ),
                                      controller: _controllerFor(issue),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        hintText:
                                            l10n.charCheckCustomReplacementHint,
                                        border: const OutlineInputBorder(),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 6,
                                            ),
                                      ),
                                      onChanged: (value) {
                                        setState(() {
                                          _customReplacements[issue.id] = value;
                                          if (value.isNotEmpty) {
                                            _selectedIds.add(issue.id);
                                          }
                                        });
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          );
                      }
                    },
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 6,
                children: [
                  TextButton(
                    key: const ValueKey<String>('char_check_cancel_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(report.hasIssues ? l10n.cancel : l10n.editorClose),
                  ),
                  if (report.hasIssues)
                    FilledButton(
                      key: const ValueKey<String>('char_check_apply_button'),
                      onPressed: _selectedIds.isEmpty
                          ? null
                          : () {
                              final selected = report.issues
                                  .where(
                                    (issue) => _selectedIds.contains(issue.id),
                                  )
                                  .map(
                                    (issue) =>
                                        _customReplacements.containsKey(issue.id)
                                        ? issue.withReplacement(
                                            _customReplacements[issue.id]!,
                                          )
                                        : issue,
                                  )
                                  .toList(growable: false);
                              Navigator.of(context).pop(selected);
                            },
                      child: Text(
                        l10n.charCheckApplySelected(_selectedIds.length),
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
