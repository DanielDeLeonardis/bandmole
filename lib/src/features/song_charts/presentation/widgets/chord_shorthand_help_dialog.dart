import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Categorized, searchable reference dialog showing chord shorthands,
/// accepted aliases, examples, interval formulas, one-tap copy, and a
/// "Try" (or "Insert") action returning the selected example chord symbol.
class ChordShorthandHelpDialog extends StatefulWidget {
  const ChordShorthandHelpDialog({
    super.key,
    required this.l10n,
    this.tryActionLabel,
  });

  final AppLocalizations l10n;
  final String? tryActionLabel;

  @override
  State<ChordShorthandHelpDialog> createState() =>
      _ChordShorthandHelpDialogState();
}

class _ChordShorthandHelpDialogState extends State<ChordShorthandHelpDialog> {
  final TextEditingController _filterController = TextEditingController();
  ChordCategory? _selectedCategory;
  String? _copiedNotice;

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  String _categoryLabel(ChordCategory? category) {
    final l10n = widget.l10n;
    switch (category) {
      case null:
        return l10n.chartsCategoryAll;
      case ChordCategory.triads:
        return l10n.chartsCategoryTriads;
      case ChordCategory.diminished:
        return l10n.chartsCategoryDiminished;
      case ChordCategory.augmentedAndAlteredFifths:
        return l10n.chartsCategoryAugmentedAltered;
      case ChordCategory.seventhsAndSixths:
        return l10n.chartsCategorySeventhsSixths;
      case ChordCategory.extended:
        return l10n.chartsCategoryExtended;
      case ChordCategory.suspendedAndAdded:
        return l10n.chartsCategorySuspendedAdded;
      case ChordCategory.inversionsAndSlash:
        return l10n.chartsCategoryInversionsSlash;
      case ChordCategory.polychords:
        return l10n.chartsCategoryPolychords;
    }
  }

  List<ChordShorthandEntry> get _filteredEntries {
    final query = _filterController.text.trim().toLowerCase();
    return ChordCatalog.shorthandReference
        .where((entry) {
          if (_selectedCategory != null &&
              entry.category != _selectedCategory) {
            return false;
          }
          if (query.isEmpty) return true;
          return entry.fullName.toLowerCase().contains(query) ||
              entry.primaryShorthand.toLowerCase().contains(query) ||
              entry.example.toLowerCase().contains(query) ||
              entry.intervals.toLowerCase().contains(query) ||
              entry.acceptedAliases.any((a) => a.toLowerCase().contains(query));
        })
        .toList(growable: false);
  }

  Future<void> _copyExample(ChordShorthandEntry entry) async {
    await Clipboard.setData(ClipboardData(text: entry.example));
    if (!mounted) return;
    setState(() {
      _copiedNotice = widget.l10n.chartsShorthandCopied(entry.example);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = widget.l10n;
    final entries = _filteredEntries;
    final tryLabel = widget.tryActionLabel ?? l10n.chartsShorthandTryAction;

    return Dialog(
      key: const ValueKey<String>('chord_shorthand_help_dialog'),
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.chartsShorthandHelpTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey<String>('shorthand_help_close'),
                    tooltip: l10n.chartsClose,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey<String>('shorthand_help_filter'),
                controller: _filterController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.chartsShorthandFilterHint,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _filterController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.chartsClearSearch,
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _filterController.clear();
                            setState(() {});
                          },
                        ),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        key: const ValueKey<String>('shorthand_category_all'),
                        label: Text(_categoryLabel(null)),
                        selected: _selectedCategory == null,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = null),
                      ),
                    ),
                    for (final category in ChordCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: ValueKey<String>(
                            'shorthand_category_${category.id}',
                          ),
                          label: Text(_categoryLabel(category)),
                          selected: _selectedCategory == category,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = category),
                        ),
                      ),
                  ],
                ),
              ),
              if (_copiedNotice != null) ...[
                const SizedBox(height: 8),
                Container(
                  key: const ValueKey<String>('shorthand_copied_banner'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 16,
                        color: cs.onPrimaryContainer,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _copiedNotice!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Text(
                          l10n.chartsShorthandNoMatches,
                          key: const ValueKey<String>('shorthand_no_matches'),
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.separated(
                        key: const ValueKey<String>('shorthand_help_list'),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          return Padding(
                            key: ValueKey<String>(
                              'shorthand_row_${entry.example}',
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            entry.fullName,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: cs.primaryContainer,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              entry.primaryShorthand,
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                    fontFamily: 'Consolas',
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        cs.onPrimaryContainer,
                                                  ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: cs.surfaceContainerHighest,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              entry.example,
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                    fontFamily: 'Consolas',
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 12,
                                        runSpacing: 2,
                                        children: [
                                          Text(
                                            l10n.chartsShorthandIntervalsLabel(
                                              entry.intervals,
                                            ),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  fontFamily: 'Consolas',
                                                  color: cs.onSurfaceVariant,
                                                ),
                                          ),
                                          if (entry.acceptedAliases.isNotEmpty)
                                            Text(
                                              l10n.chartsShorthandAliasesLabel(
                                                entry.acceptedAliases.join(
                                                  ', ',
                                                ),
                                              ),
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color: cs.onSurfaceVariant,
                                                  ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey<String>(
                                    'shorthand_copy_${entry.example}',
                                  ),
                                  tooltip: l10n.chartsShorthandCopyTooltip,
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.copy, size: 18),
                                  onPressed: () => _copyExample(entry),
                                ),
                                TextButton(
                                  key: ValueKey<String>(
                                    'shorthand_try_${entry.example}',
                                  ),
                                  onPressed: () =>
                                      Navigator.of(context).pop(entry.example),
                                  child: Text(tryLabel),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
