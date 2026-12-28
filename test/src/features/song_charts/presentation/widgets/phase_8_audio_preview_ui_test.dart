import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/src/core/audio/offline_audio_player.dart';
import 'package:bandmole/src/core/providers/offline_audio_player_provider.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../helpers/test_app.dart';

class _FakeAudioPlayer implements OfflineAudioPlayer {
  _FakeAudioPlayer({this.available = true});
  final bool available;
  final List<Uint8List> played = <Uint8List>[];

  @override
  bool get isAvailable => available;

  @override
  Future<void> playWav(Uint8List wavBytes) async {
    played.add(wavBytes);
  }

  @override
  Future<void> stop() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Offline audio preview plays synthesized WAVs for Chords, Scales & Modes, and Guitar Licks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final audio = _FakeAudioPlayer(available: true);
    await tester.pumpWidget(
      buildTestApp(
        overrides: [offlineAudioPlayerProvider.overrideWithValue(audio)],
        home: Scaffold(
          body: ChartsPanelView(
            favoritesRepository:
                SharedPreferencesChordChartFavoritesRepository(),
            searchDebounce: Duration.zero,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Play chord preview in Chords mode
    final playChordBtn = find.byIcon(Icons.volume_up_outlined).first;
    await tester.tap(playChordBtn);
    await tester.pumpAndSettle();
    expect(audio.played, hasLength(1));
    expect(ascii.decode(audio.played.last.sublist(0, 4)), 'RIFF');

    // 2. Switch to Scales & Modes and play scale preview
    await tester.tap(find.byKey(const ValueKey<String>('charts_mode_scales')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('scales_play_button')));
    await tester.pumpAndSettle();
    expect(audio.played, hasLength(2));
    expect(ascii.decode(audio.played.last.sublist(0, 4)), 'RIFF');

    // 3. Switch to Licks and play lick preview
    await tester.tap(find.byKey(const ValueKey<String>('charts_mode_licks')));
    await tester.pumpAndSettle();
    final playLickBtn = find.byIcon(Icons.volume_up_outlined).first;
    await tester.tap(playLickBtn);
    await tester.pumpAndSettle();
    expect(audio.played, hasLength(3));
    expect(ascii.decode(audio.played.last.sublist(0, 4)), 'RIFF');
  });
}
