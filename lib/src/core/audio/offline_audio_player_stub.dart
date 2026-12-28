import 'dart:typed_data';

import 'offline_audio_player.dart';

class StubOfflineAudioPlayer implements OfflineAudioPlayer {
  const StubOfflineAudioPlayer();

  @override
  bool get isAvailable => false;

  @override
  Future<void> playWav(Uint8List wavBytes) async {}

  @override
  Future<void> stop() async {}
}

OfflineAudioPlayer createOfflineAudioPlayer() => const StubOfflineAudioPlayer();
