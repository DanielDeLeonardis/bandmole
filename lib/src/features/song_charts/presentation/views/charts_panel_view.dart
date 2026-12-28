import 'dart:async';

import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/audio/offline_audio_player.dart';
import 'package:bandmole/src/core/audio/offline_audio_synth.dart';
import 'package:bandmole/src/core/providers/offline_audio_player_provider.dart';
import 'package:bandmole/src/core/theme/app_typography.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_catalog.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_name_formatter.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_diagram_widget.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_search_dropdown.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_shorthand_help_dialog.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/circle_of_fifths_view.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/custom_tuning_dialog.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/instrument_l10n.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/licks_panel_view.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/scales_modes_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _ChartsStudioMode { chords, scales, circle, licks }

class ChartsPanelView extends ConsumerStatefulWidget {
  const ChartsPanelView({
    super.key,
    this.favoritesRepository,
    this.tuningRepository,
    this.lickRepository,
    this.activeSongKey,
    this.onInsertChordProDefine,
    this.onInsertChordInline,
    this.searchDebounce = const Duration(milliseconds: 120),
  });

  final ChordChartFavoritesRepository? favoritesRepository;
  final InstrumentTuningRepository? tuningRepository;
  final GuitarLickRepository? lickRepository;
  final String? activeSongKey;
  final ValueChanged<String>? onInsertChordProDefine;
  final ValueChanged<String>? onInsertChordInline;
  final Duration searchDebounce;

  @override
  ConsumerState<ChartsPanelView> createState() => _ChartsPanelViewState();
}

class _ChartsPanelViewState extends ConsumerState<ChartsPanelView> {
  late final TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();
  final FocusNode _scaleSearchFocusNode = FocusNode();
  final FocusNode _licksSearchFocusNode = FocusNode();
  Timer? _debounceTimer;
  _ChartsStudioMode _mode = _ChartsStudioMode.chords;
  int _scaleRootPitchClass = 0;
  String _scaleId = 'major';
  bool _scalePreferFlats = false;
  late final OfflineAudioPlayer _audioPlayer;
  String? _playingChartId;
  int _playSeq = 0;

  AppLocalizations get _l10n =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      EnglishAppLocalizations();

  @override
  void initState() {
    super.initState();
    _audioPlayer = ref.read(offlineAudioPlayerProvider);
    _searchController = TextEditingController(
      text: ref.read(songChartsControllerProvider).query,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(songChartsControllerProvider.notifier)
          .initialize(
            repository: widget.favoritesRepository,
            tuningRepository: widget.tuningRepository,
          );
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    unawaited(_audioPlayer.stop());
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scaleSearchFocusNode.dispose();
    _licksSearchFocusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounceTimer?.cancel();
    if (widget.searchDebounce <= Duration.zero || value.trim().isEmpty) {
      ref.read(songChartsControllerProvider.notifier).setQuery(value);
      return;
    }
    _debounceTimer = Timer(widget.searchDebounce, () {
      if (!mounted) return;
      ref.read(songChartsControllerProvider.notifier).setQuery(value);
    });
  }

  void _onSearchSubmitted(String value) {
    _debounceTimer?.cancel();
    ref.read(songChartsControllerProvider.notifier).setQuery(value);
  }

  void _clearSearch() {
    _debounceTimer?.cancel();
    _searchController.clear();
    ref.read(songChartsControllerProvider.notifier).setQuery('');
  }

  String _difficultyLabel(AppLocalizations l10n, ChordDifficulty difficulty) {
    switch (difficulty) {
      case ChordDifficulty.easy:
        return l10n.chartsDifficultyEasy;
      case ChordDifficulty.intermediate:
        return l10n.chartsDifficultyIntermediate;
      case ChordDifficulty.advanced:
        return l10n.chartsDifficultyAdvanced;
    }
  }

  String _aspectLabel(AppLocalizations l10n, ChordSearchAspect aspect) {
    switch (aspect) {
      case ChordSearchAspect.all:
        return l10n.chartsAspectAll;
      case ChordSearchAspect.diagrams:
        return l10n.chartsAspectDiagrams;
      case ChordSearchAspect.voicings:
        return l10n.chartsAspectVoicings;
      case ChordSearchAspect.fingerings:
        return l10n.chartsAspectFingerings;
    }
  }

  String _inversionFilterLabel(
    AppLocalizations l10n,
    ChordInversionFilter filter,
  ) {
    switch (filter) {
      case ChordInversionFilter.all:
        return l10n.chartsInversionAll;
      case ChordInversionFilter.root:
        return l10n.chartsInversionRoot;
      case ChordInversionFilter.first:
        return l10n.chartsInversionFirst;
      case ChordInversionFilter.second:
        return l10n.chartsInversionSecond;
      case ChordInversionFilter.third:
        return l10n.chartsInversionThird;
    }
  }

  Future<void> _openShorthandHelp() async {
    final l10n = _l10n;
    final selectedExample = await showDialog<String>(
      context: context,
      builder: (_) => ChordShorthandHelpDialog(l10n: l10n),
    );
    if (!mounted || selectedExample == null || selectedExample.trim().isEmpty) {
      return;
    }
    _debounceTimer?.cancel();
    _searchController.value = TextEditingValue(
      text: selectedExample,
      selection: TextSelection.collapsed(offset: selectedExample.length),
    );
    final notifier = ref.read(songChartsControllerProvider.notifier);
    if (ref.read(songChartsControllerProvider).showFavoritesOnly) {
      await notifier.setShowFavoritesOnly(
        false,
        repository: widget.favoritesRepository,
      );
      if (!mounted) return;
    }
    notifier.setQuery(selectedExample);
  }

  String _voicingLabel(AppLocalizations l10n, ChordChart chart) {
    final fret = chart.voicingFret;
    switch (chart.voicingType) {
      case ChordVoicingType.open:
        return l10n.chartsVoicingOpen;
      case ChordVoicingType.openRock:
        return l10n.chartsVoicingOpenRock;
      case ChordVoicingType.openSlash:
        return l10n.chartsVoicingOpenSlash;
      case ChordVoicingType.compactOpen:
        return l10n.chartsVoicingCompactOpen;
      case ChordVoicingType.barre:
        return fret != null
            ? l10n.chartsVoicingBarreAtFret(fret)
            : l10n.chartsVoicingBarre;
      case ChordVoicingType.slashVoicing:
        return fret != null
            ? l10n.chartsVoicingSlashAtFret(fret)
            : l10n.chartsVoicingOpenSlash;
      case ChordVoicingType.inversion:
        return fret != null
            ? l10n.chartsVoicingInversionAtFret(fret)
            : chart.voicingName;
      case ChordVoicingType.polychord:
        return fret != null
            ? l10n.chartsVoicingPolychordAtFret(fret)
            : (chart.voicingName.isNotEmpty
                  ? chart.voicingName
                  : l10n.chartsVoicingPolychord);
      case ChordVoicingType.openVoicing:
        return chart.isKeyboard
            ? chart.voicingName
            : l10n.chartsVoicingOpenVoicing;
      case ChordVoicingType.position:
        return fret != null
            ? l10n.chartsVoicingPosition(fret)
            : chart.voicingName;
      default:
        return chart.voicingName;
    }
  }

  String _errorMessage(AppLocalizations l10n, SongChartsError error) {
    switch (error) {
      case SongChartsError.loadFavoritesFailed:
        return l10n.chartsLoadFavoritesError;
      case SongChartsError.saveFavoriteFailed:
        return l10n.chartsSaveFavoriteError;
    }
  }

  Future<void> _copyDefine(ChordChart chart) async {
    await Clipboard.setData(ClipboardData(text: chart.toChordProDefine()));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(_l10n.chartsCopiedChordPro)));
  }

  Future<void> _playChordPreview(ChordChart chart, SongChartsState state) async {
    final player = ref.read(offlineAudioPlayerProvider);
    if (!player.isAvailable) return;
    if (_playingChartId == chart.id) {
      _playSeq++;
      setState(() => _playingChartId = null);
      await player.stop();
      return;
    }
    final tuning = BuiltInInstrumentCatalog.findTuning(
      chart.instrument,
      chart.tuningId,
      customTunings: state.customTunings,
    );
    final midiNotes = OfflineAudioSynth.midiNotesForChordChart(
      chart,
      tuning: tuning,
    );
    if (midiNotes.isEmpty) return;
    final seq = ++_playSeq;
    setState(() => _playingChartId = chart.id);
    final wav = OfflineAudioSynth.synthesizeChordWav(
      midiNotes,
      isKeyboard: chart.isKeyboard,
    );
    try {
      await player.playWav(wav);
    } finally {
      if (mounted && _playSeq == seq) {
        setState(() => _playingChartId = null);
      }
    }
  }

  Future<void> _openInstrumentPicker(SongChartsState state) async {
    final l10n = _l10n;
    final picked = await showDialog<ChordInstrument>(
      context: context,
      builder: (_) => InstrumentPickerDialog(
        selected: state.instrument,
        l10n: l10n,
      ),
    );
    if (!mounted || picked == null || picked == state.instrument) return;
    await ref
        .read(songChartsControllerProvider.notifier)
        .setInstrument(picked, repository: widget.favoritesRepository);
  }

  Future<void> _openCustomTuningDialog(SongChartsState state) async {
    final l10n = _l10n;
    final notifier = ref.read(songChartsControllerProvider.notifier);
    final instrumentCustomTunings = state.customTunings
        .where((t) => t.instrumentId == state.instrument.id)
        .toList(growable: false);
    await showDialog<void>(
      context: context,
      builder: (_) => CustomTuningDialog(
        instrument: state.instrument,
        existingCustomTunings: instrumentCustomTunings,
        l10n: l10n,
        onSave: (tuning) => notifier.saveCustomTuning(
          tuning,
          tuningRepository: widget.tuningRepository,
        ),
        onDelete: (tuningId) => notifier.deleteCustomTuning(
          tuningId,
          tuningRepository: widget.tuningRepository,
        ),
      ),
    );
  }

  Future<void> _jumpToChordFromTheory(String chordSymbol) async {
    _debounceTimer?.cancel();
    _searchController.value = TextEditingValue(
      text: chordSymbol,
      selection: TextSelection.collapsed(offset: chordSymbol.length),
    );
    final notifier = ref.read(songChartsControllerProvider.notifier);
    if (ref.read(songChartsControllerProvider).showFavoritesOnly) {
      await notifier.setShowFavoritesOnly(
        false,
        repository: widget.favoritesRepository,
      );
      if (!mounted) return;
    }
    notifier.setQuery(chordSymbol);
    setState(() => _mode = _ChartsStudioMode.chords);
  }

  void _jumpToScaleFromLick(
    int rootPitchClass,
    String scaleId,
    bool preferFlats,
  ) {
    setState(() {
      _scaleRootPitchClass = rootPitchClass;
      _scaleId = scaleId;
      _scalePreferFlats = preferFlats;
      _mode = _ChartsStudioMode.scales;
    });
  }

  void _focusActiveModeSearch(_ChartsStudioMode activeMode) {
    switch (activeMode) {
      case _ChartsStudioMode.chords:
        _searchFocusNode.requestFocus();
      case _ChartsStudioMode.scales:
        _scaleSearchFocusNode.requestFocus();
      case _ChartsStudioMode.licks:
        _licksSearchFocusNode.requestFocus();
      case _ChartsStudioMode.circle:
        break;
    }
  }

  IconData _modeIcon(_ChartsStudioMode mode) {
    switch (mode) {
      case _ChartsStudioMode.chords:
        return Icons.grid_view_rounded;
      case _ChartsStudioMode.scales:
        return Icons.stairs_outlined;
      case _ChartsStudioMode.circle:
        return Icons.donut_large_outlined;
      case _ChartsStudioMode.licks:
        return Icons.music_note_outlined;
    }
  }

  String _modeLabel(AppLocalizations l10n, _ChartsStudioMode mode) {
    switch (mode) {
      case _ChartsStudioMode.chords:
        return l10n.chartsModeChords;
      case _ChartsStudioMode.scales:
        return l10n.chartsModeScales;
      case _ChartsStudioMode.circle:
        return l10n.chartsModeCircle;
      case _ChartsStudioMode.licks:
        return l10n.chartsModeLicks;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final state = ref.watch(songChartsControllerProvider);
    final notifier = ref.read(songChartsControllerProvider.notifier);
    final theme = Theme.of(context);
    final instrumentName = localizedInstrumentName(l10n, state.instrument);
    final availableTunings = state.availableTunings;
    final activeTuning = availableTunings.contains(state.activeTuning)
        ? state.activeTuning
        : availableTunings.first;
    final tuningNotes = state.instrument.isKeyboard
        ? l10n.chartsKeyboardTuning
        : activeTuning.displayNotes;
    final visibleCharts = state.visibleCharts;
    final isPickerMode =
        widget.onInsertChordInline != null ||
        widget.onInsertChordProDefine != null;
    final activeMode = isPickerMode ? _ChartsStudioMode.chords : _mode;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
          _focusActiveModeSearch(activeMode);
        },
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): () {
          _focusActiveModeSearch(activeMode);
        },
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (activeMode == _ChartsStudioMode.chords &&
              _searchController.text.isNotEmpty) {
            _clearSearch();
          }
        },
        const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () {
          notifier.setInstrument(
            ChordInstrument.guitar,
            repository: widget.favoritesRepository,
          );
        },
        const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () {
          notifier.setInstrument(
            ChordInstrument.bass,
            repository: widget.favoritesRepository,
          );
        },
        const SingleActivator(LogicalKeyboardKey.digit3, alt: true): () {
          notifier.setInstrument(
            ChordInstrument.ukulele,
            repository: widget.favoritesRepository,
          );
        },
      },
      child: SingleChildScrollView(
        key: const ValueKey<String>('charts_results_scroll'),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isPickerMode) ...[
              Wrap(
                key: const ValueKey<String>('charts_studio_mode_bar'),
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final mode in _ChartsStudioMode.values)
                    ChoiceChip(
                      key: ValueKey<String>('charts_mode_${mode.name}'),
                      avatar: Icon(_modeIcon(mode), size: 16),
                      label: Text(_modeLabel(l10n, mode)),
                      selected: activeMode == mode,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        if (_mode != mode) {
                          _playSeq++;
                          _playingChartId = null;
                          unawaited(_audioPlayer.stop());
                        }
                        setState(() => _mode = mode);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            if (activeMode == _ChartsStudioMode.chords ||
                activeMode == _ChartsStudioMode.scales) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey<String>('charts_instrument_selector'),
                    onPressed: () => _openInstrumentPicker(state),
                    icon: Icon(
                      state.instrument.isKeyboard
                          ? Icons.piano
                          : Icons.music_note,
                      size: 18,
                    ),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            instrumentName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_drop_down, size: 18),
                      ],
                    ),
                  ),
                  if (!state.instrument.isKeyboard) ...[
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 184),
                      child: DropdownButtonHideUnderline(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: theme.colorScheme.outlineVariant,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: DropdownButton<InstrumentTuning>(
                            key: const ValueKey<String>('charts_tuning_selector'),
                            value: activeTuning,
                            isDense: true,
                            isExpanded: true,
                            items: availableTunings
                                .map(
                                  (tuning) => DropdownMenuItem<InstrumentTuning>(
                                    value: tuning,
                                    child: Text(
                                      tuning.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(growable: false),
                            onChanged: (selected) {
                              if (selected != null) {
                                notifier.setTuning(selected);
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey<String>('charts_manage_tunings_button'),
                      tooltip: l10n.chartsManageCustomTunings,
                      icon: const Icon(Icons.tune, size: 20),
                      onPressed: () => _openCustomTuningDialog(state),
                    ),
                  ],
                  Text(
                    state.instrument.isKeyboard
                        ? tuningNotes
                        : l10n.chartsStringTuning(tuningNotes),
                    key: const ValueKey<String>('charts_tuning_label'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            if (activeMode == _ChartsStudioMode.scales)
              ScalesModesView(
                instrument: state.instrument,
                tuning: activeTuning,
                leftHanded: state.leftHanded,
                l10n: l10n,
                initialRootPitchClass: _scaleRootPitchClass,
                initialScaleId: _scaleId,
                initialPreferFlats: _scalePreferFlats,
                searchFocusNode: _scaleSearchFocusNode,
                onOpenChord: _jumpToChordFromTheory,
              )
            else if (activeMode == _ChartsStudioMode.circle)
              CircleOfFifthsView(
                l10n: l10n,
                activeSongKey: widget.activeSongKey,
                onOpenChord: _jumpToChordFromTheory,
              )
            else if (activeMode == _ChartsStudioMode.licks)
              LicksPanelView(
                l10n: l10n,
                leftHanded: state.leftHanded,
                isNonGuitarInstrument:
                    state.instrument != ChordInstrument.guitar,
                searchFocusNode: _licksSearchFocusNode,
                repository: widget.lickRepository,
                onOpenScale: _jumpToScaleFromLick,
              )
            else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ChordSearchDropdown(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    l10n: l10n,
                    onQueryChanged: _onSearchChanged,
                    onSubmitted: _onSearchSubmitted,
                    onSelectChord: _onSearchSubmitted,
                    onClear: _clearSearch,
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: const ValueKey<String>('charts_shorthand_help_button'),
                  tooltip: l10n.chartsShorthandHelpTooltip,
                  icon: const Icon(Icons.help_outline),
                  onPressed: _openShorthandHelp,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final aspect in ChordSearchAspect.values)
                  ChoiceChip(
                    key: ValueKey<String>('charts_aspect_${aspect.name}'),
                    label: Text(_aspectLabel(l10n, aspect)),
                    selected: state.aspect == aspect,
                    onSelected: (_) => notifier.setAspect(aspect),
                  ),
                FilterChip(
                  key: const ValueKey<String>('charts_favorites_toggle'),
                  avatar: Icon(
                    state.showFavoritesOnly ? Icons.star : Icons.star_border,
                    size: 18,
                  ),
                  label: Text(l10n.chartsFavoritesCount(state.favorites.length)),
                  selected: state.showFavoritesOnly,
                  onSelected: (selected) => notifier.setShowFavoritesOnly(
                    selected,
                    repository: widget.favoritesRepository,
                  ),
                ),
                if (state.showFavoritesOnly)
                  FilterChip(
                    key: const ValueKey<String>('charts_all_instruments_toggle'),
                    label: Text(l10n.chartsAllInstruments),
                    selected: state.showAllInstrumentsFavorites,
                    onSelected: (selected) =>
                        notifier.setShowAllInstrumentsFavorites(
                          selected,
                          repository: widget.favoritesRepository,
                        ),
                  ),
                if (!state.instrument.isKeyboard)
                  FilterChip(
                    key: const ValueKey<String>('charts_left_handed_toggle'),
                    label: Text(l10n.chartsLeftHanded),
                    selected: state.leftHanded,
                    onSelected: notifier.setLeftHanded,
                  ),
              ],
            ),
            if (!state.showFavoritesOnly &&
                state.searchResult.parsedChord != null &&
                state
                        .searchResult
                        .parsedChord!
                        .availableInversionFilters
                        .length >
                    2) ...[
              const SizedBox(height: 8),
              Wrap(
                key: const ValueKey<String>('charts_inversion_bar'),
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${l10n.chartsInversionLabel}:',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  for (final filter
                      in state
                          .searchResult
                          .parsedChord!
                          .availableInversionFilters)
                    ChoiceChip(
                      key: ValueKey<String>('charts_inversion_${filter.id}'),
                      label: Text(_inversionFilterLabel(l10n, filter)),
                      selected: state.inversionFilter == filter,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => notifier.setInversionFilter(filter),
                    ),
                ],
              ),
            ],
            if (state.error != null) ...[
              const SizedBox(height: 8),
              MaterialBanner(
                key: const ValueKey<String>('charts_error_banner'),
                content: Text(_errorMessage(l10n, state.error!)),
                actions: [
                  TextButton(
                    onPressed: notifier.clearError,
                    child: Text(l10n.editorDismiss),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            _buildSummaryBanner(l10n, state, instrumentName, theme),
            const SizedBox(height: 8),
            _buildResultsBody(
              l10n: l10n,
              state: state,
              visibleCharts: visibleCharts,
              instrumentName: instrumentName,
              notifier: notifier,
            ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryBanner(
    AppLocalizations l10n,
    SongChartsState state,
    String instrumentName,
    ThemeData theme,
  ) {
    final hasCatalogSuggestions =
        state.searchResult.isInvalidQuery &&
        !state.showFavoritesOnly &&
        ChordCatalog.search(state.query, limit: 1).isNotEmpty;
    final String text;
    if (state.showFavoritesOnly) {
      final scope = state.showAllInstrumentsFavorites
          ? l10n.chartsAllInstruments
          : instrumentName;
      text = '${l10n.chartsFavorites} • $scope';
    } else if (hasCatalogSuggestions) {
      text = l10n.chartsSelectCatalogSuggestion;
    } else if (state.searchResult.isInvalidQuery) {
      text = l10n.chartsInvalidQuery;
    } else if (state.searchResult.isStarterSet) {
      text = '${l10n.chartsStarterHeading} • $instrumentName';
    } else {
      final parsed = state.searchResult.parsedChord;
      final baseSummary = l10n.chartsResultsSummary(
        state.searchResult.charts.length,
        parsed?.canonicalName ?? state.query,
      );
      final fullName = parsed != null ? ChordNameFormatter.fullName(parsed) : '';
      text = fullName.isNotEmpty ? '$baseSummary — $fullName' : baseSummary;
    }

    return Text(
      text,
      key: const ValueKey<String>('charts_summary_text'),
      style: theme.textTheme.labelLarge?.copyWith(
        color:
            state.searchResult.isInvalidQuery &&
                !state.showFavoritesOnly &&
                !hasCatalogSuggestions
            ? theme.colorScheme.error
            : theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  Widget _buildResultsBody({
    required AppLocalizations l10n,
    required SongChartsState state,
    required List<ChordChart> visibleCharts,
    required String instrumentName,
    required SongChartsController notifier,
  }) {
    if (state.showFavoritesOnly && visibleCharts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.star_border_rounded,
                size: 40,
                color: Theme.of(
                  context,
                ).colorScheme.onSurfaceVariant.withValues(alpha: 0.65),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.chartsNoFavorites(
                  state.showAllInstrumentsFavorites
                      ? l10n.chartsAllInstruments
                      : instrumentName,
                ),
                key: const ValueKey<String>('charts_empty_favorites'),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    if (!state.showFavoritesOnly && state.searchResult.isInvalidQuery) {
      final hasCatalogSuggestions = ChordCatalog.search(
        state.query,
        limit: 1,
      ).isNotEmpty;
      if (hasCatalogSuggestions) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: Center(
            child: Text(
              l10n.chartsSelectCatalogSuggestion,
              key: const ValueKey<String>('charts_catalog_suggestion_prompt'),
              textAlign: TextAlign.center,
            ),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_outlined,
                size: 38,
                color: Theme.of(
                  context,
                ).colorScheme.error.withValues(alpha: 0.75),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.chartsInvalidQuery,
                key: const ValueKey<String>('charts_invalid_query'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.chartsEmptyHint,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (visibleCharts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.music_off_outlined,
                size: 38,
                color: Theme.of(
                  context,
                ).colorScheme.onSurfaceVariant.withValues(alpha: 0.65),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.chartsNoResults(state.query, instrumentName),
                key: const ValueKey<String>('charts_no_results'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.chartsEmptyHint,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final columnCount = (maxWidth / 340).floor().clamp(1, 5);
        final cardWidth = (maxWidth - ((columnCount - 1) * 12)) / columnCount;
        final resolvedCardWidth = maxWidth <= 240.0
            ? maxWidth
            : cardWidth.clamp(240.0, maxWidth);

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: visibleCharts
              .map(
                (chart) => SizedBox(
                  width: resolvedCardWidth,
                  child: _ChordChartCard(
                    chart: chart,
                    aspect: state.aspect,
                    isFavorite: state.isFavorite(chart),
                    leftHanded: state.leftHanded,
                    showAllVoicingsAction: state.showFavoritesOnly,
                    instrumentBadge: state.showAllInstrumentsFavorites
                        ? localizedInstrumentName(l10n, chart.instrument)
                        : null,
                    tuningBadge:
                        state.showFavoritesOnly &&
                            chart.tuningId != InstrumentTuning.standardId
                        ? BuiltInInstrumentCatalog.findTuning(
                            chart.instrument,
                            chart.tuningId,
                            customTunings: state.customTunings,
                          ).name
                        : null,
                    l10n: l10n,
                    voicingLabel: _voicingLabel(l10n, chart),
                    difficultyLabel: _difficultyLabel(
                      l10n,
                      chart.ranking.difficulty,
                    ),
                    onToggleFavorite: () => notifier.toggleFavorite(
                      chart,
                      repository: widget.favoritesRepository,
                    ),
                    isPlaying: _playingChartId == chart.id,
                    onPlayPreview:
                        ref.watch(offlineAudioPlayerProvider).isAvailable
                        ? () => _playChordPreview(chart, state)
                        : null,
                    onCopyDefine: () => _copyDefine(chart),
                    onInsertInline: widget.onInsertChordInline == null
                        ? null
                        : () => widget.onInsertChordInline!(chart.chordName),
                    onInsertDefine: widget.onInsertChordProDefine == null
                        ? null
                        : () => widget.onInsertChordProDefine!(
                            chart.toChordProDefine(),
                          ),
                    onShowAllVoicings: () {
                      _searchController.text = chart.chordName;
                      notifier.inspectFavoriteVoicings(
                        chart,
                        repository: widget.favoritesRepository,
                      );
                    },
                  ),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }
}

class _ChordChartCard extends StatelessWidget {
  const _ChordChartCard({
    required this.chart,
    required this.aspect,
    required this.isFavorite,
    required this.leftHanded,
    required this.showAllVoicingsAction,
    required this.l10n,
    required this.voicingLabel,
    required this.difficultyLabel,
    required this.onToggleFavorite,
    required this.onCopyDefine,
    required this.onShowAllVoicings,
    this.isPlaying = false,
    this.onPlayPreview,
    this.instrumentBadge,
    this.tuningBadge,
    this.onInsertInline,
    this.onInsertDefine,
  });

  final ChordChart chart;
  final ChordSearchAspect aspect;
  final bool isFavorite;
  final bool leftHanded;
  final bool showAllVoicingsAction;
  final String? instrumentBadge;
  final String? tuningBadge;
  final AppLocalizations l10n;
  final String voicingLabel;
  final String difficultyLabel;
  final VoidCallback onToggleFavorite;
  final bool isPlaying;
  final VoidCallback? onPlayPreview;
  final VoidCallback onCopyDefine;
  final VoidCallback? onInsertInline;
  final VoidCallback? onInsertDefine;
  final VoidCallback onShowAllVoicings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showDiagram =
        aspect == ChordSearchAspect.all || aspect == ChordSearchAspect.diagrams;
    final showVoicing =
        aspect == ChordSearchAspect.all || aspect == ChordSearchAspect.voicings;
    final showFingering =
        aspect == ChordSearchAspect.all ||
        aspect == ChordSearchAspect.fingerings;
    final fullName = ChordNameFormatter.fullNameForSymbol(chart.chordName);

    return Card(
      key: ValueKey<String>('chart_card_${chart.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chart.chordName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (fullName.isNotEmpty)
                        Text(
                          fullName,
                          key: ValueKey<String>('chart_full_name_${chart.id}'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      Text(
                        voicingLabel,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onInsertInline != null)
                  IconButton(
                    key: ValueKey<String>('chart_insert_inline_${chart.id}'),
                    tooltip: l10n.chartsInsertInlineChord,
                    icon: const Icon(Icons.music_note_outlined, size: 18),
                    onPressed: onInsertInline,
                  ),
                if (onInsertDefine != null)
                  IconButton(
                    key: ValueKey<String>('chart_insert_${chart.id}'),
                    tooltip: l10n.chartsInsertDefine,
                    icon: const Icon(Icons.add_circle_outline, size: 18),
                    onPressed: onInsertDefine,
                  ),
                IconButton(
                  key: ValueKey<String>('chart_play_${chart.id}'),
                  tooltip: onPlayPreview != null
                      ? (isPlaying
                            ? l10n.audioStopTooltip
                            : l10n.audioPlayChordTooltip)
                      : l10n.audioUnavailableTooltip,
                  icon: Icon(
                    isPlaying
                        ? Icons.stop_circle_outlined
                        : Icons.volume_up_outlined,
                    size: 18,
                    color: isPlaying ? theme.colorScheme.primary : null,
                  ),
                  onPressed: onPlayPreview,
                ),
                IconButton(
                  key: ValueKey<String>('chart_copy_${chart.id}'),
                  tooltip: l10n.chartsCopyChordPro,
                  icon: const Icon(Icons.copy, size: 18),
                  onPressed: onCopyDefine,
                ),
                IconButton(
                  key: ValueKey<String>('chart_favorite_${chart.id}'),
                  tooltip: isFavorite
                      ? l10n.chartsRemoveFavorite
                      : l10n.chartsSaveFavorite,
                  icon: Icon(
                    isFavorite ? Icons.star : Icons.star_border,
                    color: isFavorite ? theme.colorScheme.primary : null,
                  ),
                  onPressed: onToggleFavorite,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (instrumentBadge != null)
                  _InfoBadge(label: instrumentBadge!),
                if (tuningBadge != null) _InfoBadge(label: tuningBadge!),
                _InfoBadge(
                  label: chart.source == ChordChartSource.builtIn
                      ? l10n.chartsSourceBuiltIn
                      : l10n.chartsSourceGenerated,
                  highlighted: chart.source == ChordChartSource.builtIn,
                ),
                _InfoBadge(label: difficultyLabel),
                _InfoBadge(
                  label: l10n.chartsConfidence(chart.ranking.confidencePercent),
                ),
              ],
            ),
            if (showDiagram) ...[
              const SizedBox(height: 10),
              Center(
                child: ChordDiagramWidget(
                  key: ValueKey<String>('chart_diagram_${chart.id}'),
                  chart: chart,
                  leftHanded: leftHanded,
                  showFingers:
                      aspect == ChordSearchAspect.all ||
                      aspect == ChordSearchAspect.fingerings,
                ),
              ),
            ],
            if (showVoicing) ...[
              const SizedBox(height: 8),
              if (chart.isPolychord &&
                  chart.polychordUpperLabel != null &&
                  chart.polychordLowerLabel != null)
                Padding(
                  key: ValueKey<String>('chart_polychord_layers_${chart.id}'),
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${l10n.chartsPolychordUpperLabel}: ${chart.polychordUpperLabel}',
                        style: AppTypography.monospaceStyle(
                          base: theme.textTheme.bodySmall,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      Text(
                        '${l10n.chartsPolychordLowerLabel}: ${chart.polychordLowerLabel}',
                        style: AppTypography.monospaceStyle(
                          base: theme.textTheme.bodySmall,
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                '${l10n.chartsVoicingNotes}: ${chart.notes.join(' ')}',
                key: ValueKey<String>('chart_voicing_${chart.id}'),
                style: AppTypography.monospaceStyle(
                  base: theme.textTheme.bodySmall,
                ),
              ),
              Text(
                '${l10n.chartsVoicingIntervals}: ${chart.intervals.join(' ')}',
                style: AppTypography.monospaceStyle(
                  base: theme.textTheme.bodySmall,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (showFingering) ...[
              const SizedBox(height: 8),
              if (chart.isKeyboard)
                Text(
                  '${l10n.chartsKeysLabel}: ${chart.notes.join(' ')}',
                  key: ValueKey<String>('chart_fingering_${chart.id}'),
                  style: AppTypography.monospaceStyle(
                    base: theme.textTheme.bodySmall,
                  ),
                )
              else ...[
                Text(
                  '${l10n.chartsFretsLabel}: ${chart.fretDisplayString}',
                  key: ValueKey<String>('chart_fingering_${chart.id}'),
                  style: AppTypography.monospaceStyle(
                    base: theme.textTheme.bodySmall,
                  ),
                ),
                Text(
                  '${l10n.chartsFingersLabel}: ${chart.fingerDisplayString} (${l10n.chartsFretSpanLabel(chart.fretSpan)})',
                  style: AppTypography.monospaceStyle(
                    base: theme.textTheme.bodySmall,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (chart.barres.isNotEmpty)
                  Text(
                    l10n.chartsBarreLabel(chart.barres.first.fret),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ],
            if (showAllVoicingsAction) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  key: ValueKey<String>('chart_all_voicings_${chart.id}'),
                  onPressed: onShowAllVoicings,
                  child: Text(l10n.chartsShowAllVoicings),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({required this.label, this.highlighted = false});

  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: highlighted
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: highlighted
              ? theme.colorScheme.onPrimaryContainer
              : theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
