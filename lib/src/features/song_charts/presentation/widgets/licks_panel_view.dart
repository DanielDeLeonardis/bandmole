import 'dart:async';

import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/audio/offline_audio_player.dart';
import 'package:bandmole/src/core/audio/offline_audio_synth.dart';
import 'package:bandmole/src/core/providers/offline_audio_player_provider.dart';
import 'package:bandmole/src/core/theme/app_typography.dart';
import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/song_charts/domain/built_in_guitar_licks.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_charts/domain/scale_library.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/guitar_lick_repository_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/custom_lick_dialog.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/lick_tab_help_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Offline Guitar Licks library with 42+ curated style licks, live key
/// transposition (`-6..+6`), favorites, custom lick CRUD, scale jump, and
/// one-tap ChordPro `{start_of_tab}` export.
class LicksPanelView extends ConsumerStatefulWidget {
  const LicksPanelView({
    super.key,
    required this.l10n,
    required this.leftHanded,
    required this.onOpenScale,
    this.isNonGuitarInstrument = false,
    this.searchFocusNode,
    this.repository,
  });

  final AppLocalizations l10n;
  final bool leftHanded;
  final void Function(int rootPitchClass, String scaleId, bool preferFlats)
  onOpenScale;
  final bool isNonGuitarInstrument;
  final FocusNode? searchFocusNode;
  final GuitarLickRepository? repository;

  @override
  ConsumerState<LicksPanelView> createState() => _LicksPanelViewState();
}

class _LicksPanelViewState extends ConsumerState<LicksPanelView> {
  final TextEditingController _searchController = TextEditingController();
  List<GuitarLick> _licks = BuiltInGuitarLicks.all;
  Set<String> _favoriteIds = <String>{};
  LickStyle? _selectedStyle;
  LickDifficulty? _selectedDifficulty;
  bool _favoritesOnly = false;
  int _transposeSemitones = 0;
  String? _errorMessage;
  late final OfflineAudioPlayer _audioPlayer;
  String? _playingLickId;
  int _playSeq = 0;

  GuitarLickRepository get _repo =>
      widget.repository ?? ref.read(guitarLickRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _audioPlayer = ref.read(offlineAudioPlayerProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadData();
    });
  }

  @override
  void dispose() {
    unawaited(_audioPlayer.stop());
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _playLickPreview(GuitarLick lick) async {
    final player = ref.read(offlineAudioPlayerProvider);
    if (!player.isAvailable) return;
    if (_playingLickId == lick.id) {
      _playSeq++;
      setState(() => _playingLickId = null);
      await player.stop();
      return;
    }
    final seq = ++_playSeq;
    setState(() => _playingLickId = lick.id);
    try {
      await player.playWav(
        OfflineAudioSynth.synthesizeLickWav(
          lick,
          transposeSemitones: _transposeSemitones,
        ),
      );
    } finally {
      if (mounted && _playSeq == seq) {
        setState(() => _playingLickId = null);
      }
    }
  }

  Future<void> _loadData() async {
    try {
      final licks = await _repo.loadLicks();
      final favs = await _repo.loadFavoriteLickIds();
      if (!mounted) return;
      setState(() {
        _licks = licks.isEmpty ? BuiltInGuitarLicks.all : licks;
        _favoriteIds = favs;
        _errorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _licks = BuiltInGuitarLicks.all;
        _errorMessage = widget.l10n.licksLoadError;
      });
    }
  }

  Future<void> _toggleFavorite(String lickId) async {
    try {
      await _repo.toggleFavoriteLick(lickId);
      final favs = await _repo.loadFavoriteLickIds();
      if (!mounted) return;
      setState(() {
        _favoriteIds = favs;
        _errorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = widget.l10n.licksSaveError);
    }
  }

  Future<void> _openTabHelpDialog() async {
    final l10n = widget.l10n;
    await showDialog<void>(
      context: context,
      builder: (_) => LickTabHelpDialog(l10n: l10n),
    );
  }

  Future<void> _openCustomLickDialog({GuitarLick? existing}) async {
    final l10n = widget.l10n;
    final saved = await showDialog<GuitarLick>(
      context: context,
      builder: (_) => CustomLickDialog(
        l10n: l10n,
        existing: existing,
        onDelete: existing == null
            ? null
            : () async {
                try {
                  await _repo.deleteCustomLick(existing.id);
                  if (mounted) await _loadData();
                } catch (_) {
                  if (mounted) {
                    setState(() => _errorMessage = widget.l10n.licksSaveError);
                  }
                }
              },
      ),
    );
    if (!mounted || saved == null) return;
    try {
      await _repo.saveCustomLick(saved);
      if (!mounted) return;
      await _loadData();
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = widget.l10n.licksSaveError);
    }
  }

  Future<void> _copyTab(GuitarLick lick) async {
    final text = lick.toChordProTabBlock(
      transposeSemitones: _transposeSemitones,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(widget.l10n.licksCopiedTab(lick.title))),
      );
  }

  String _styleLabel(LickStyle? style) {
    final l10n = widget.l10n;
    switch (style) {
      case null:
        return l10n.licksStyleAll;
      case LickStyle.rock:
        return l10n.licksStyleRock;
      case LickStyle.blues:
        return l10n.licksStyleBlues;
      case LickStyle.jazz:
        return l10n.licksStyleJazz;
      case LickStyle.country:
        return l10n.licksStyleCountry;
      case LickStyle.funk:
        return l10n.licksStyleFunk;
      case LickStyle.acousticFolk:
        return l10n.licksStyleAcousticFolk;
      case LickStyle.metalHardRock:
        return l10n.licksStyleMetalHardRock;
    }
  }

  String _difficultyLabel(LickDifficulty? difficulty) {
    final l10n = widget.l10n;
    switch (difficulty) {
      case null:
        return l10n.licksDifficultyAll;
      case LickDifficulty.beginner:
        return l10n.licksDifficultyBeginner;
      case LickDifficulty.intermediate:
        return l10n.licksDifficultyIntermediate;
      case LickDifficulty.advanced:
        return l10n.licksDifficultyAdvanced;
    }
  }

  List<GuitarLick> get _filteredLicks {
    final query = _searchController.text.trim().toLowerCase();
    return _licks
        .where((lick) {
          if (_selectedStyle != null && lick.style != _selectedStyle) {
            return false;
          }
          if (_selectedDifficulty != null &&
              lick.difficulty != _selectedDifficulty) {
            return false;
          }
          if (_favoritesOnly && !_favoriteIds.contains(lick.id)) {
            return false;
          }
          if (query.isEmpty) return true;
          final scaleName = ScaleLibrary.byId(lick.scaleId).name.toLowerCase();
          return lick.title.toLowerCase().contains(query) ||
              lick.chordContext.toLowerCase().contains(query) ||
              lick.description.toLowerCase().contains(query) ||
              lick.defaultKey.toLowerCase().contains(query) ||
              scaleName.contains(query);
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataTransferImportRevisionProvider, (prev, next) {
      if (prev != null && next != prev && mounted) {
        _loadData();
      }
    });

    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = widget.l10n;
    final visible = _filteredLicks;

    return Column(
      key: const ValueKey<String>('licks_panel_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_errorMessage != null) ...[
          MaterialBanner(
            key: const ValueKey<String>('licks_error_banner'),
            content: Text(_errorMessage!),
            actions: [
              TextButton(
                onPressed: () => setState(() => _errorMessage = null),
                child: Text(l10n.editorDismiss),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        // 1. Search + Add Custom Lick + Transpose controls
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: TextField(
                key: const ValueKey<String>('licks_search_input'),
                controller: _searchController,
                focusNode: widget.searchFocusNode,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.licksSearchHint,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.chartsClearSearch,
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        ),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${l10n.licksTransposeLabel}:',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                IconButton(
                  key: const ValueKey<String>('licks_transpose_down'),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.remove_circle_outline, size: 20),
                  onPressed: _transposeSemitones <= -6
                      ? null
                      : () => setState(() => _transposeSemitones--),
                ),
                Text(
                  _transposeSemitones > 0
                      ? '+$_transposeSemitones'
                      : '$_transposeSemitones',
                  key: const ValueKey<String>('licks_transpose_value'),
                  style: AppTypography.monospaceStyle(
                    base: theme.textTheme.labelLarge,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  key: const ValueKey<String>('licks_transpose_up'),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.add_circle_outline, size: 20),
                  onPressed: _transposeSemitones >= 6
                      ? null
                      : () => setState(() => _transposeSemitones++),
                ),
                if (_transposeSemitones != 0)
                  TextButton(
                    key: const ValueKey<String>('licks_transpose_reset'),
                    onPressed: () => setState(() => _transposeSemitones = 0),
                    child: Text(l10n.licksResetTranspose),
                  ),
              ],
            ),
            FilledButton.tonalIcon(
              key: const ValueKey<String>('licks_add_custom_button'),
              onPressed: () => _openCustomLickDialog(),
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.licksAddCustom),
            ),
            IconButton(
              key: const ValueKey<String>('licks_tab_help_button'),
              tooltip: l10n.licksTabHelpTooltip,
              icon: const Icon(Icons.help_outline),
              onPressed: _openTabHelpDialog,
            ),
          ],
        ),
        const SizedBox(height: 8),

        // 2. Style filter chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  key: const ValueKey<String>('licks_style_all'),
                  label: Text(_styleLabel(null)),
                  selected: _selectedStyle == null,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _selectedStyle = null),
                ),
              ),
              for (final style in LickStyle.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    key: ValueKey<String>('licks_style_${style.id}'),
                    label: Text(_styleLabel(style)),
                    selected: _selectedStyle == style,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _selectedStyle = style),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        // 3. Difficulty & Favorites filters
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              key: const ValueKey<String>('licks_difficulty_all'),
              label: Text(_difficultyLabel(null)),
              selected: _selectedDifficulty == null,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => setState(() => _selectedDifficulty = null),
            ),
            for (final diff in LickDifficulty.values)
              ChoiceChip(
                key: ValueKey<String>('licks_difficulty_${diff.id}'),
                label: Text(_difficultyLabel(diff)),
                selected: _selectedDifficulty == diff,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _selectedDifficulty = diff),
              ),
            FilterChip(
              key: const ValueKey<String>('licks_favorites_toggle'),
              avatar: Icon(
                _favoritesOnly ? Icons.star : Icons.star_border,
                size: 16,
              ),
              label: Text(l10n.chartsFavoritesCount(_favoriteIds.length)),
              selected: _favoritesOnly,
              visualDensity: VisualDensity.compact,
              onSelected: (v) => setState(() => _favoritesOnly = v),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              l10n.licksTechniqueLegend,
              style: theme.textTheme.labelSmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            Text(
              l10n.licksShowingCount(visible.length, _licks.length),
              key: const ValueKey<String>('licks_showing_count'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: cs.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        if (widget.isNonGuitarInstrument) ...[
          const SizedBox(height: 4),
          Text(
            l10n.licksStandardGuitarNotice,
            key: const ValueKey<String>('licks_standard_guitar_notice'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: cs.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
        if (widget.leftHanded) ...[
          const SizedBox(height: 4),
          Text(
            l10n.licksLeftHandedNotice,
            key: const ValueKey<String>('licks_left_handed_notice'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: cs.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 8),

        // 4. Lick cards
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.music_off_outlined,
                    size: 38,
                    color: cs.onSurfaceVariant.withValues(alpha: 0.65),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.licksNoMatches,
                    key: const ValueKey<String>('licks_no_matches'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const ValueKey<String>('licks_reset_filters_button'),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {
                        _selectedStyle = null;
                        _selectedDifficulty = null;
                        _favoritesOnly = false;
                      });
                    },
                    icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
                    label: Text(l10n.licksResetFilters),
                  ),
                ],
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final useTwoColumns = constraints.maxWidth >= 1040;
              final cardWidth = useTwoColumns
                  ? (constraints.maxWidth - 12) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 12,
                runSpacing: 10,
                children: visible
                    .map((lick) {
                      final isFav = _favoriteIds.contains(lick.id);
                      final isPlaying = _playingLickId == lick.id;
                      final activeKey = lick.transposedKey(_transposeSemitones);
                      final activeChords = lick.transposedChordContext(
                        _transposeSemitones,
                      );
                      final scale = ScaleLibrary.byId(lick.scaleId);
                      final parsedKey = ParsedChord.tryParse(activeKey);
                      final tabText = lick.renderAsciiTab(
                        transposeSemitones: _transposeSemitones,
                      );

                      return SizedBox(
                        width: cardWidth,
                        child: Card(
                          key: ValueKey<String>('lick_card_${lick.id}'),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                lick.title,
                                                style: theme
                                                    .textTheme
                                                    .titleMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                              if (lick.isCustom)
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: cs.tertiaryContainer,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          10,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    l10n.licksCustomBadge,
                                                    style: theme
                                                        .textTheme
                                                        .labelSmall
                                                        ?.copyWith(
                                                          color: cs
                                                              .onTertiaryContainer,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: [
                                              _LickBadge(
                                                label: _styleLabel(lick.style),
                                              ),
                                              _LickBadge(
                                                label: _difficultyLabel(
                                                  lick.difficulty,
                                                ),
                                              ),
                                              _LickBadge(
                                                label: l10n.licksKeyBadge(
                                                  activeKey,
                                                ),
                                                highlighted:
                                                    _transposeSemitones != 0,
                                              ),
                                              _LickBadge(
                                                label: l10n.licksTempoBadge(
                                                  lick.tempoBpm,
                                                ),
                                              ),
                                              if (activeChords.isNotEmpty)
                                                _LickBadge(label: activeChords),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (lick.isCustom)
                                      IconButton(
                                        key: ValueKey<String>(
                                          'lick_edit_${lick.id}',
                                        ),
                                        tooltip: l10n.licksEditCustom,
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                        ),
                                        onPressed: () => _openCustomLickDialog(
                                          existing: lick,
                                        ),
                                      ),
                                    IconButton(
                                      key: ValueKey<String>(
                                        'lick_play_${lick.id}',
                                      ),
                                      tooltip:
                                          ref
                                              .watch(offlineAudioPlayerProvider)
                                              .isAvailable
                                          ? (isPlaying
                                                ? l10n.audioStopTooltip
                                                : l10n.audioPlayLickTooltip)
                                          : l10n.audioUnavailableTooltip,
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        isPlaying
                                            ? Icons.stop_circle_outlined
                                            : Icons.volume_up_outlined,
                                        size: 18,
                                        color: isPlaying ? cs.primary : null,
                                      ),
                                      onPressed:
                                          ref
                                              .watch(offlineAudioPlayerProvider)
                                              .isAvailable
                                          ? () => _playLickPreview(lick)
                                          : null,
                                    ),
                                    IconButton(
                                      key: ValueKey<String>(
                                        'lick_copy_${lick.id}',
                                      ),
                                      tooltip: l10n.licksCopyTab,
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.copy, size: 18),
                                      onPressed: () => _copyTab(lick),
                                    ),
                                    IconButton(
                                      key: ValueKey<String>(
                                        'lick_favorite_${lick.id}',
                                      ),
                                      tooltip: isFav
                                          ? l10n.chartsRemoveFavorite
                                          : l10n.chartsSaveFavorite,
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        isFav ? Icons.star : Icons.star_border,
                                        color: isFav ? cs.primary : null,
                                      ),
                                      onPressed: () => _toggleFavorite(lick.id),
                                    ),
                                  ],
                                ),
                                if (lick.description.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    lick.description,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Text(
                                      tabText,
                                      key: ValueKey<String>(
                                        'lick_tab_${lick.id}',
                                      ),
                                      style: AppTypography.monospaceStyle(
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TextButton.icon(
                                    key: ValueKey<String>(
                                      'lick_open_scale_${lick.id}',
                                    ),
                                    onPressed: () => widget.onOpenScale(
                                      parsedKey?.rootPitchClass ?? 0,
                                      lick.scaleId,
                                      parsedKey?.preferFlats ??
                                          activeKey.contains('b'),
                                    ),
                                    icon: const Icon(Icons.piano, size: 16),
                                    label: Text(
                                      '${l10n.licksOpenScale}: ${scale.name}',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    })
                    .toList(growable: false),
              );
            },
          ),
      ],
    );
  }
}

class _LickBadge extends StatelessWidget {
  const _LickBadge({required this.label, this.highlighted = false});

  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: highlighted ? cs.primaryContainer : cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: highlighted ? cs.onPrimaryContainer : cs.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
