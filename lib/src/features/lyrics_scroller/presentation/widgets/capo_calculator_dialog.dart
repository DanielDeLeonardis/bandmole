import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/capo_advisor.dart';
import 'package:flutter/material.dart';

/// Interactive Capo Calculator dialog showing played shapes vs. sounding pitch,
/// ranked open-chord capo recommendations, and one-tap transposition sync.
class CapoCalculatorDialog extends StatefulWidget {
  const CapoCalculatorDialog({
    super.key,
    required this.analysis,
    required this.currentTransposeSemitones,
    required this.l10n,
    this.onInspectChord,
  });

  final CapoAnalysis analysis;
  final int currentTransposeSemitones;
  final AppLocalizations l10n;
  final ValueChanged<String>? onInspectChord;

  @override
  State<CapoCalculatorDialog> createState() => _CapoCalculatorDialogState();
}

class _CapoCalculatorDialogState extends State<CapoCalculatorDialog> {
  late int _selectedCapo;

  @override
  void initState() {
    super.initState();
    final directiveCapo = widget.analysis.directiveCapo;
    if (directiveCapo != null && directiveCapo >= 0 && directiveCapo <= 9) {
      _selectedCapo = directiveCapo;
    } else if (widget.analysis.suggestions.isNotEmpty) {
      _selectedCapo = widget.analysis.suggestions.first.capoFret;
    } else {
      _selectedCapo = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = widget.l10n;
    final current = widget.analysis.suggestionForFret(_selectedCapo);
    final topSuggestions = widget.analysis.suggestions.take(4).toList();

    return AlertDialog(
      key: const ValueKey<String>('capo_calculator_dialog'),
      title: Text(l10n.capoDialogTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.analysis.directiveCapo != null &&
                  widget.analysis.directiveCapo! > 0) ...[
                Text(
                  l10n.capoDirectiveHint(widget.analysis.directiveCapo!),
                  key: const ValueKey<String>('capo_directive_hint'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (current.soundingKey != null)
                Container(
                  key: const ValueKey<String>('capo_summary_banner'),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _selectedCapo == 0
                        ? l10n.capoOpenSummary(current.soundingKey!)
                        : l10n.capoSoundingSummary(
                            current.soundingKey!,
                            _selectedCapo,
                            current.playedKey ?? current.soundingKey!,
                          ),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: cs.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else
                Text(
                  l10n.capoNoChordsHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                l10n.capoFretLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var fret = 0; fret <= 9; fret++)
                    ChoiceChip(
                      key: ValueKey<String>('capo_fret_chip_$fret'),
                      label: Text(
                        fret == 0
                            ? l10n.capoNoCapoOption
                            : l10n.capoFretOption(fret),
                      ),
                      selected: _selectedCapo == fret,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _selectedCapo = fret),
                    ),
                ],
              ),
              if (widget.analysis.uniqueChords.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.capoSuggestedHeading,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: topSuggestions
                      .map((suggestion) {
                        final label = suggestion.capoFret == 0
                            ? '${l10n.capoOpenChoice(suggestion.playedKey ?? '')} · ${l10n.capoSuggestedOpenRatio(suggestion.openFriendlyCount, suggestion.totalChordCount)}'
                            : '${l10n.capoBadge(suggestion.capoFret)} (${suggestion.playedKey ?? ''}) · ${l10n.capoSuggestedOpenRatio(suggestion.openFriendlyCount, suggestion.totalChordCount)}';
                        return ActionChip(
                          key: ValueKey<String>(
                            'capo_suggestion_${suggestion.capoFret}',
                          ),
                          avatar: suggestion.capoFret == _selectedCapo
                              ? Icon(Icons.check, size: 16, color: cs.primary)
                              : null,
                          label: Text(label),
                          onPressed: () => setState(
                            () => _selectedCapo = suggestion.capoFret,
                          ),
                        );
                      })
                      .toList(growable: false),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.capoMappingHeading,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: cs.secondaryContainer,
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(
                              color: cs.primary.withValues(alpha: 0.4),
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          l10n.capoLegendOpen,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: cs.outlineVariant),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          l10n.capoLegendBarre,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  key: const ValueKey<String>('capo_chord_mapping_wrap'),
                  spacing: 6,
                  runSpacing: 6,
                  children: current.mappings
                      .map((mapping) {
                        final chipLabel = mapping.sounding == mapping.played
                            ? mapping.played
                            : '${mapping.sounding} → ${mapping.played}';
                        return ActionChip(
                          key: ValueKey<String>(
                            'capo_map_${mapping.sounding}_${mapping.played}',
                          ),
                          backgroundColor: mapping.isOpenFriendly
                              ? cs.secondaryContainer
                              : null,
                          label: Text(
                            chipLabel,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: mapping.isOpenFriendly
                                  ? cs.onSecondaryContainer
                                  : null,
                            ),
                          ),
                          onPressed: widget.onInspectChord == null
                              ? null
                              : () => widget.onInspectChord!(mapping.played),
                        );
                      })
                      .toList(growable: false),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (widget.currentTransposeSemitones != 0)
          TextButton(
            key: const ValueKey<String>('capo_reset_transpose_button'),
            onPressed: () => Navigator.of(context).pop(0),
            child: Text(l10n.capoResetSounding),
          ),
        TextButton(
          key: const ValueKey<String>('capo_close_button'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.chartsClose),
        ),
        if (_selectedCapo > 0)
          FilledButton(
            key: const ValueKey<String>('capo_apply_shapes_button'),
            onPressed: () => Navigator.of(
              context,
            ).pop(widget.currentTransposeSemitones - _selectedCapo),
            child: Text(l10n.capoApplyPlayedShapes),
          ),
      ],
    );
  }
}
