import 'package:bandmole/src/core/audio/offline_audio_player.dart';
import 'package:bandmole/src/core/providers/offline_audio_player_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/capo_advisor.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/stage_metronome.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/song_transpose_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/views/song_view.dart';
import 'package:bandmole/src/features/preferences/domain/pedal_bindings.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/pedal_bindings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/test_app.dart';

class _RecordingAudioPlayer implements OfflineAudioPlayer {
  _RecordingAudioPlayer({this.available = true});

  final bool available;
  final List<Uint8List> played = <Uint8List>[];
  int stopCount = 0;

  @override
  bool get isAvailable => available;

  @override
  Future<void> playWav(Uint8List wavBytes) async {
    played.add(wavBytes);
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CapoAdvisor', () {
    test('ranks Capo 3 top for a Bb song (G/C/D7/Em shapes) and converts sounding <-> played', () {
      const song = '''
{title: Flat Key Ballad}
{key: Bb}
{capo: 3}
[Bb]Line one [Eb]line two [F7]line three [Gm]line four
''';
      final analysis = CapoAdvisor.analyze(rawText: song);
      expect(analysis.soundingKey, 'Bb');
      expect(analysis.directiveCapo, 3);
      expect(analysis.uniqueChords, ['Bb', 'Eb', 'F7', 'Gm']);

      final capo3 = analysis.suggestionForFret(3);
      expect(capo3.playedKey, 'G');
      expect(capo3.openFriendlyCount, 4);
      expect(capo3.mappings.map((m) => m.played).toList(), [
        'G',
        'C',
        'D7',
        'Em',
      ]);
      expect(analysis.suggestions.first.capoFret, 3);

      expect(CapoAdvisor.soundingToPlayedChord('Bb', 3), 'G');
      expect(CapoAdvisor.playedToSoundingChord('G', 3, preferFlats: true), 'Bb');
      expect(CapoAdvisor.isOpenFriendlyChord('G/B'), isTrue);
      expect(CapoAdvisor.isOpenFriendlyChord('F#m7b5'), isFalse);
      expect(CapoAdvisor.isOpenFriendlyChord(''), isFalse);

      // Plain text with no chords still returns safe defaults.
      final empty = CapoAdvisor.analyze(rawText: 'Just plain lyrics');
      expect(empty.uniqueChords, isEmpty);
      expect(empty.soundingKey, isNull);
    });
  });

  group('StageMetronomeConfig', () {
    test('parses {tempo} and {time}, clamps extremes, and calculates tap tempo', () {
      final parsed = SongFormatter.parse('{tempo: 96 bpm}\n{time: 3/4}\n[G]Hi');
      final cfg = StageMetronomeConfig.fromSong(parsed);
      expect(cfg.bpm, 96);
      expect(cfg.beatsPerBar, 3);
      expect(cfg.beatUnit, 4);
      expect(cfg.timeSignatureLabel, '3/4');
      expect(cfg.beatInterval.inMilliseconds, closeTo(625, 2));

      final clamped = StageMetronomeConfig.fromSong(
        SongFormatter.parse('{tempo: 999}\n{time: 15/4}'),
      );
      expect(clamped.bpm, StageMetronomeConfig.maxBpm);
      expect(clamped.beatsPerBar, 12);

      final defaults = StageMetronomeConfig.fromSong(
        SongFormatter.parse('Plain lyrics'),
      );
      expect(defaults.bpm, 120);
      expect(defaults.beatsPerBar, 4);

      final t0 = DateTime(2026, 1, 1, 12, 0, 0);
      expect(StageMetronomeConfig.calculateTapTempoBpm([t0]), isNull);
      expect(
        StageMetronomeConfig.calculateTapTempoBpm([
          t0,
          t0.add(const Duration(milliseconds: 500)),
          t0.add(const Duration(milliseconds: 1000)),
        ]),
        120,
      );
      expect(
        StageMetronomeConfig.calculateTapTempoBpm([
          t0,
          t0.add(const Duration(milliseconds: 50)), // too fast, ignored
        ]),
        isNull,
      );
    });
  });

  group('SongView Capo, Metronome & Foot-Pedal integration', () {
    const sampleSong = '''
{title: Stage Song}
{key: Bb}
{capo: 3}
{tempo: 100}
{time: 3/4}
[Bb]Line 1 [Eb]Line 2 [F7]Line 3 [Gm]Line 4
'''
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n'
        'Extra line\n';

    testWidgets('CapoCalculatorDialog applies played shapes & resets, and StageMetronomeBar pulses beats with optional click', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final audio = _RecordingAudioPlayer(available: true);
      late ProviderContainer container;

      await tester.pumpWidget(
        buildTestApp(
          overrides: [offlineAudioPlayerProvider.overrideWithValue(audio)],
          home: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return const SongView(text: sampleSong);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open Capo Calculator -> shows Capo 3 summary -> inspect chord chip -> Apply played shapes
      await tester.tap(find.byKey(const ValueKey<String>('song_capo_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('capo_calculator_dialog')),
        findsOneWidget,
      );
      expect(
        find.text('Sounding Bb → Capo 3, play G shapes'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('capo_map_Bb_G')));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('capo_apply_shapes_button')),
      );
      await tester.pumpAndSettle();
      expect(container.read(songTransposeProvider), -3);

      // Re-open Capo Calculator and Reset to sounding pitch
      await tester.tap(find.byKey(const ValueKey<String>('song_capo_button')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('capo_reset_transpose_button')),
      );
      await tester.pumpAndSettle();
      expect(container.read(songTransposeProvider), 0);

      // 2. Toggle Stage Metronome -> enable click -> Start -> verify beats & click WAV -> BPM/Tap/TimeSig -> Close
      await tester.tap(
        find.byKey(const ValueKey<String>('song_metronome_toggle')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('stage_metronome_bar')),
        findsOneWidget,
      );
      expect(find.text('100 BPM'), findsOneWidget);
      expect(find.text('3/4'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('metronome_click_toggle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('metronome_play_button')),
      );
      await tester.pump(const Duration(milliseconds: 650));
      expect(audio.played.length, greaterThanOrEqualTo(2));

      // BPM +/- and Time signature menu
      await tester.tap(find.byKey(const ValueKey<String>('metronome_bpm_up')));
      await tester.pump();
      expect(find.text('102 BPM'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('metronome_bpm_down')),
      );
      await tester.pump();
      expect(find.text('100 BPM'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('metronome_tap_tempo')),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(
        find.byKey(const ValueKey<String>('metronome_tap_tempo')),
      );
      await tester.pump();

      await tester.tap(
        find.byKey(const ValueKey<String>('metronome_time_sig_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('4/4').last);
      await tester.pumpAndSettle();
      expect(find.text('4/4'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('metronome_close_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('stage_metronome_bar')),
        findsNothing,
      );
    });

    testWidgets('Bluetooth Foot-Pedal shortcuts drive scroll toggle, page nudge, and gig Next/Prev in SongView', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(500, 420); // Also tests narrow bottom bar!
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var nextCalled = 0;
      var prevCalled = 0;
      late ProviderContainer container;

      await tester.pumpWidget(
        buildTestApp(
          home: Consumer(
            builder: (context, ref, _) {
              container = ProviderScope.containerOf(context);
              return SongView(
                text: sampleSong,
                showGigNavigation: true,
                canGoNext: true,
                canGoPrevious: true,
                onNextSong: () => nextCalled++,
                onPreviousSong: () => prevCalled++,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await container
          .read(pedalBindingsProvider.notifier)
          .applyPreset(PedalBindings.airTurnPageFlip(enabled: true));
      await tester.pumpAndSettle();

      // Space toggles scrolling
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(container.read(autoScrollableTextProvider).isScrolling, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(container.read(autoScrollableTextProvider).isScrolling, isFalse);

      // PageDown / PageUp nudge scroll offset
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pump(const Duration(milliseconds: 350));

      // ArrowRight / ArrowLeft trigger Next / Previous song
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(nextCalled, 1);
      expect(prevCalled, 1);
    });
  });
}
