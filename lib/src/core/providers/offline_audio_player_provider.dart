import 'dart:async';

import 'package:bandmole/src/core/audio/offline_audio_player.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<OfflineAudioPlayer> offlineAudioPlayerProvider =
    Provider<OfflineAudioPlayer>((ref) {
      final player = createPlatformOfflineAudioPlayer();
      ref.onDispose(() {
        unawaited(player.stop());
      });
      return player;
    });
