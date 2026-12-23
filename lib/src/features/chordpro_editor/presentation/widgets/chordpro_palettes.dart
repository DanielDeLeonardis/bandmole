import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_directive_catalog.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

const double _paletteWrapWidth = 560.0;

class ChordProPaletteDock extends StatefulWidget {
  const ChordProPaletteDock({
    super.key,
    required this.chords,
    required this.usedChords,
    required this.songKey,
    required this.customDirectiveNames,
    required this.globalCustomNames,
    required this.recentDirectives,
    required this.enabled,
    required this.l10n,
    required this.onInsertChord,
    required this.onInsertDirective,
    required this.onAddCustomChord,
    required this.onAddCustomDirective,
    required this.onRemoveGlobalDirective,
    this.favoriteChords = const <String>[],
    this.onOpenChartsPicker,
    this.onOpenShorthandHelp,
    this.initialCollapsed = false,
    this.onToggleCollapsed,
    this.allowWrap = true,
    this.lineEnding = '\n',
  });

  final List<String> chords;
  final List<String> usedChords;
  final List<String> favoriteChords;
  final String? songKey;
  final List<String> customDirectiveNames;
  final Set<String> globalCustomNames;
  final List<String> recentDirectives;
  final bool enabled;
  final AppLocalizations l10n;
  final ValueChanged<ChordProInsertTemplate> onInsertChord;
  final void Function(String directiveName, ChordProInsertTemplate template)
  onInsertDirective;
  final VoidCallback onAddCustomChord;
  final VoidCallback onAddCustomDirective;
  final ValueChanged<String> onRemoveGlobalDirective;
  final VoidCallback? onOpenChartsPicker;
  final VoidCallback? onOpenShorthandHelp;
  final bool initialCollapsed;
  final ValueChanged<bool>? onToggleCollapsed;
  final bool allowWrap;
  final String lineEnding;

  @override
  State<ChordProPaletteDock> createState() => _ChordProPaletteDockState();
}

class _ChordProPaletteDockState extends State<ChordProPaletteDock> {
  late bool _collapsed;
  bool _userToggledCollapsed = false;
  int _selectedTab = 0; // 0 = Chords, 1 = Directives
  String _directiveFilterQuery = '';
  ChordProDirectiveCategory? _directiveCategory =
      ChordProDirectiveCategory.metadata;

  @override
  void initState() {
    super.initState();
    _collapsed = widget.initialCollapsed;
  }

  @override
  void didUpdateWidget(covariant ChordProPaletteDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_userToggledCollapsed &&
        oldWidget.initialCollapsed != widget.initialCollapsed) {
      _collapsed = widget.initialCollapsed;
    }
  }

  void _setCollapsed(bool value) {
    setState(() {
      _collapsed = value;
      _userToggledCollapsed = true;
    });
    widget.onToggleCollapsed?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = widget.l10n;

    return Container(
      key: const ValueKey<String>('chordpro_palette_dock'),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      key: const ValueKey<String>('palette_tab_chords'),
                      label: Text(l10n.paletteChordsTab),
                      selected: _selectedTab == 0,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        final wasCollapsed = _collapsed;
                        setState(() {
                          _selectedTab = 0;
                          _collapsed = false;
                          _userToggledCollapsed = true;
                        });
                        if (wasCollapsed) widget.onToggleCollapsed?.call(false);
                      },
                    ),
                    ChoiceChip(
                      key: const ValueKey<String>('palette_tab_directives'),
                      label: Text(l10n.paletteDirectivesTab),
                      selected: _selectedTab == 1,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        final wasCollapsed = _collapsed;
                        setState(() {
                          _selectedTab = 1;
                          _collapsed = false;
                          _userToggledCollapsed = true;
                        });
                        if (wasCollapsed) widget.onToggleCollapsed?.call(false);
                      },
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey<String>('editor_toggle_palette'),
                tooltip: _collapsed
                    ? l10n.paletteToggleShow
                    : l10n.paletteToggleHide,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  _collapsed ? Icons.expand_more : Icons.expand_less,
                ),
                onPressed: () => _setCollapsed(!_collapsed),
              ),
            ],
          ),
          if (!_collapsed) ...[
            const SizedBox(height: 6),
            if (_selectedTab == 0)
              ChordProChordPalette(
                chords: widget.chords,
                usedChords: widget.usedChords,
                favoriteChords: widget.favoriteChords,
                songKey: widget.songKey,
                enabled: widget.enabled,
                l10n: l10n,
                allowWrap: widget.allowWrap,
                onInsert: widget.onInsertChord,
                onAddCustomChord: widget.onAddCustomChord,
                onOpenChartsPicker: widget.onOpenChartsPicker,
                onOpenShorthandHelp: widget.onOpenShorthandHelp,
              )
            else
              ChordProDirectivePalette(
                customDirectiveNames: widget.customDirectiveNames,
                globalCustomNames: widget.globalCustomNames,
                recentDirectives: widget.recentDirectives,
                enabled: widget.enabled,
                l10n: l10n,
                allowWrap: widget.allowWrap,
                lineEnding: widget.lineEnding,
                initialFilterQuery: _directiveFilterQuery,
                initialCategory: _directiveCategory,
                onFilterChanged: (q) => _directiveFilterQuery = q,
                onCategoryChanged: (c) => _directiveCategory = c,
                onInsertDirective: widget.onInsertDirective,
                onAddCustomDirective: widget.onAddCustomDirective,
                onRemoveGlobalDirective: widget.onRemoveGlobalDirective,
              ),
          ],
        ],
      ),
    );
  }
}

class ChordProChordPalette extends StatelessWidget {
  const ChordProChordPalette({
    super.key,
    required this.chords,
    required this.enabled,
    required this.l10n,
    required this.onInsert,
    required this.onAddCustomChord,
    this.usedChords = const <String>[],
    this.favoriteChords = const <String>[],
    this.songKey,
    this.onOpenChartsPicker,
    this.onOpenShorthandHelp,
    this.allowWrap = true,
  });

  final List<String> chords;
  final List<String> usedChords;
  final List<String> favoriteChords;
  final String? songKey;
  final bool enabled;
  final AppLocalizations l10n;
  final ValueChanged<ChordProInsertTemplate> onInsert;
  final VoidCallback onAddCustomChord;
  final VoidCallback? onOpenChartsPicker;
  final VoidCallback? onOpenShorthandHelp;
  final bool allowWrap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final keyChords = ChordProDirectiveCatalog.diatonicChordsForKey(songKey);
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w600,
    );

    final paletteChips = <Widget>[
      ...chords.map(
        (chord) => _DraggablePaletteChip(
          key: ValueKey<String>('chord_chip_$chord'),
          label: chord,
          template: ChordProInsertTemplate('[$chord]'),
          enabled: enabled,
          onInsert: onInsert,
        ),
      ),
      ActionChip(
        key: const ValueKey<String>('add_custom_chord_chip'),
        label: Text('+ ${l10n.editorCustomChord}'),
        onPressed: enabled ? onAddCustomChord : null,
      ),
      if (onOpenChartsPicker != null)
        ActionChip(
          key: const ValueKey<String>('search_chord_chip'),
          avatar: const Icon(Icons.search, size: 16),
          label: Text(l10n.paletteSearchChord),
          onPressed: enabled ? onOpenChartsPicker : null,
        ),
      if (onOpenShorthandHelp != null)
        ActionChip(
          key: const ValueKey<String>('palette_shorthand_help_chip'),
          avatar: const Icon(Icons.help_outline, size: 16),
          label: Text(l10n.chartsShorthandHelpTooltip),
          onPressed: onOpenShorthandHelp,
        ),
    ];

    return Column(
      key: const ValueKey<String>('chordpro_chords'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (usedChords.isNotEmpty) ...[
          _LabeledChipStrip(
            key: const ValueKey<String>('chords_in_song_strip'),
            label: l10n.paletteInThisSong,
            labelStyle: labelStyle,
            chips: usedChords
                .map(
                  (chord) => _DraggablePaletteChip(
                    key: ValueKey<String>('in_song_chord_chip_$chord'),
                    label: chord,
                    template: ChordProInsertTemplate('[$chord]'),
                    enabled: enabled,
                    onInsert: onInsert,
                  ),
                )
                .toList(growable: false),
          ),
          const SizedBox(height: 4),
        ],
        if (keyChords.isNotEmpty && songKey != null) ...[
          _LabeledChipStrip(
            key: const ValueKey<String>('chords_key_strip'),
            label: l10n.paletteKeyChords(songKey!.trim()),
            labelStyle: labelStyle,
            chips: keyChords
                .map(
                  (chord) => _DraggablePaletteChip(
                    key: ValueKey<String>('key_chord_chip_$chord'),
                    label: chord,
                    template: ChordProInsertTemplate('[$chord]'),
                    enabled: enabled,
                    onInsert: onInsert,
                  ),
                )
                .toList(growable: false),
          ),
          const SizedBox(height: 4),
        ],
        if (favoriteChords.isNotEmpty) ...[
          _LabeledChipStrip(
            key: const ValueKey<String>('chords_favorites_strip'),
            label: l10n.paletteFavoriteChords,
            labelStyle: labelStyle,
            chips: favoriteChords
                .map(
                  (chord) => _DraggablePaletteChip(
                    key: ValueKey<String>('favorite_chord_chip_$chord'),
                    label: chord,
                    template: ChordProInsertTemplate('[$chord]'),
                    enabled: enabled,
                    onInsert: onInsert,
                  ),
                )
                .toList(growable: false),
          ),
          const SizedBox(height: 4),
        ],
        _ResponsivePalette(
          key: const ValueKey<String>('chords_palette_strip'),
          chips: paletteChips,
          allowWrap: allowWrap,
        ),
      ],
    );
  }
}

class ChordProDirectivePalette extends StatefulWidget {
  const ChordProDirectivePalette({
    super.key,
    required this.customDirectiveNames,
    required this.globalCustomNames,
    required this.recentDirectives,
    required this.enabled,
    required this.l10n,
    required this.onInsertDirective,
    required this.onAddCustomDirective,
    required this.onRemoveGlobalDirective,
    this.initialFilterQuery = '',
    this.initialCategory = ChordProDirectiveCategory.metadata,
    this.onFilterChanged,
    this.onCategoryChanged,
    this.allowWrap = true,
    this.lineEnding = '\n',
  });

  final List<String> customDirectiveNames;
  final Set<String> globalCustomNames;
  final List<String> recentDirectives;
  final bool enabled;
  final AppLocalizations l10n;
  final void Function(String directiveName, ChordProInsertTemplate template)
  onInsertDirective;
  final VoidCallback onAddCustomDirective;
  final ValueChanged<String> onRemoveGlobalDirective;
  final String initialFilterQuery;
  final ChordProDirectiveCategory? initialCategory;
  final ValueChanged<String>? onFilterChanged;
  final ValueChanged<ChordProDirectiveCategory?>? onCategoryChanged;
  final bool allowWrap;
  final String lineEnding;

  @override
  State<ChordProDirectivePalette> createState() =>
      _ChordProDirectivePaletteState();
}

class _ChordProDirectivePaletteState extends State<ChordProDirectivePalette> {
  late final TextEditingController _filterController;
  late String _filterQuery;
  ChordProDirectiveCategory? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _filterQuery = widget.initialFilterQuery;
    _selectedCategory = widget.initialCategory;
    _filterController = TextEditingController(text: _filterQuery);
  }

  void _updateFilter(String value) {
    setState(() => _filterQuery = value);
    widget.onFilterChanged?.call(value);
  }

  void _updateCategory(ChordProDirectiveCategory? category) {
    setState(() => _selectedCategory = category);
    widget.onCategoryChanged?.call(category);
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  String _categoryLabel(ChordProDirectiveCategory? category) {
    final l10n = widget.l10n;
    if (category == null) return l10n.paletteCategoryAll;
    switch (category) {
      case ChordProDirectiveCategory.metadata:
        return l10n.paletteCategoryMetadata;
      case ChordProDirectiveCategory.sections:
        return l10n.paletteCategorySections;
      case ChordProDirectiveCategory.formatting:
        return l10n.paletteCategoryFormatting;
      case ChordProDirectiveCategory.chordsAndDiagrams:
        return l10n.paletteCategoryChords;
      case ChordProDirectiveCategory.stylingAndLayout:
        return l10n.paletteCategoryStyling;
      case ChordProDirectiveCategory.delegated:
        return l10n.paletteCategoryDelegated;
      case ChordProDirectiveCategory.custom:
        return l10n.paletteCategoryCustom;
    }
  }

  ChordProDirectiveSpec _specFor(String name) {
    return ChordProDirectiveCatalog.lookup(name) ??
        ChordProDirectiveSpec(
          name: name,
          category: ChordProDirectiveCategory.custom,
          description: 'Custom ChordPro directive',
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = widget.l10n;
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w600,
    );

    final query = _filterQuery.trim();
    final List<ChordProDirectiveSpec> visibleSpecs;
    if (query.isNotEmpty) {
      visibleSpecs = ChordProDirectiveCatalog.allSpecs(
        customNames: widget.customDirectiveNames,
      ).where((spec) => spec.matchesQuery(query)).toList(growable: false);
    } else if (_selectedCategory == null) {
      visibleSpecs = ChordProDirectiveCatalog.allSpecs(
        customNames: widget.customDirectiveNames,
      );
    } else {
      visibleSpecs = ChordProDirectiveCatalog.specsForCategory(
        _selectedCategory!,
        customNames: widget.customDirectiveNames,
      );
    }

    final directiveChips = <Widget>[
      ...visibleSpecs.map((spec) {
        final template = spec.insertTemplate(lineEnding: widget.lineEnding);
        return _DraggablePaletteChip(
          key: ValueKey<String>('directive_chip_${spec.name}'),
          label: spec.name,
          tooltip: spec.tooltipText(),
          template: template,
          enabled: widget.enabled,
          deleteTooltip: l10n.editorDeleteCustomDirective,
          onInsert: (t) => widget.onInsertDirective(spec.name, t),
          onDeleted: widget.globalCustomNames.contains(spec.name)
              ? () => widget.onRemoveGlobalDirective(spec.name)
              : null,
        );
      }),
    ];

    final scaledCatHeight = MediaQuery.textScalerOf(
      context,
    ).scale(40).clamp(40.0, 72.0);

    return Column(
      key: const ValueKey<String>('chordpro_directives'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.recentDirectives.isNotEmpty && query.isEmpty) ...[
          _LabeledChipStrip(
            key: const ValueKey<String>('directives_recent_strip'),
            label: l10n.paletteRecentDirectives,
            labelStyle: labelStyle,
            chips: widget.recentDirectives.map((name) {
              final spec = _specFor(name);
              final template = spec.insertTemplate(
                lineEnding: widget.lineEnding,
              );
              return _DraggablePaletteChip(
                key: ValueKey<String>('recent_directive_chip_$name'),
                label: name,
                tooltip: spec.tooltipText(),
                template: template,
                enabled: widget.enabled,
                onInsert: (t) => widget.onInsertDirective(name, t),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: 6),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey<String>('directive_filter_input'),
                controller: _filterController,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  hintText: l10n.paletteFilterDirectivesHint,
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  suffixIcon: _filterQuery.isEmpty
                      ? null
                      : IconButton(
                          key: const ValueKey<String>('directive_filter_clear'),
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _filterController.clear();
                            _updateFilter('');
                          },
                        ),
                ),
                onChanged: _updateFilter,
              ),
            ),
            const SizedBox(width: 6),
            ActionChip(
              key: const ValueKey<String>('add_custom_directive_chip'),
              label: Text('+ ${l10n.editorCustomDirective}'),
              onPressed: widget.enabled ? widget.onAddCustomDirective : null,
            ),
          ],
        ),
        if (query.isEmpty) ...[
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final categoryChips = <Widget>[
                ChoiceChip(
                  key: const ValueKey<String>('directive_category_all'),
                  label: Text(_categoryLabel(null)),
                  selected: _selectedCategory == null,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _updateCategory(null),
                ),
                for (final category in ChordProDirectiveCategory.values)
                  ChoiceChip(
                    key: ValueKey<String>(
                      'directive_category_${category.name}',
                    ),
                    label: Text(_categoryLabel(category)),
                    selected: _selectedCategory == category,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => _updateCategory(category),
                  ),
              ];
              if (widget.allowWrap &&
                  constraints.maxWidth >= _paletteWrapWidth) {
                return Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: categoryChips,
                );
              }
              return SizedBox(
                key: const ValueKey<String>('directive_categories_list'),
                height: scaledCatHeight,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: categoryChips
                      .map(
                        (chip) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: chip,
                        ),
                      )
                      .toList(growable: false),
                ),
              );
            },
          ),
        ],
        const SizedBox(height: 6),
        _ResponsivePalette(
          chips: directiveChips,
          allowWrap: widget.allowWrap,
        ),
      ],
    );
  }
}

class _LabeledChipStrip extends StatelessWidget {
  const _LabeledChipStrip({
    super.key,
    required this.label,
    required this.labelStyle,
    required this.chips,
  });

  final String label;
  final TextStyle? labelStyle;
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) {
    final scaledHeight = MediaQuery.textScalerOf(
      context,
    ).scale(42).clamp(42.0, 80.0);
    return Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Text(label, style: labelStyle),
        ),
        Expanded(
          child: SizedBox(
            height: scaledHeight,
            child: ListView(scrollDirection: Axis.horizontal, children: chips),
          ),
        ),
      ],
    );
  }
}

class _DraggablePaletteChip extends StatelessWidget {
  const _DraggablePaletteChip({
    super.key,
    required this.label,
    required this.template,
    required this.enabled,
    required this.onInsert,
    this.tooltip,
    this.onDeleted,
    this.deleteTooltip,
  });

  final String label;
  final ChordProInsertTemplate template;
  final bool enabled;
  final ValueChanged<ChordProInsertTemplate> onInsert;
  final String? tooltip;
  final VoidCallback? onDeleted;
  final String? deleteTooltip;

  @override
  Widget build(BuildContext context) {
    Widget chip = onDeleted != null
        ? InputChip(
            label: Text(label),
            onPressed: enabled ? () => onInsert(template) : null,
            deleteButtonTooltipMessage: deleteTooltip,
            onDeleted: enabled ? onDeleted : null,
          )
        : ActionChip(
            label: Text(label),
            onPressed: enabled ? () => onInsert(template) : null,
          );
    if (tooltip != null) {
      chip = Tooltip(message: tooltip!, child: chip);
    }

    final isTouchPlatform =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    final feedback = Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(8),
      child: Chip(label: Text(label)),
    );

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: isTouchPlatform
          ? LongPressDraggable<ChordProInsertTemplate>(
              data: template,
              maxSimultaneousDrags: enabled ? 1 : 0,
              dragAnchorStrategy: pointerDragAnchorStrategy,
              feedback: feedback,
              child: chip,
            )
          : Draggable<ChordProInsertTemplate>(
              data: template,
              maxSimultaneousDrags: enabled ? 1 : 0,
              dragAnchorStrategy: pointerDragAnchorStrategy,
              feedback: feedback,
              child: chip,
            ),
    );
  }
}

class _ResponsivePalette extends StatelessWidget {
  const _ResponsivePalette({
    super.key,
    required this.chips,
    required this.allowWrap,
  });

  final List<Widget> chips;
  final bool allowWrap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (allowWrap && constraints.maxWidth >= _paletteWrapWidth) {
          return ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 112),
            child: SingleChildScrollView(
              child: Wrap(spacing: 0, runSpacing: 6, children: chips),
            ),
          );
        }
        final scaledHeight = MediaQuery.textScalerOf(
          context,
        ).scale(46).clamp(46.0, 92.0);
        return SizedBox(
          height: scaledHeight,
          child: ListView(scrollDirection: Axis.horizontal, children: chips),
        );
      },
    );
  }
}
