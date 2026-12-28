import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';

enum _ScalesHelpCategory {
  families('families'),
  relationships('relationships'),
  diagram('diagram');

  const _ScalesHelpCategory(this.id);
  final String id;
}

class _ScalesHelpEntry {
  const _ScalesHelpEntry({
    required this.id,
    required this.category,
    required this.icon,
    required this.title,
    required this.description,
    this.keywords = '',
  });

  final String id;
  final _ScalesHelpCategory category;
  final IconData icon;
  final String title;
  final String description;
  final String keywords;
}

/// Categorized, searchable guide explaining all Scales & Modes features
/// (Diatonic & Core, Modes, Synthetic & World, Parallel vs. Relative,
/// Characteristic intervals, Notes vs. Degrees, Position Boxes, Flats, and
/// Diatonic Chords).
class ScalesModesHelpDialog extends StatefulWidget {
  const ScalesModesHelpDialog({super.key, required this.l10n});

  final AppLocalizations l10n;

  @override
  State<ScalesModesHelpDialog> createState() => _ScalesModesHelpDialogState();
}

class _ScalesModesHelpDialogState extends State<ScalesModesHelpDialog> {
  final TextEditingController _filterController = TextEditingController();
  _ScalesHelpCategory? _selectedCategory;

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  String _categoryLabel(_ScalesHelpCategory? category) {
    final l10n = widget.l10n;
    switch (category) {
      case null:
        return l10n.scalesHelpCategoryAll;
      case _ScalesHelpCategory.families:
        return l10n.scalesHelpCategoryFamilies;
      case _ScalesHelpCategory.relationships:
        return l10n.scalesHelpCategoryRelationships;
      case _ScalesHelpCategory.diagram:
        return l10n.scalesHelpCategoryDiagram;
    }
  }

  List<_ScalesHelpEntry> _allEntries(AppLocalizations l10n) {
    return <_ScalesHelpEntry>[
      _ScalesHelpEntry(
        id: 'diatonic',
        category: _ScalesHelpCategory.families,
        icon: Icons.music_note_outlined,
        title: l10n.scalesHelpDiatonicTitle,
        description: l10n.scalesHelpDiatonicDesc,
        keywords: 'major minor pentatonic blues ionian aeolian harmonic melodic',
      ),
      _ScalesHelpEntry(
        id: 'modes',
        category: _ScalesHelpCategory.families,
        icon: Icons.auto_awesome_outlined,
        title: l10n.scalesHelpModesTitle,
        description: l10n.scalesHelpModesDesc,
        keywords: 'ionian dorian phrygian lydian mixolydian aeolian locrian church',
      ),
      _ScalesHelpEntry(
        id: 'synthetic',
        category: _ScalesHelpCategory.families,
        icon: Icons.public_outlined,
        title: l10n.scalesHelpSyntheticTitle,
        description: l10n.scalesHelpSyntheticDesc,
        keywords: 'whole tone diminished altered hijaz harmonic japanese hungarian world',
      ),
      _ScalesHelpEntry(
        id: 'parallel',
        category: _ScalesHelpCategory.relationships,
        icon: Icons.compare_arrows,
        title: l10n.scalesHelpParallelTitle,
        description: l10n.scalesHelpParallelDesc,
        keywords: 'same root tonic compare parallel',
      ),
      _ScalesHelpEntry(
        id: 'relative',
        category: _ScalesHelpCategory.relationships,
        icon: Icons.account_tree_outlined,
        title: l10n.scalesHelpRelativeTitle,
        description: l10n.scalesHelpRelativeDesc,
        keywords: 'parent major key signature relative mode',
      ),
      _ScalesHelpEntry(
        id: 'characteristic',
        category: _ScalesHelpCategory.relationships,
        icon: Icons.star_outline,
        title: l10n.scalesHelpCharacteristicTitle,
        description: l10n.scalesHelpCharacteristicDesc,
        keywords: 'signature tone badge interval color flavor',
      ),
      _ScalesHelpEntry(
        id: 'notes_degrees',
        category: _ScalesHelpCategory.diagram,
        icon: Icons.label_outline,
        title: l10n.scalesHelpNotesDegreesTitle,
        description: l10n.scalesHelpNotesDegreesDesc,
        keywords: 'pitch names intervals 1 2 3 b3 b7 movable',
      ),
      _ScalesHelpEntry(
        id: 'position_boxes',
        category: _ScalesHelpCategory.diagram,
        icon: Icons.grid_view_outlined,
        title: l10n.scalesHelpPositionBoxesTitle,
        description: l10n.scalesHelpPositionBoxesDesc,
        keywords: 'caged box 1 2 3 4 5 full neck fret fretboard banjo',
      ),
      _ScalesHelpEntry(
        id: 'prefer_flats',
        category: _ScalesHelpCategory.diagram,
        icon: Icons.tune,
        title: l10n.scalesHelpPreferFlatsTitle,
        description: l10n.scalesHelpPreferFlatsDesc,
        keywords: 'enharmonic sharps flats accidental spelling',
      ),
      _ScalesHelpEntry(
        id: 'diatonic_chords',
        category: _ScalesHelpCategory.diagram,
        icon: Icons.piano_outlined,
        title: l10n.scalesHelpDiatonicChordsTitle,
        description: l10n.scalesHelpDiatonicChordsDesc,
        keywords: 'triads sevenths 7th roman numeral chord voicings',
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
      key: const ValueKey<String>('scales_modes_help_dialog'),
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
                      l10n.scalesHelpTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey<String>('scales_help_close'),
                    tooltip: l10n.chartsClose,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey<String>('scales_help_filter'),
                controller: _filterController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.scalesHelpFilterHint,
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
                        key: const ValueKey<String>('scales_help_category_all'),
                        label: Text(_categoryLabel(null)),
                        selected: _selectedCategory == null,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = null),
                      ),
                    ),
                    for (final category in _ScalesHelpCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: ValueKey<String>(
                            'scales_help_category_${category.id}',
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
                          l10n.scalesHelpNoMatches,
                          key: const ValueKey<String>('scales_help_no_matches'),
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.separated(
                        key: const ValueKey<String>('scales_help_list'),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          return Container(
                            key: ValueKey<String>(
                              'scales_help_item_${entry.id}',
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
                  key: const ValueKey<String>('scales_help_done'),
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
