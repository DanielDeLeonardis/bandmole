import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/song_transpose_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SongView extends ConsumerWidget {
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
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        EnglishAppLocalizations();
    final model = ref.watch(autoScrollableTextProvider);
    final transposeSemitones = ref.watch(songTransposeProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    void toggleScrolling() {
      ref.read(autoScrollableTextProvider.notifier).toggleIsScrolling();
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
        showGigNavigation ||
        gigInfo != null ||
        onNextSong != null ||
        onPreviousSong != null;

    final gigBanner = hasGigNavigation
        ? Container(
            margin: const EdgeInsets.fromLTRB(4, 6, 4, 4),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  key: const ValueKey<String>('gig_prev_song_button'),
                  icon: const Icon(Icons.arrow_back),
                  tooltip: l10n.previousSong,
                  onPressed: canGoPrevious ? onPreviousSong : null,
                ),
                Expanded(
                  child: Text(
                    gigInfo ?? '',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  key: const ValueKey<String>('gig_next_song_button'),
                  icon: const Icon(Icons.arrow_forward),
                  tooltip: l10n.nextSong,
                  onPressed: canGoNext ? onNextSong : null,
                ),
              ],
            ),
          )
        : null;

    final lyricsPane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?gigBanner,
        Expanded(
          child: AutoScrollableTextWidget(
            text: text,
            rootDirectory: rootDirectory,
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
                canTranspose: canTranspose,
                scrollSpeed: model.scrollSpeed,
                isAtEnd: model.isAtEnd,
                isAtStart: model.isAtStart,
                isScrolling: model.isScrolling,
                canAdjustScrollSpeed: !(model.isAtStart && model.isAtEnd),
                onIncreaseTextFontSize: increaseTextFontSize,
                onDecreaseTextFontSize: decreaseTextFontSize,
                onTransposeDown: transposeDown,
                onTransposeUp: transposeUp,
                onResetTranspose: resetTranspose,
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
                  canTranspose: canTranspose,
                  scrollSpeed: model.scrollSpeed,
                  isAtEnd: model.isAtEnd,
                  isAtStart: model.isAtStart,
                  isScrolling: model.isScrolling,
                  canAdjustScrollSpeed: !(model.isAtStart && model.isAtEnd),
                  onIncreaseTextFontSize: increaseTextFontSize,
                  onDecreaseTextFontSize: decreaseTextFontSize,
                  onTransposeDown: transposeDown,
                  onTransposeUp: transposeUp,
                  onResetTranspose: resetTranspose,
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

    if (embedded) {
      return songBody;
    }

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(top: false, child: songBody),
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
}) {
  return Tooltip(
    message: tip,
    child: SizedBox(
      width: width,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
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
    required this.onIncreaseTextFontSize,
    required this.onDecreaseTextFontSize,
    required this.onTransposeDown,
    required this.onTransposeUp,
    required this.onResetTranspose,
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
  final VoidCallback onIncreaseTextFontSize;
  final VoidCallback onDecreaseTextFontSize;
  final VoidCallback onTransposeDown;
  final VoidCallback onTransposeUp;
  final VoidCallback onResetTranspose;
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
                        icon: Icons.text_fields,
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
                        icon: Icons.format_size,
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
            ],
          );

          if (constraints.maxHeight < 360) {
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
    required this.onIncreaseTextFontSize,
    required this.onDecreaseTextFontSize,
    required this.onTransposeDown,
    required this.onTransposeUp,
    required this.onResetTranspose,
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
  final VoidCallback onIncreaseTextFontSize;
  final VoidCallback onDecreaseTextFontSize;
  final VoidCallback onTransposeDown;
  final VoidCallback onTransposeUp;
  final VoidCallback onResetTranspose;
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
                    icon: Icons.text_fields,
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
                    icon: Icons.format_size,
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
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
