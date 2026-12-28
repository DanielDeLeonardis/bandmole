import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';

enum _CircleHelpCategory {
  wheel('wheel'),
  relationships('relationships'),
  workflow('workflow');

  const _CircleHelpCategory(this.id);
  final String id;
}

class _CircleHelpEntry {
  const _CircleHelpEntry({
    required this.id,
    required this.category,
    required this.icon,
    required this.title,
    required this.description,
    this.keywords = '',
  });

  final String id;
  final _CircleHelpCategory category;
  final IconData icon;
  final String title;
  final String description;
  final String keywords;
}

/// Categorized, searchable guide explaining Circle of Fifths concepts
/// (clockwise fifths / counter-clockwise fourths, key signatures, Major vs.
/// Relative Minor rings, Dominant, Subdominant, Relative, Parallel, Enharmonic
/// keys, Diatonic Chords, Progressions, and Sync with Open Song).
class CircleOfFifthsHelpDialog extends StatefulWidget {
  const CircleOfFifthsHelpDialog({super.key, required this.l10n});

  final AppLocalizations l10n;

  @override
  State<CircleOfFifthsHelpDialog> createState() =>
      _CircleOfFifthsHelpDialogState();
}

class _CircleOfFifthsHelpDialogState extends State<CircleOfFifthsHelpDialog> {
  final TextEditingController _filterController = TextEditingController();
  _CircleHelpCategory? _selectedCategory;

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  String _categoryLabel(_CircleHelpCategory? category) {
    final l10n = widget.l10n;
    switch (category) {
      case null:
        return l10n.circleHelpCategoryAll;
      case _CircleHelpCategory.wheel:
        return l10n.circleHelpCategoryWheel;
      case _CircleHelpCategory.relationships:
        return l10n.circleHelpCategoryRelationships;
      case _CircleHelpCategory.workflow:
        return l10n.circleHelpCategoryWorkflow;
    }
  }

  List<_CircleHelpEntry> _allEntries(AppLocalizations l10n) {
    return <_CircleHelpEntry>[
      _CircleHelpEntry(
        id: 'wheel',
        category: _CircleHelpCategory.wheel,
        icon: Icons.donut_large_outlined,
        title: l10n.circleHelpWheelTitle,
        description: l10n.circleHelpWheelDesc,
        keywords: 'clockwise counter-clockwise fifths fourths sharp flat order',
      ),
      _CircleHelpEntry(
        id: 'key_signature',
        category: _CircleHelpCategory.wheel,
        icon: Icons.queue_music_outlined,
        title: l10n.circleHelpKeySignatureTitle,
        description: l10n.circleHelpKeySignatureDesc,
        keywords: 'treble staff accidentals sharps flats',
      ),
      _CircleHelpEntry(
        id: 'rings',
        category: _CircleHelpCategory.wheel,
        icon: Icons.track_changes_outlined,
        title: l10n.circleHelpRingsTitle,
        description: l10n.circleHelpRingsDesc,
        keywords: 'outer ring inner ring major minor',
      ),
      _CircleHelpEntry(
        id: 'enharmonic',
        category: _CircleHelpCategory.wheel,
        icon: Icons.swap_horiz,
        title: l10n.circleHelpEnharmonicTitle,
        description: l10n.circleHelpEnharmonicDesc,
        keywords: 'b cb f# gb db c# spelling equivalent',
      ),
      _CircleHelpEntry(
        id: 'dominant',
        category: _CircleHelpCategory.relationships,
        icon: Icons.rotate_right,
        title: l10n.circleHelpDominantTitle,
        description: l10n.circleHelpDominantDesc,
        keywords: 'v five fifth tension resolution cadence modulation',
      ),
      _CircleHelpEntry(
        id: 'subdominant',
        category: _CircleHelpCategory.relationships,
        icon: Icons.rotate_left,
        title: l10n.circleHelpSubdominantTitle,
        description: l10n.circleHelpSubdominantDesc,
        keywords: 'iv four fourth plagal modulation',
      ),
      _CircleHelpEntry(
        id: 'relative',
        category: _CircleHelpCategory.relationships,
        icon: Icons.account_tree_outlined,
        title: l10n.circleHelpRelativeTitle,
        description: l10n.circleHelpRelativeDesc,
        keywords: 'relative major relative minor shared key signature',
      ),
      _CircleHelpEntry(
        id: 'parallel',
        category: _CircleHelpCategory.relationships,
        icon: Icons.compare_arrows,
        title: l10n.circleHelpParallelTitle,
        description: l10n.circleHelpParallelDesc,
        keywords: 'parallel major parallel minor modal interchange borrowed chords',
      ),
      _CircleHelpEntry(
        id: 'diatonic',
        category: _CircleHelpCategory.workflow,
        icon: Icons.piano_outlined,
        title: l10n.circleHelpDiatonicTitle,
        description: l10n.circleHelpDiatonicDesc,
        keywords: 'roman numerals triads diminished major minor chords',
      ),
      _CircleHelpEntry(
        id: 'progressions',
        category: _CircleHelpCategory.workflow,
        icon: Icons.linear_scale,
        title: l10n.circleHelpProgressionsTitle,
        description: l10n.circleHelpProgressionsDesc,
        keywords: 'pop axis jazz turnaround doo-wop andalusian cadence',
      ),
      _CircleHelpEntry(
        id: 'sync_song',
        category: _CircleHelpCategory.workflow,
        icon: Icons.sync,
        title: l10n.circleHelpSyncSongTitle,
        description: l10n.circleHelpSyncSongDesc,
        keywords: 'open song key directive transpose active',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = widget.l10n;
    final query = _filterController.text.trim().toLowerCase();
    final entries = _allEntries(l10n)
        .where((entry) {
          if (_selectedCategory != null &&
              entry.category != _selectedCategory) {
            return false;
          }
          if (query.isEmpty) return true;
          return entry.title.toLowerCase().contains(query) ||
              entry.description.toLowerCase().contains(query) ||
              entry.keywords.toLowerCase().contains(query);
        })
        .toList(growable: false);

    return Dialog(
      key: const ValueKey<String>('circle_of_fifths_help_dialog'),
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.circleHelpTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey<String>('circle_help_close'),
                    tooltip: l10n.chartsClose,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey<String>('circle_help_filter'),
                controller: _filterController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.circleHelpFilterHint,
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
                        key: const ValueKey<String>('circle_help_category_all'),
                        label: Text(_categoryLabel(null)),
                        selected: _selectedCategory == null,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = null),
                      ),
                    ),
                    for (final category in _CircleHelpCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: ValueKey<String>(
                            'circle_help_category_${category.id}',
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
              const SizedBox(height: 10),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Text(
                          l10n.circleHelpNoMatches,
                          key: const ValueKey<String>('circle_help_no_matches'),
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.separated(
                        key: const ValueKey<String>('circle_help_list'),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          return Container(
                            key: ValueKey<String>(
                              'circle_help_item_${entry.id}',
                            ),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerLowest,
                              border: Border.all(color: cs.outlineVariant),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: cs.primaryContainer,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    entry.icon,
                                    size: 18,
                                    color: cs.onPrimaryContainer,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.title,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        entry.description,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: cs.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton(
                  key: const ValueKey<String>('circle_help_done'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.chartsClose),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
