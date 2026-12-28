import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/theme/app_typography.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/capo_advisor.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/stage_metronome.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/song_transpose_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/capo_calculator_dialog.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/stage_metronome_bar.dart';
import 'package:bandmole/src/features/preferences/domain/pedal_bindings.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/pedal_bindings_provider.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_name_formatter.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_diagram_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SongView extends ConsumerStatefulWidget {
  final String text;
  final String? rootDirectory;
  final bool canTranspose;
  final bool embedded;
  final VoidCallback? onNextSong;
  final VoidCallback? onPreviousSong;
  final bool canGoNext;
  final bool canGoPrevious;
  final String? gigInfo;
  final bool showGigNavigation;
  final int? gigSongPosition;
  final int? gigSongTotal;

  const SongView({
    super.key,
    required this.text,
    this.rootDirectory,
    this.canTranspose = true,
    this.embedded = false,
    this.onNextSong,
    this.onPreviousSong,
    this.canGoNext = false,
    this.canGoPrevious = false,
    this.gigInfo,
    this.showGigNavigation = false,
    this.gigSongPosition,
    this.gigSongTotal,
  });

  @override
  ConsumerState<SongView> createState() => _SongViewState();
}

class _SongViewState extends ConsumerState<SongView> {
  bool _showMetronome = false;
  String? _cachedHeaderText;
  late StageMetronomeConfig _cachedMetronomeConfig;
  int? _cachedSongCapo;

  @override
  void initState() {
    super.initState();
    _ensureParsedHeader(widget.text);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    super.dispose();
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted || event is! KeyDownEvent) return false;
    final pedalBindings = ref.read(pedalBindingsProvider);
    if (!pedalBindings.enabled) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    final primaryContext = FocusManager.instance.primaryFocus?.context;
    if (primaryContext != null &&
        primaryContext.findAncestorWidgetOfExactType<EditableText>() != null) {
      return false;
    }

    final logicalKey = event.logicalKey;
    if (pedalBindings.keyFor(PedalAction.toggleScroll).logicalKey ==
        logicalKey) {
      final model = ref.read(autoScrollableTextProvider);
      if (!model.isAtEnd || model.isScrolling) {
        ref.read(autoScrollableTextProvider.notifier).toggleIsScrolling();
      }
      return true;
    }
    if (pedalBindings.keyFor(PedalAction.scrollPageDown).logicalKey ==
        logicalKey) {
      ref.read(autoScrollableTextProvider.notifier).scrollPageDown();
      return true;
    }
    if (pedalBindings.keyFor(PedalAction.scrollPageUp).logicalKey ==
        logicalKey) {
      ref.read(autoScrollableTextProvider.notifier).scrollPageUp();
      return true;
    }
    if (pedalBindings.keyFor(PedalAction.nextSong).logicalKey == logicalKey &&
        widget.canGoNext &&
        widget.onNextSong != null) {
      widget.onNextSong!();
      return true;
    }
    if (pedalBindings.keyFor(PedalAction.previousSong).logicalKey ==
            logicalKey &&
        widget.canGoPrevious &&
        widget.onPreviousSong != null) {
      widget.onPreviousSong!();
      return true;
    }
    return false;
  }

  @override
  void didUpdateWidget(covariant SongView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _ensureParsedHeader(widget.text);
    }
  }

  void _ensureParsedHeader(String text) {
    if (_cachedHeaderText == text) return;
    _cachedHeaderText = text;
    final parsed = SongFormatter.parse(text);
    _cachedMetronomeConfig = StageMetronomeConfig.fromSong(parsed);
    _cachedSongCapo = parsed.capo;
  }

  void _showChordQuickPreview(String chordName, AppLocalizations l10n) {
    final chartsState = ref.read(songChartsControllerProvider);
    final favorite = chartsState.favoriteForChord(
      chordName,
      chartsState.instrument,
      tuningId: chartsState.activeTuning.id,
    );
    final result = ref
        .read(chordChartSearchServiceProvider)
        .search(
          query: chordName,
          instrument: chartsState.instrument,
          tuning: chartsState.activeTuning,
          maxResults: 1,
        );
    final chart =
        favorite ?? (result.charts.isNotEmpty ? result.charts.first : null);
    if (chart == null) return;
    final fullName = ChordNameFormatter.fullNameForSymbol(chart.chordName);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey<String>('capo_chord_preview_dialog'),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(chart.chordName),
            if (fullName.isNotEmpty)
              Text(
                fullName,
                style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                  color: Theme.of(dialogContext).colorScheme.primary,
                ),
              ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ChordDiagramWidget(chart: chart, leftHanded: chartsState.leftHanded),
            const SizedBox(height: 8),
            Text(
              '${l10n.chartsVoicingNotes}: ${chart.notes.join(' ')}',
              style: AppTypography.monospaceStyle(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.chartsClose),
          ),
        ],
      ),
    );
  }

  Future<void> _openCapoCalculator(
    AppLocalizations l10n,
    int transposeSemitones,
  ) async {
    final analysis = CapoAdvisor.analyze(
      rawText: widget.text,
      transposeSemitones: transposeSemitones,
    );
    final newTranspose = await showDialog<int>(
      context: context,
      builder: (_) => CapoCalculatorDialog(
        analysis: analysis,
        currentTransposeSemitones: transposeSemitones,
        l10n: l10n,
        onInspectChord: (chordName) {
          ref.read(songChartsControllerProvider.notifier).setQuery(chordName);
          _showChordQuickPreview(chordName, l10n);
        },
      ),
    );
    if (!mounted || newTranspose == null) return;
    ref.read(songTransposeProvider.notifier).setTranspose(newTranspose);
  }

  @override
  Widget build(BuildContext context) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        EnglishAppLocalizations();
    final model = ref.watch(autoScrollableTextProvider);
    final transposeSemitones = ref.watch(songTransposeProvider);
    final pedalBindings = ref.watch(pedalBindingsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    _ensureParsedHeader(widget.text);
    final metronomeConfig = _cachedMetronomeConfig;
    final songCapo = _cachedSongCapo;

    void toggleScrolling() {
      if (!model.isAtEnd || model.isScrolling) {
        ref.read(autoScrollableTextProvider.notifier).toggleIsScrolling();
      }
    }

    void increaseTextFontSize() {
      ref.read(autoScrollableTextProvider.notifier).increaseTextFontSize();
    }

    void decreaseTextFontSize() {
      ref.read(autoScrollableTextProvider.notifier).decreaseTextFontSize();
    }

    void transposeDown() {
      ref.read(songTransposeProvider.notifier).transposeDown();
    }

    void transposeUp() {
      ref.read(songTransposeProvider.notifier).transposeUp();
    }

    void resetTranspose() {
      ref.read(songTransposeProvider.notifier).resetTranspose();
    }

    void increaseScrollSpeed() {
      ref.read(autoScrollableTextProvider.notifier).increaseScrollSpeed();
    }

    void decreaseScrollSpeed() {
      ref.read(autoScrollableTextProvider.notifier).decreaseScrollSpeed();
    }

    void scrollToStart() {
      ref.read(autoScrollableTextProvider.notifier).jumpToStart();
    }

    void scrollToEnd() {
      ref.read(autoScrollableTextProvider.notifier).jumpToEnd();
    }

    final hasGigNavigation =
        widget.showGigNavigation ||
        widget.gigInfo != null ||
        widget.onNextSong != null ||
        widget.onPreviousSong != null;

    final hasGigProgress =
        widget.gigSongPosition != null &&
        widget.gigSongTotal != null &&
        widget.gigSongTotal! > 0;
    final gigProgressValue = hasGigProgress
        ? (widget.gigSongPosition! / widget.gigSongTotal!).clamp(0.0, 1.0)
        : null;

    final gigBanner = hasGigNavigation
        ? Container(
            margin: const EdgeInsets.fromLTRB(4, 6, 4, 4),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        key: const ValueKey<String>('gig_prev_song_button'),
                        icon: const Icon(Icons.arrow_back),
                        tooltip: l10n.previousSong,
                        onPressed: widget.canGoPrevious
                            ? widget.onPreviousSong
                            : null,
                      ),
                      Expanded(
                        child: Text(
                          widget.gigInfo ?? '',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (hasGigProgress)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Container(
                            key: const ValueKey<String>('gig_progress_pill'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              l10n.gigProgressLabel(
                                widget.gigSongPosition!,
                                widget.gigSongTotal!,
                              ),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      IconButton(
                        key: const ValueKey<String>('gig_next_song_button'),
                        icon: const Icon(Icons.arrow_forward),
                        tooltip: l10n.nextSong,
                        onPressed: widget.canGoNext ? widget.onNextSong : null,
                      ),
                    ],
                  ),
                ),
                if (gigProgressValue != null)
                  LinearProgressIndicator(
                    key: const ValueKey<String>('gig_progress_bar'),
                    value: gigProgressValue,
                    minHeight: 3,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                  ),
              ],
            ),
          )
        : null;

    final lyricsPane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?gigBanner,
        if (_showMetronome)
          StageMetronomeBar(
            initialConfig: metronomeConfig,
            songIdentity: widget.text,
            l10n: l10n,
            onClose: () => setState(() => _showMetronome = false),
          ),
        Expanded(
          child: AutoScrollableTextWidget(
            text: widget.text,
            rootDirectory: widget.rootDirectory,
          ),
        ),
      ],
    );

    final songBody = LayoutBuilder(
      builder: (context, constraints) {
        final useBottomBar = constraints.maxWidth < 600;
        if (useBottomBar) {
          return Column(
            children: [
              Expanded(child: lyricsPane),
              _SongControlsBar(
                textFontSize: model.textFontSize.toInt(),
                transposeSemitones: transposeSemitones,
                canTranspose: widget.canTranspose,
                scrollSpeed: model.scrollSpeed,
                isAtEnd: model.isAtEnd,
                isAtStart: model.isAtStart,
                isScrolling: model.isScrolling,
                canAdjustScrollSpeed: !(model.isAtStart && model.isAtEnd),
                songCapo: songCapo,
                showMetronome: _showMetronome,
                pedalEnabled: pedalBindings.enabled,
                onIncreaseTextFontSize: increaseTextFontSize,
                onDecreaseTextFontSize: decreaseTextFontSize,
                onTransposeDown: transposeDown,
                onTransposeUp: transposeUp,
                onResetTranspose: resetTranspose,
                onOpenCapoCalculator: () =>
                    _openCapoCalculator(l10n, transposeSemitones),
                onToggleMetronome: () =>
                    setState(() => _showMetronome = !_showMetronome),
                onScrollToEnd: scrollToEnd,
                onToggleScrolling: toggleScrolling,
                onScrollToStart: scrollToStart,
                onIncreaseScrollSpeed: increaseScrollSpeed,
                onDecreaseScrollSpeed: decreaseScrollSpeed,
                l10n: l10n,
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: lyricsPane),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              child: SizedBox(
                width: 168,
                child: _SongControlsRail(
                  textFontSize: model.textFontSize.toInt(),
                  transposeSemitones: transposeSemitones,
                  canTranspose: widget.canTranspose,
                  scrollSpeed: model.scrollSpeed,
                  isAtEnd: model.isAtEnd,
                  isAtStart: model.isAtStart,
                  isScrolling: model.isScrolling,
                  canAdjustScrollSpeed: !(model.isAtStart && model.isAtEnd),
                  songCapo: songCapo,
                  showMetronome: _showMetronome,
                  pedalEnabled: pedalBindings.enabled,
                  onIncreaseTextFontSize: increaseTextFontSize,
                  onDecreaseTextFontSize: decreaseTextFontSize,
                  onTransposeDown: transposeDown,
                  onTransposeUp: transposeUp,
                  onResetTranspose: resetTranspose,
                  onOpenCapoCalculator: () =>
                      _openCapoCalculator(l10n, transposeSemitones),
                  onToggleMetronome: () =>
                      setState(() => _showMetronome = !_showMetronome),
                  onScrollToEnd: scrollToEnd,
                  onToggleScrolling: toggleScrolling,
                  onScrollToStart: scrollToStart,
                  onIncreaseScrollSpeed: increaseScrollSpeed,
                  onDecreaseScrollSpeed: decreaseScrollSpeed,
                  l10n: l10n,
                ),
              ),
            ),
          ],
        );
      },
    );

    final Widget interactiveBody = songBody;

    if (widget.embedded) {
      return interactiveBody;
    }

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(top: false, child: interactiveBody),
    );
  }
}

Widget _buildControlButton({
  required BuildContext context,
  required String tip,
  required IconData icon,
  required VoidCallback? onPressed,
  bool isPrimary = false,
  double size = 42,
}) {
  final colorScheme = Theme.of(context).colorScheme;
  final buttonStyle = FilledButton.styleFrom(
    backgroundColor: isPrimary
        ? colorScheme.primary
        : colorScheme.secondaryContainer,
    foregroundColor: isPrimary
        ? colorScheme.onPrimary
        : colorScheme.onSecondaryContainer,
    minimumSize: Size.square(size),
    maximumSize: Size.square(size),
    padding: EdgeInsets.zero,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
  return Tooltip(
    message: tip,
    child: FilledButton(
      style: buttonStyle,
      onPressed: onPressed,
      child: Icon(icon, size: size <= 38 ? 18 : 20),
    ),
  );
}

Widget _buildControlValue({
  required BuildContext context,
  required String value,
  required String tip,
  double width = 42,
  bool highlighted = false,
}) {
  final cs = Theme.of(context).colorScheme;
  return Tooltip(
    message: tip,
    child: Container(
      width: width,
      padding: highlighted
          ? const EdgeInsets.symmetric(horizontal: 4, vertical: 2)
          : EdgeInsets.zero,
      decoration: highlighted
          ? BoxDecoration(
              color: cs.tertiaryContainer,
              borderRadius: BorderRadius.circular(6),
            )
          : null,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: highlighted ? cs.onTertiaryContainer : null,
          ),
        ),
      ),
    ),
  );
}

String _formatTranspose(int semitones) =>
    semitones == 0 ? '0' : '${semitones > 0 ? '+' : ''}$semitones';

class _SongControlsRail extends StatelessWidget {
  const _SongControlsRail({
    required this.textFontSize,
    required this.transposeSemitones,
    required this.canTranspose,
    required this.scrollSpeed,
    required this.isAtEnd,
    required this.isAtStart,
    required this.isScrolling,
    required this.canAdjustScrollSpeed,
    required this.songCapo,
    required this.showMetronome,
    this.pedalEnabled = false,
    required this.onIncreaseTextFontSize,
    required this.onDecreaseTextFontSize,
    required this.onTransposeDown,
    required this.onTransposeUp,
    required this.onResetTranspose,
    required this.onOpenCapoCalculator,
    required this.onToggleMetronome,
    required this.onScrollToEnd,
    required this.onToggleScrolling,
    required this.onScrollToStart,
    required this.onIncreaseScrollSpeed,
    required this.onDecreaseScrollSpeed,
    required this.l10n,
  });

  final int textFontSize;
  final int transposeSemitones;
  final bool canTranspose;
  final int scrollSpeed;
  final bool isAtEnd;
  final bool isAtStart;
  final bool isScrolling;
  final bool canAdjustScrollSpeed;
  final int? songCapo;
  final bool showMetronome;
  final bool pedalEnabled;
  final VoidCallback onIncreaseTextFontSize;
  final VoidCallback onDecreaseTextFontSize;
  final VoidCallback onTransposeDown;
  final VoidCallback onTransposeUp;
  final VoidCallback onResetTranspose;
  final VoidCallback onOpenCapoCalculator;
  final VoidCallback onToggleMetronome;
  final VoidCallback onScrollToEnd;
  final VoidCallback onToggleScrolling;
  final VoidCallback onScrollToStart;
  final VoidCallback onIncreaseScrollSpeed;
  final VoidCallback onDecreaseScrollSpeed;
  final AppLocalizations l10n;

  Widget _sectionLabel(BuildContext context, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey<String>('song_controls_rail'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final controls = Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sectionLabel(context, l10n.songControlsText),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildControlButton(
                        context: context,
                        tip: l10n.decreaseTextFontSize,
                        icon: Icons.text_decrease,
                        onPressed: onDecreaseTextFontSize,
                      ),
                      _buildControlValue(
                        context: context,
                        value: '$textFontSize',
                        tip: l10n.textFontSize,
                      ),
                      _buildControlButton(
                        context: context,
                        tip: l10n.increaseTextFontSize,
                        icon: Icons.text_increase,
                        onPressed: onIncreaseTextFontSize,
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sectionLabel(context, l10n.songControlsKey),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildControlButton(
                        context: context,
                        tip: l10n.transposeDown,
                        icon: Icons.remove_circle_outline,
                        onPressed: canTranspose ? onTransposeDown : null,
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildControlValue(
                            context: context,
                            value: _formatTranspose(transposeSemitones),
                            tip: l10n.transposeSemitones,
                            highlighted: transposeSemitones != 0,
                          ),
                          const SizedBox(height: 2),
                          _buildControlButton(
                            context: context,
                            tip: l10n.resetTransposition,
                            icon: Icons.restart_alt,
                            size: 32,
                            onPressed: canTranspose && transposeSemitones != 0
                                ? onResetTranspose
                                : null,
                          ),
                        ],
                      ),
                      _buildControlButton(
                        context: context,
                        tip: l10n.transposeUp,
                        icon: Icons.add_circle_outline,
                        onPressed: canTranspose ? onTransposeUp : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Flexible(
                        child: Tooltip(
                          message: l10n.capoButtonTooltip,
                          child: OutlinedButton(
                            key: const ValueKey<String>('song_capo_button'),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              minimumSize: const Size(48, 34),
                            ),
                            onPressed: canTranspose ? onOpenCapoCalculator : null,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                songCapo != null && songCapo! > 0
                                    ? l10n.capoBadge(songCapo!)
                                    : 'Capo',
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Tooltip(
                        message: l10n.metronomeToggleTooltip,
                        child: FilledButton(
                          key: const ValueKey<String>('song_metronome_toggle'),
                          style: FilledButton.styleFrom(
                            backgroundColor: showMetronome
                                ? colorScheme.primary
                                : colorScheme.secondaryContainer,
                            foregroundColor: showMetronome
                                ? colorScheme.onPrimary
                                : colorScheme.onSecondaryContainer,
                            minimumSize: const Size(38, 34),
                            maximumSize: const Size(38, 34),
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: onToggleMetronome,
                          child: const Icon(Icons.av_timer, size: 18),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sectionLabel(context, l10n.songControlsScroll),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildControlButton(
                        context: context,
                        tip: l10n.goToStart,
                        icon: Icons.skip_previous,
                        onPressed: isAtStart ? null : onScrollToStart,
                      ),
                      _buildControlButton(
                        context: context,
                        tip: isScrolling
                            ? l10n.stopScrolling
                            : l10n.startScrolling,
                        icon: isScrolling ? Icons.stop : Icons.play_arrow,
                        isPrimary: true,
                        onPressed: isAtEnd ? null : onToggleScrolling,
                      ),
                      _buildControlButton(
                        context: context,
                        tip: l10n.goToEnd,
                        icon: Icons.skip_next,
                        onPressed: isAtEnd ? null : onScrollToEnd,
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sectionLabel(context, l10n.songControlsSpeed),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildControlButton(
                        context: context,
                        tip: l10n.decreaseScrollSpeed,
                        icon: Icons.fast_rewind,
                        onPressed: canAdjustScrollSpeed && scrollSpeed > 1
                            ? onDecreaseScrollSpeed
                            : null,
                      ),
                      _buildControlValue(
                        context: context,
                        value: '$scrollSpeed',
                        tip: l10n.scrollSpeed,
                      ),
                      _buildControlButton(
                        context: context,
                        tip: l10n.increaseScrollSpeed,
                        icon: Icons.fast_forward,
                        onPressed: canAdjustScrollSpeed && scrollSpeed < 99
                            ? onIncreaseScrollSpeed
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
              if (pedalEnabled)
                Container(
                  key: const ValueKey<String>('song_pedal_active_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.settings_remote_outlined,
                        size: 13,
                        color: colorScheme.onTertiaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.pedalActiveBadge,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colorScheme.onTertiaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );

          if (constraints.maxHeight < 420) {
            return SingleChildScrollView(child: controls);
          }

          return controls;
        },
      ),
    );
  }
}

class _SongControlsBar extends StatelessWidget {
  const _SongControlsBar({
    required this.textFontSize,
    required this.transposeSemitones,
    required this.canTranspose,
    required this.scrollSpeed,
    required this.isAtEnd,
    required this.isAtStart,
    required this.isScrolling,
    required this.canAdjustScrollSpeed,
    required this.songCapo,
    required this.showMetronome,
    this.pedalEnabled = false,
    required this.onIncreaseTextFontSize,
    required this.onDecreaseTextFontSize,
    required this.onTransposeDown,
    required this.onTransposeUp,
    required this.onResetTranspose,
    required this.onOpenCapoCalculator,
    required this.onToggleMetronome,
    required this.onScrollToEnd,
    required this.onToggleScrolling,
    required this.onScrollToStart,
    required this.onIncreaseScrollSpeed,
    required this.onDecreaseScrollSpeed,
    required this.l10n,
  });

  final int textFontSize;
  final int transposeSemitones;
  final bool canTranspose;
  final int scrollSpeed;
  final bool isAtEnd;
  final bool isAtStart;
  final bool isScrolling;
  final bool canAdjustScrollSpeed;
  final int? songCapo;
  final bool showMetronome;
  final bool pedalEnabled;
  final VoidCallback onIncreaseTextFontSize;
  final VoidCallback onDecreaseTextFontSize;
  final VoidCallback onTransposeDown;
  final VoidCallback onTransposeUp;
  final VoidCallback onResetTranspose;
  final VoidCallback onOpenCapoCalculator;
  final VoidCallback onToggleMetronome;
  final VoidCallback onScrollToEnd;
  final VoidCallback onToggleScrolling;
  final VoidCallback onScrollToStart;
  final VoidCallback onIncreaseScrollSpeed;
  final VoidCallback onDecreaseScrollSpeed;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey<String>('song_controls_bottom_bar'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildControlButton(
                    context: context,
                    tip: l10n.goToStart,
                    icon: Icons.skip_previous,
                    size: 40,
                    onPressed: isAtStart ? null : onScrollToStart,
                  ),
                  const SizedBox(width: 6),
                  _buildControlButton(
                    context: context,
                    tip: isScrolling ? l10n.stopScrolling : l10n.startScrolling,
                    icon: isScrolling ? Icons.stop : Icons.play_arrow,
                    isPrimary: true,
                    size: 40,
                    onPressed: isAtEnd ? null : onToggleScrolling,
                  ),
                  const SizedBox(width: 6),
                  _buildControlButton(
                    context: context,
                    tip: l10n.goToEnd,
                    icon: Icons.skip_next,
                    size: 40,
                    onPressed: isAtEnd ? null : onScrollToEnd,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildControlButton(
                    context: context,
                    tip: l10n.decreaseScrollSpeed,
                    icon: Icons.fast_rewind,
                    size: 40,
                    onPressed: canAdjustScrollSpeed && scrollSpeed > 1
                        ? onDecreaseScrollSpeed
                        : null,
                  ),
                  const SizedBox(width: 4),
                  _buildControlValue(
                    context: context,
                    value: '$scrollSpeed',
                    tip: l10n.scrollSpeed,
                    width: 30,
                  ),
                  const SizedBox(width: 4),
                  _buildControlButton(
                    context: context,
                    tip: l10n.increaseScrollSpeed,
                    icon: Icons.fast_forward,
                    size: 40,
                    onPressed: canAdjustScrollSpeed && scrollSpeed < 99
                        ? onIncreaseScrollSpeed
                        : null,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildControlButton(
                    context: context,
                    tip: l10n.decreaseTextFontSize,
                    icon: Icons.text_decrease,
                    size: 38,
                    onPressed: onDecreaseTextFontSize,
                  ),
                  const SizedBox(width: 4),
                  _buildControlValue(
                    context: context,
                    value: '$textFontSize',
                    tip: l10n.textFontSize,
                    width: 30,
                  ),
                  const SizedBox(width: 4),
                  _buildControlButton(
                    context: context,
                    tip: l10n.increaseTextFontSize,
                    icon: Icons.text_increase,
                    size: 38,
                    onPressed: onIncreaseTextFontSize,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildControlButton(
                    context: context,
                    tip: l10n.transposeDown,
                    icon: Icons.remove_circle_outline,
                    size: 38,
                    onPressed: canTranspose ? onTransposeDown : null,
                  ),
                  const SizedBox(width: 4),
                  _buildControlValue(
                    context: context,
                    value: _formatTranspose(transposeSemitones),
                    tip: l10n.transposeSemitones,
                    width: 30,
                    highlighted: transposeSemitones != 0,
                  ),
                  const SizedBox(width: 4),
                  _buildControlButton(
                    context: context,
                    tip: l10n.resetTransposition,
                    icon: Icons.restart_alt,
                    size: 38,
                    onPressed: canTranspose && transposeSemitones != 0
                        ? onResetTranspose
                        : null,
                  ),
                  const SizedBox(width: 4),
                  _buildControlButton(
                    context: context,
                    tip: l10n.transposeUp,
                    icon: Icons.add_circle_outline,
                    size: 38,
                    onPressed: canTranspose ? onTransposeUp : null,
                  ),
                  const SizedBox(width: 4),
                  Tooltip(
                    message: l10n.capoButtonTooltip,
                    child: FilledButton(
                      key: const ValueKey<String>('song_capo_button'),
                      style: FilledButton.styleFrom(
                        backgroundColor: songCapo != null && songCapo! > 0
                            ? colorScheme.tertiaryContainer
                            : colorScheme.secondaryContainer,
                        foregroundColor: songCapo != null && songCapo! > 0
                            ? colorScheme.onTertiaryContainer
                            : colorScheme.onSecondaryContainer,
                        minimumSize: const Size(38, 38),
                        maximumSize: const Size(52, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: canTranspose ? onOpenCapoCalculator : null,
                      child: songCapo != null && songCapo! > 0
                          ? Text(
                              'C$songCapo',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            )
                          : const Icon(Icons.straighten, size: 18),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Tooltip(
                    message: l10n.metronomeToggleTooltip,
                    child: FilledButton(
                      key: const ValueKey<String>('song_metronome_toggle'),
                      style: FilledButton.styleFrom(
                        backgroundColor: showMetronome
                            ? colorScheme.primary
                            : colorScheme.secondaryContainer,
                        foregroundColor: showMetronome
                            ? colorScheme.onPrimary
                            : colorScheme.onSecondaryContainer,
                        minimumSize: const Size(38, 38),
                        maximumSize: const Size(38, 38),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: onToggleMetronome,
                      child: const Icon(Icons.av_timer, size: 18),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
