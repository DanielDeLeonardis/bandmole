import 'dart:async';
import 'dart:typed_data';

import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/audio/offline_audio_player.dart';
import 'package:bandmole/src/core/audio/offline_audio_synth.dart';
import 'package:bandmole/src/core/providers/offline_audio_player_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/stage_metronome.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Compact silent-by-default visual stage metronome bar with accented Beat 1
/// pulse LEDs, BPM +/- and Tap Tempo, Time Signature picker, and optional
/// synthesized offline click audio.
class StageMetronomeBar extends ConsumerStatefulWidget {
  const StageMetronomeBar({
    super.key,
    required this.initialConfig,
    required this.l10n,
    this.songIdentity,
    this.onClose,
    this.now,
  });

  final StageMetronomeConfig initialConfig;
  final AppLocalizations l10n;
  final Object? songIdentity;
  final VoidCallback? onClose;
  final DateTime Function()? now;

  @override
  ConsumerState<StageMetronomeBar> createState() => _StageMetronomeBarState();
}

class _StageMetronomeBarState extends ConsumerState<StageMetronomeBar> {
  late int _bpm;
  late int _beatsPerBar;
  late int _beatUnit;
  bool _running = false;
  bool _clickEnabled = false;
  int _activeBeat = 0; // 1-based while running, 0 when stopped
  Timer? _timer;
  final List<DateTime> _tapTimes = <DateTime>[];
  late final Uint8List _accentClickWav;
  late final Uint8List _normalClickWav;
  late final OfflineAudioPlayer _audioPlayer;

  @override
  void initState() {
    super.initState();
    _audioPlayer = ref.read(offlineAudioPlayerProvider);
    _bpm = widget.initialConfig.bpm;
    _beatsPerBar = widget.initialConfig.beatsPerBar;
    _beatUnit = widget.initialConfig.beatUnit;
    _accentClickWav = OfflineAudioSynth.synthesizeMetronomeClickWav(
      accented: true,
    );
    _normalClickWav = OfflineAudioSynth.synthesizeMetronomeClickWav(
      accented: false,
    );
  }

  @override
  void didUpdateWidget(covariant StageMetronomeBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final configChanged =
        oldWidget.initialConfig.bpm != widget.initialConfig.bpm ||
        oldWidget.initialConfig.beatsPerBar !=
            widget.initialConfig.beatsPerBar ||
        oldWidget.initialConfig.beatUnit != widget.initialConfig.beatUnit ||
        oldWidget.songIdentity != widget.songIdentity;
    if (configChanged) {
      _stop(notify: false);
      _bpm = widget.initialConfig.bpm;
      _beatsPerBar = widget.initialConfig.beatsPerBar;
      _beatUnit = widget.initialConfig.beatUnit;
      _tapTimes.clear();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_audioPlayer.stop());
    super.dispose();
  }

  void _triggerBeat() {
    if (!mounted || !_running) return;
    setState(() {
      _activeBeat = (_activeBeat % _beatsPerBar) + 1;
    });
    if (_clickEnabled && _audioPlayer.isAvailable) {
      unawaited(
        _audioPlayer.playWav(
          _activeBeat == 1 ? _accentClickWav : _normalClickWav,
        ),
      );
    }
  }

  void _start() {
    _timer?.cancel();
    _running = true;
    _activeBeat = 0;
    _triggerBeat();
    final interval = Duration(microseconds: (60000000 / _bpm).round());
    _timer = Timer.periodic(interval, (_) => _triggerBeat());
  }

  void _stop({bool notify = true}) {
    _timer?.cancel();
    _timer = null;
    unawaited(_audioPlayer.stop());
    if (_running || _activeBeat != 0) {
      if (notify && mounted) {
        setState(() {
          _running = false;
          _activeBeat = 0;
        });
      } else {
        _running = false;
        _activeBeat = 0;
      }
    }
  }

  void _setBpm(int nextBpm) {
    final clamped = nextBpm.clamp(
      StageMetronomeConfig.minBpm,
      StageMetronomeConfig.maxBpm,
    );
    if (clamped == _bpm) return;
    setState(() => _bpm = clamped);
    if (_running) {
      _start();
    }
  }

  void _handleTapTempo() {
    final current = (widget.now ?? DateTime.now)();
    if (_tapTimes.isNotEmpty &&
        current.difference(_tapTimes.last).inMilliseconds > 2500) {
      _tapTimes.clear();
    }
    _tapTimes.add(current);
    if (_tapTimes.length > 6) {
      _tapTimes.removeAt(0);
    }
    final computed = StageMetronomeConfig.calculateTapTempoBpm(_tapTimes);
    if (computed != null) {
      _setBpm(computed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = widget.l10n;
    final audioAvailable = ref.watch(offlineAudioPlayerProvider).isAvailable;

    return Container(
      key: const ValueKey<String>('stage_metronome_bar'),
      margin: const EdgeInsets.fromLTRB(4, 4, 4, 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton.tonalIcon(
                key: const ValueKey<String>('metronome_play_button'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: _running ? cs.primary : null,
                  foregroundColor: _running ? cs.onPrimary : null,
                ),
                onPressed: _running ? _stop : _start,
                icon: Icon(_running ? Icons.stop : Icons.play_arrow, size: 18),
                label: Text(l10n.metronomeBpmLabel(_bpm)),
              ),
              const SizedBox(width: 8),
              // Visual beat LEDs
              Row(
                key: const ValueKey<String>('metronome_beat_leds'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var beat = 1; beat <= _beatsPerBar; beat++)
                    AnimatedContainer(
                      key: ValueKey<String>('metronome_led_$beat'),
                      duration: const Duration(milliseconds: 90),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: beat == 1 ? 16 : 12,
                      height: beat == 1 ? 16 : 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _activeBeat == beat
                            ? (beat == 1 ? cs.primary : cs.tertiary)
                            : cs.outlineVariant.withValues(alpha: 0.45),
                        boxShadow: _activeBeat == beat
                            ? [
                                BoxShadow(
                                  color: (beat == 1 ? cs.primary : cs.tertiary)
                                      .withValues(alpha: 0.55),
                                  blurRadius: 10,
                                  spreadRadius: 1.5,
                                ),
                              ]
                            : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                key: const ValueKey<String>('metronome_bpm_down'),
                tooltip: l10n.metronomeDecreaseBpm,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove, size: 18),
                onPressed: _bpm > StageMetronomeConfig.minBpm
                    ? () => _setBpm(_bpm - 2)
                    : null,
              ),
              IconButton(
                key: const ValueKey<String>('metronome_bpm_up'),
                tooltip: l10n.metronomeIncreaseBpm,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add, size: 18),
                onPressed: _bpm < StageMetronomeConfig.maxBpm
                    ? () => _setBpm(_bpm + 2)
                    : null,
              ),
              OutlinedButton(
                key: const ValueKey<String>('metronome_tap_tempo'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: _handleTapTempo,
                child: Text(l10n.metronomeTapTempo),
              ),
              PopupMenuButton<({int beats, int unit})>(
                key: const ValueKey<String>('metronome_time_sig_button'),
                tooltip: l10n.metronomeTimeSignature,
                onSelected: (sig) {
                  setState(() {
                    _beatsPerBar = sig.beats;
                    _beatUnit = sig.unit;
                    if (_activeBeat > _beatsPerBar) _activeBeat = 0;
                  });
                },
                itemBuilder: (_) => StageMetronomeConfig.standardTimeSignatures
                    .map(
                      (sig) => PopupMenuItem<({int beats, int unit})>(
                        value: sig,
                        child: Text('${sig.beats}/${sig.unit}'),
                      ),
                    )
                    .toList(growable: false),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: cs.outlineVariant.withValues(alpha: 0.8),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$_beatsPerBar/$_beatUnit',
                        key: const ValueKey<String>('metronome_time_sig_label'),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.arrow_drop_down,
                        size: 18,
                        color: cs.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              Tooltip(
                message: audioAvailable
                    ? (_clickEnabled
                          ? l10n.metronomeClickOn
                          : l10n.metronomeClickSilent)
                    : l10n.metronomeClickUnavailable,
                child: FilterChip(
                  key: const ValueKey<String>('metronome_click_toggle'),
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(
                    _clickEnabled && audioAvailable
                        ? Icons.volume_up_outlined
                        : Icons.volume_off_outlined,
                    size: 16,
                  ),
                  label: Text(
                    _clickEnabled && audioAvailable
                        ? l10n.metronomeClickOn
                        : l10n.metronomeClickSilent,
                  ),
                  selected: _clickEnabled && audioAvailable,
                  onSelected: audioAvailable
                      ? (v) => setState(() => _clickEnabled = v)
                      : null,
                ),
              ),
              if (widget.onClose != null)
                IconButton(
                  key: const ValueKey<String>('metronome_close_button'),
                  tooltip: l10n.chartsClose,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () {
                    _stop();
                    widget.onClose!();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
