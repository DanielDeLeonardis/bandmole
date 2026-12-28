import 'dart:async';

import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/audio/offline_audio_player.dart';
import 'package:bandmole/src/core/audio/offline_audio_synth.dart';
import 'package:bandmole/src/core/providers/offline_audio_player_provider.dart';
import 'package:bandmole/src/core/theme/app_typography.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/scale_library.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/scale_fretboard_widget.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/scales_modes_help_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Interactive Scales & Modes workspace synchronized with the active
/// instrument, alternate tuning, and left-handed setting.
class ScalesModesView extends ConsumerStatefulWidget {
  const ScalesModesView({
    super.key,
    required this.instrument,
    required this.tuning,
    required this.leftHanded,
    required this.l10n,
    required this.onOpenChord,
    this.initialRootPitchClass = 0,
    this.initialScaleId = 'major',
    this.initialPreferFlats = false,
    this.searchFocusNode,
  });

  final ChordInstrument instrument;
  final InstrumentTuning tuning;
  final bool leftHanded;
  final AppLocalizations l10n;
  final ValueChanged<String> onOpenChord;
  final int initialRootPitchClass;
  final String initialScaleId;
  final bool initialPreferFlats;
  final FocusNode? searchFocusNode;

  @override
  ConsumerState<ScalesModesView> createState() => _ScalesModesViewState();
}

class _ScalesModesViewState extends ConsumerState<ScalesModesView> {
  final TextEditingController _scaleSearchController = TextEditingController();
  late int _rootPitchClass;
  late String _selectedScaleId;
  late bool _preferFlats;
  ScaleFamily? _selectedFamily;
  bool _showRelativeComparison = false;
  bool _showDegrees = false;
  bool _showSevenths = false;
  ScalePositionBox _positionBox = ScalePositionBox.fullNeck;
  late final OfflineAudioPlayer _audioPlayer;
  bool _isPlayingScale = false;
  int _playSeq = 0;

  @override
  void initState() {
    super.initState();
    _audioPlayer = ref.read(offlineAudioPlayerProvider);
    _rootPitchClass = widget.initialRootPitchClass;
    _selectedScaleId = widget.initialScaleId;
    _preferFlats = widget.initialPreferFlats;
  }

  @override
  void didUpdateWidget(covariant ScalesModesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialRootPitchClass != widget.initialRootPitchClass ||
        oldWidget.initialScaleId != widget.initialScaleId ||
        oldWidget.initialPreferFlats != widget.initialPreferFlats) {
      _rootPitchClass = widget.initialRootPitchClass;
      _selectedScaleId = widget.initialScaleId;
      _preferFlats = widget.initialPreferFlats;
    }
  }

  @override
  void dispose() {
    unawaited(_audioPlayer.stop());
    _scaleSearchController.dispose();
    super.dispose();
  }

  String _familyLabel(ScaleFamily? family) {
    final l10n = widget.l10n;
    switch (family) {
      case null:
        return l10n.theoryFamilyAll;
      case ScaleFamily.diatonicAndCore:
        return l10n.theoryFamilyDiatonic;
      case ScaleFamily.modes:
        return l10n.theoryFamilyModes;
      case ScaleFamily.syntheticAndWorld:
        return l10n.theoryFamilySynthetic;
    }
  }

  String _boxLabel(ScalePositionBox box) {
    final l10n = widget.l10n;
    switch (box) {
      case ScalePositionBox.fullNeck:
        return l10n.theoryPositionFullNeck;
      case ScalePositionBox.box1:
        return l10n.theoryPositionBox(1);
      case ScalePositionBox.box2:
        return l10n.theoryPositionBox(2);
      case ScalePositionBox.box3:
        return l10n.theoryPositionBox(3);
      case ScalePositionBox.box4:
        return l10n.theoryPositionBox(4);
      case ScalePositionBox.box5:
        return l10n.theoryPositionBox(5);
    }
  }

  Future<void> _openHelp() async {
    final l10n = widget.l10n;
    await showDialog<void>(
      context: context,
      builder: (_) => ScalesModesHelpDialog(l10n: l10n),
    );
  }

  Future<void> _playScalePreview(ScaleDefinition scale) async {
    final player = ref.read(offlineAudioPlayerProvider);
    if (!player.isAvailable) return;
    if (_isPlayingScale) {
      _playSeq++;
      setState(() => _isPlayingScale = false);
      await player.stop();
      return;
    }
    final seq = ++_playSeq;
    setState(() => _isPlayingScale = true);
    final rootMidi = 60 + _rootPitchClass;
    final midiNotes = <int>[
      for (final interval in scale.intervals) rootMidi + interval,
      rootMidi + 12,
    ];
    try {
      await player.playWav(OfflineAudioSynth.synthesizeScaleWav(midiNotes));
    } finally {
      if (mounted && _playSeq == seq) {
        setState(() => _isPlayingScale = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = widget.l10n;

    final filteredScales = ScaleLibrary.search(
      _scaleSearchController.text,
      family: _selectedFamily,
    );
    final activeScale = filteredScales.any((s) => s.id == _selectedScaleId)
        ? ScaleLibrary.byId(_selectedScaleId)
        : (filteredScales.isNotEmpty
              ? filteredScales.first
              : ScaleLibrary.byId(_selectedScaleId));
    final instance = ScaleLibrary.build(
      rootPitchClass: _rootPitchClass,
      scale: activeScale,
      preferFlats: _preferFlats,
    );

    final characteristicLabels = <String>[];
    for (var i = 0; i < activeScale.intervals.length; i++) {
      if (activeScale.characteristicIntervals.contains(
        activeScale.intervals[i],
      )) {
        characteristicLabels.add(
          '${activeScale.degreeLabels[i]} (${instance.notes[i]})',
        );
      }
    }

    return Column(
      key: const ValueKey<String>('scales_modes_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Root selector & flat enharmonic toggle
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${l10n.theoryRootLabel}:',
              style: theme.textTheme.labelMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            for (var pc = 0; pc < 12; pc++)
              ChoiceChip(
                key: ValueKey<String>('scale_root_$pc'),
                label: Text(
                  ScaleLibrary.rootNameFor(pc, preferFlats: _preferFlats),
                ),
                selected: _rootPitchClass == pc,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _rootPitchClass = pc),
              ),
            FilterChip(
              key: const ValueKey<String>('scale_prefer_flats'),
              label: Text(l10n.theoryPreferFlats),
              selected: _preferFlats,
              visualDensity: VisualDensity.compact,
              onSelected: (value) => setState(() => _preferFlats = value),
            ),
            IconButton(
              key: const ValueKey<String>('scales_help_button'),
              tooltip: l10n.scalesHelpTooltip,
              icon: const Icon(Icons.help_outline),
              visualDensity: VisualDensity.compact,
              onPressed: _openHelp,
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 2. Family filter, search box, and scale dropdown
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              key: const ValueKey<String>('scale_family_all'),
              label: Text(_familyLabel(null)),
              selected: _selectedFamily == null,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => setState(() => _selectedFamily = null),
            ),
            for (final family in ScaleFamily.values)
              ChoiceChip(
                key: ValueKey<String>('scale_family_${family.id}'),
                label: Text(_familyLabel(family)),
                selected: _selectedFamily == family,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _selectedFamily = family),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: TextField(
                key: const ValueKey<String>('scale_search_input'),
                controller: _scaleSearchController,
                focusNode: widget.searchFocusNode,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.theoryScaleSearchHint,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _scaleSearchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.chartsClearSearch,
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _scaleSearchController.clear();
                            setState(() {});
                          },
                        ),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            if (filteredScales.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: DropdownButtonHideUnderline(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: cs.outlineVariant),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButton<String>(
                      key: const ValueKey<String>('scale_selector_dropdown'),
                      value: activeScale.id,
                      isDense: true,
                      isExpanded: true,
                      items: filteredScales
                          .map(
                            (scale) => DropdownMenuItem<String>(
                              value: scale.id,
                              child: Text(
                                scale.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _selectedScaleId = value);
                        }
                      },
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // 3. Summary & Parallel vs Relative comparison card
        Card(
          key: const ValueKey<String>('scale_summary_card'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${instance.rootName} ${activeScale.name}',
                      key: const ValueKey<String>('scale_title_text'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    IconButton(
                      key: const ValueKey<String>('scales_play_button'),
                      tooltip: ref.watch(offlineAudioPlayerProvider).isAvailable
                          ? (_isPlayingScale
                                ? l10n.audioStopTooltip
                                : l10n.audioPlayScaleTooltip)
                          : l10n.audioUnavailableTooltip,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        _isPlayingScale
                            ? Icons.stop_circle_outlined
                            : Icons.volume_up_outlined,
                        size: 18,
                        color: _isPlayingScale ? cs.primary : null,
                      ),
                      onPressed:
                          ref.watch(offlineAudioPlayerProvider).isAvailable
                          ? () => _playScalePreview(activeScale)
                          : null,
                    ),
                    ChoiceChip(
                      key: const ValueKey<String>('scale_compare_parallel'),
                      label: Text(l10n.theoryCompareParallel),
                      selected: !_showRelativeComparison,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) =>
                          setState(() => _showRelativeComparison = false),
                    ),
                    ChoiceChip(
                      key: const ValueKey<String>('scale_compare_relative'),
                      label: Text(l10n.theoryCompareRelative),
                      selected: _showRelativeComparison,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) =>
                          setState(() => _showRelativeComparison = true),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${instance.notes.join('  ')}   ·   ${activeScale.formula}',
                  key: const ValueKey<String>('scale_notes_formula'),
                  style: AppTypography.monospaceStyle(
                    base: theme.textTheme.bodyMedium,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${activeScale.mood} — ${activeScale.genreNotes}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                if (_showRelativeComparison &&
                    instance.relativeParentSummary != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    l10n.theoryParentKey(instance.relativeParentSummary!),
                    key: const ValueKey<String>('scale_parent_key_text'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (characteristicLabels.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${l10n.theoryCharacteristicIntervals}:',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      for (final badge in characteristicLabels)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.secondaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            badge,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: cs.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // 4. Display mode (Notes vs Degrees) + Position Box filter
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              key: const ValueKey<String>('scale_display_notes'),
              label: Text(l10n.theoryDisplayNotes),
              selected: !_showDegrees,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => setState(() => _showDegrees = false),
            ),
            ChoiceChip(
              key: const ValueKey<String>('scale_display_degrees'),
              label: Text(l10n.theoryDisplayDegrees),
              selected: _showDegrees,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => setState(() => _showDegrees = true),
            ),
            if (!widget.instrument.isKeyboard) ...[
              const SizedBox(width: 6),
              Text(
                '${l10n.theoryPositionLabel}:',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              for (final box in ScalePositionBox.values)
                ChoiceChip(
                  key: ValueKey<String>('scale_box_${box.id}'),
                  label: Text(_boxLabel(box)),
                  selected: _positionBox == box,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _positionBox = box),
                ),
            ],
          ],
        ),
        const SizedBox(height: 8),

        // 5. Multi-instrument fretboard / keyboard visualization
        Card(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: ScaleFretboardWidget(
              instance: instance,
              instrument: widget.instrument,
              tuning: widget.tuning,
              positionBox: _positionBox,
              showDegrees: _showDegrees,
              leftHanded: widget.leftHanded,
            ),
          ),
        ),
        const SizedBox(height: 10),

        // 6. Diatonic chords bar (tapping jumps directly to Chords!)
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.theoryDiatonicChordsHeading,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            FilterChip(
              key: const ValueKey<String>('scale_diatonic_sevenths_toggle'),
              label: Text(l10n.theoryShowSevenths),
              selected: _showSevenths,
              visualDensity: VisualDensity.compact,
              onSelected: (v) => setState(() => _showSevenths = v),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          key: const ValueKey<String>('scale_diatonic_chords_bar'),
          spacing: 8,
          runSpacing: 6,
          children: instance.diatonicChords
              .map((chord) {
                final symbol = _showSevenths && chord.seventhSymbol != null
                    ? chord.seventhSymbol!
                    : chord.triadSymbol;
                return ActionChip(
                  key: ValueKey<String>(
                    'scale_diatonic_chord_${chord.degreeIndex}_$symbol',
                  ),
                  label: Text('${chord.romanNumeral}  $symbol'),
                  onPressed: () => widget.onOpenChord(symbol),
                );
              })
              .toList(growable: false),
        ),
      ],
    );
  }
}
