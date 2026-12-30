import 'dart:math';

import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/providers/external_url_launcher_provider.dart';
import 'package:bandmole/src/core/theme/app_typography.dart';
import 'package:bandmole/src/features/lyrics_scroller/data/song_asset_loader.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/auto_scrollable_text.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/song_transpose_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/song_text_renderer.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/transposed_chord_definition_resolver.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_name_formatter.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_diagram_widget.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/instrument_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AutoScrollableTextWidget extends ConsumerStatefulWidget {
  final String text;
  final String? rootDirectory;

  const AutoScrollableTextWidget({
    super.key,
    required this.text,
    this.rootDirectory,
  });

  @override
  ConsumerState<AutoScrollableTextWidget> createState() =>
      _AutoScrollableTextWidgetState();
}

class _AutoScrollableTextWidgetState
    extends ConsumerState<AutoScrollableTextWidget>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final ScrollController _scrollController = ScrollController();
  late final AutoScrollableTextNotifier _textNotifier;
  ProviderSubscription<AutoScrollableText>? _autoScrollableTextSubscription;
  bool _tuningBannerDismissed = false;
  String? _cachedImageRoot;
  SongAssetImageLoader? _cachedImageLoader;

  SongAssetImageLoader? _imageLoaderFor(String? rootDirectory) {
    if (rootDirectory == null) {
      _cachedImageRoot = null;
      _cachedImageLoader = null;
      return null;
    }
    if (_cachedImageRoot != rootDirectory || _cachedImageLoader == null) {
      _cachedImageRoot = rootDirectory;
      _cachedImageLoader = (relativePath) => loadSongAssetBytes(
        rootDirectory: rootDirectory,
        relativePath: relativePath,
      );
    }
    return _cachedImageLoader;
  }

  Future<void> _openExternalLink(String url) async {
    final launched = await ref
        .read(externalUrlLauncherProvider)
        .openHttpUrl(url);
    if (launched || !mounted) return;
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        EnglishAppLocalizations();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(l10n.songLinkOpenFailed(url))));
  }

  @override
  void initState() {
    super.initState();
    _textNotifier = ref.read(autoScrollableTextProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
    _autoScrollableTextSubscription = ref.listenManual(
      autoScrollableTextProvider,
      (previous, next) {
        if (previous == null) {
          return;
        }

        final command = next.pendingCommand;
        if (command != null) {
          _schedulePostFrame(() {
            _textNotifier.clearPendingCommand();
            switch (command) {
              case ScrollCommand.jumpToStart:
                _scrollToStart();
                break;
              case ScrollCommand.jumpToEnd:
                _scrollToEnd();
                break;
              case ScrollCommand.pageDown:
                _scrollByPage(1);
                break;
              case ScrollCommand.pageUp:
                _scrollByPage(-1);
                break;
            }
          });
        } else if (previous.isScrolling != next.isScrolling) {
          _scrollToggleAnimate(
            scrollSpeed: next.scrollSpeed,
            isScrolling: next.isScrolling,
          );
        } else if (next.isScrolling &&
            previous.scrollSpeed != next.scrollSpeed) {
          _scroll(next.scrollSpeed);
        }
      },
    );

    _schedulePostFrame(() {
      _textNotifier.resetScrollState();
      _updatePositionState();
    });
  }

  @override
  void didUpdateWidget(covariant AutoScrollableTextWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _tuningBannerDismissed = false;
      _schedulePostFrame(() {
        if (!mounted) return;
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
        _textNotifier.resetScrollState();
        _updatePositionState();
      });
    }
  }

  @override
  void didChangeMetrics() {
    _schedulePostFrame(_updatePositionState);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoScrollableTextSubscription?.close();
    _scrollController.dispose();
    super.dispose();
  }

  void _schedulePostFrame(VoidCallback action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      action();
    });
  }

  void _updatePositionState() {
    if (mounted && _scrollController.hasClients) {
      _textNotifier.setPositionState(
        screenOffset: _scrollController.offset,
        screenMaxExtent: _scrollController.position.maxScrollExtent,
      );
    }
  }

  int _calcScrollDuration({
    required double screenMaxExtent,
    required double screenOffset,
    required int scrollSpeed,
  }) {
    if (scrollSpeed <= 0) return 1;
    final remaining = screenMaxExtent - screenOffset;
    if (remaining <= 0) return 0;
    final duration = (remaining / (scrollSpeed * 2.5)).toInt();
    return duration < 1 ? 1 : duration;
  }

  void _scrollAnimate({required int duration, required double offset}) {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      offset,
      duration: Duration(seconds: max(1, duration)),
      curve: Curves.linear,
    );
  }

  void _scroll(int scrollSpeed) {
    if (!_scrollController.hasClients) return;

    final scrollDuration = _calcScrollDuration(
      screenMaxExtent: _scrollController.position.maxScrollExtent,
      screenOffset: _scrollController.offset,
      scrollSpeed: scrollSpeed,
    );

    if (scrollDuration > 0) {
      _scrollAnimate(
        duration: scrollDuration,
        offset: _scrollController.position.maxScrollExtent,
      );
    }
  }

  void _scrollToEnd() {
    if (_scrollController.hasClients &&
        _scrollController.offset < _scrollController.position.maxScrollExtent) {
      _textNotifier.setIsScrolling(false);
      _scrollAnimate(
        duration: 1,
        offset: _scrollController.position.maxScrollExtent,
      );
    }
  }

  void _scrollToStart() {
    if (_scrollController.hasClients &&
        _scrollController.offset > _scrollController.position.minScrollExtent) {
      _textNotifier.setIsScrolling(false);
      _scrollAnimate(
        duration: 1,
        offset: _scrollController.position.minScrollExtent,
      );
    }
  }

  void _scrollByPage(int direction) {
    if (!_scrollController.hasClients) return;
    _textNotifier.setIsScrolling(false);
    final viewport = _scrollController.position.viewportDimension;
    final step = max(120.0, viewport * 0.75) * direction;
    final target = (_scrollController.offset + step).clamp(
      _scrollController.position.minScrollExtent,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  void _stopScroll() {
    if (!_scrollController.hasClients) return;
    _scrollController.jumpTo(_scrollController.offset);
  }

  void _scrollToggleAnimate({
    required int scrollSpeed,
    required bool isScrolling,
  }) {
    if (!_scrollController.hasClients) return;
    if (isScrolling) {
      _scroll(scrollSpeed);
    } else {
      _stopScroll();
    }
  }

  void _showChordPopover(String chordName) {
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

    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        EnglishAppLocalizations();

    showDialog<void>(
      context: context,
      builder: (dialogContext) => Consumer(
        builder: (context, dialogRef, _) {
          final liveState = dialogRef.watch(songChartsControllerProvider);
          final isFav = liveState.isFavorite(chart);
          final fullName = ChordNameFormatter.fullNameForSymbol(
            chart.chordName,
          );
          return AlertDialog(
            key: const ValueKey<String>('song_chord_popover'),
            scrollable: true,
            title: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(chart.chordName),
                      if (fullName.isNotEmpty)
                        Text(
                          fullName,
                          key: const ValueKey<String>(
                            'song_chord_popover_full_name',
                          ),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  key: const ValueKey<String>('song_chord_popover_favorite'),
                  tooltip: isFav
                      ? l10n.chartsRemoveFavorite
                      : l10n.chartsSaveFavorite,
                  icon: Icon(isFav ? Icons.star : Icons.star_border),
                  onPressed: () {
                    dialogRef
                        .read(songChartsControllerProvider.notifier)
                        .toggleFavorite(chart);
                  },
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ChordDiagramWidget(
                  chart: chart,
                  leftHanded: liveState.leftHanded,
                ),
                const SizedBox(height: 8),
                if (chart.isPolychord &&
                    chart.polychordUpperLabel != null &&
                    chart.polychordLowerLabel != null) ...[
                  Text(
                    '${l10n.chartsPolychordUpperLabel}: ${chart.polychordUpperLabel}',
                    style: AppTypography.monospaceStyle(),
                  ),
                  Text(
                    '${l10n.chartsPolychordLowerLabel}: ${chart.polychordLowerLabel}',
                    style: AppTypography.monospaceStyle(),
                  ),
                ],
                Text(
                  '${l10n.chartsVoicingNotes}: ${chart.notes.join(' ')}',
                  style: AppTypography.monospaceStyle(),
                ),
                if (!chart.isKeyboard)
                  Text(
                    '${l10n.chartsFretsLabel}: ${chart.fretDisplayString}',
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
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final model = ref.watch(autoScrollableTextProvider);
    final transposeSemitones = ref.watch(songTransposeProvider);
    final chartsState = ref.watch(songChartsControllerProvider);
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        EnglishAppLocalizations();
    final song = SongFormatter.parse(
      widget.text,
      transposeSemitones: transposeSemitones,
      activeInstrument: chartsState.instrument.id,
      activeSelectors: chartsState.instrument.selectorAliases.toSet(),
      resolveTransposedChordDefinition: buildTransposedChordDefinitionResolver(
        chartsState: chartsState,
        searchService: ref.read(chordChartSearchServiceProvider),
      ),
    );

    ({ChordInstrument instrument, InstrumentTuning tuning})? tuningHint;
    for (final slice in song.allSongs) {
      if (slice.tuning == null) continue;
      final resolved = BuiltInInstrumentCatalog.resolveTuningHint(
        slice.tuning!,
        preferredInstrument: chartsState.instrument,
        customTunings: chartsState.customTunings,
      );
      if (resolved != null) {
        tuningHint = resolved;
        break;
      }
    }
    final showTuningSuggestion =
        !_tuningBannerDismissed &&
        tuningHint != null &&
        (tuningHint.instrument != chartsState.instrument ||
            tuningHint.tuning.id != chartsState.activeTuning.id);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }

      final nextIsAtStart = _scrollController.offset <= 1.0;
      final nextIsAtEnd = _scrollController.position.maxScrollExtent <= 0.0
          ? true
          : _scrollController.offset >=
                (_scrollController.position.maxScrollExtent - 1.0);

      if (model.isAtStart != nextIsAtStart || model.isAtEnd != nextIsAtEnd) {
        _updatePositionState();
      }
    });

    return NotificationListener<ScrollNotification>(
      onNotification: (scrollNotification) {
        if (!_scrollController.hasClients) return false;

        if (scrollNotification is ScrollEndNotification) {
          _schedulePostFrame(() {
            if (_scrollController.hasClients &&
                _scrollController.offset >=
                    (_scrollController.position.maxScrollExtent - 1.0)) {
              _textNotifier.setIsScrolling(false);
            }
          });
        }

        if (scrollNotification is UserScrollNotification &&
            scrollNotification.direction != ScrollDirection.idle) {
          if (model.isScrolling) {
            _schedulePostFrame(() {
              _textNotifier.setIsScrolling(false);
            });
          }
        }

        _schedulePostFrame(_updatePositionState);

        return true;
      },
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: SingleChildScrollView(
          controller: _scrollController,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showTuningSuggestion) ...[
                Card(
                  key: const ValueKey<String>('song_tuning_suggestion_banner'),
                  margin: const EdgeInsets.only(bottom: 10),
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          l10n.songTuningSuggestion(
                            '${localizedInstrumentName(l10n, tuningHint.instrument)} • ${tuningHint.tuning.name}',
                          ),
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton.icon(
                              key: const ValueKey<String>(
                                'song_tuning_switch_button',
                              ),
                              onPressed: () {
                                ref
                                    .read(songChartsControllerProvider.notifier)
                                    .setInstrument(
                                      tuningHint!.instrument,
                                      tuning: tuningHint.tuning,
                                    );
                              },
                              icon: const Icon(Icons.tune, size: 16),
                              label: Text(l10n.songTuningSwitchAction),
                            ),
                            IconButton(
                              key: const ValueKey<String>(
                                'song_tuning_dismiss_button',
                              ),
                              tooltip: l10n.songTuningDismissTooltip,
                              icon: const Icon(Icons.close, size: 18),
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                setState(() {
                                  _tuningBannerDismissed = true;
                                });
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              SongTextRenderer(
                song: song,
                fontSize: model.textFontSize,
                allowMultiColumnLayout: false,
                leftHanded: chartsState.leftHanded,
                onChordTap: model.isScrolling ? null : _showChordPopover,
                onLinkTap: _openExternalLink,
                imageLoader: _imageLoaderFor(widget.rootDirectory),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
