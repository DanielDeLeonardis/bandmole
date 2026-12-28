import 'dart:typed_data';

import 'offline_audio_player_stub.dart'
    if (dart.library.io) 'offline_audio_player_io.dart'
    if (dart.library.js_interop) 'offline_audio_player_web.dart'
    as impl;

/// Platform-neutral offline WAV playback interface. Gracefully reports
/// [isAvailable] as `false` when no audio backend is present.
abstract interface class OfflineAudioPlayer {
  bool get isAvailable;
  Future<void> playWav(Uint8List wavBytes);
  Future<void> stop();
}

OfflineAudioPlayer createPlatformOfflineAudioPlayer() =>
    impl.createOfflineAudioPlayer();
