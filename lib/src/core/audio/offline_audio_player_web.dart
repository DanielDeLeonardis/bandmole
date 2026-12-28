import 'dart:js_interop';
import 'dart:typed_data';

import 'offline_audio_player.dart';

@JS('Blob')
extension type _JsBlob._(JSObject _) implements JSObject {
  external factory _JsBlob(JSArray<JSAny> parts, _JsBlobOptions options);
}

extension type _JsBlobOptions._(JSObject _) implements JSObject {
  external factory _JsBlobOptions({String type});
}

@JS('URL')
extension type _JsUrl._(JSObject _) implements JSObject {
  external static String createObjectURL(_JsBlob blob);
  external static void revokeObjectURL(String url);
}

@JS('Audio')
extension type _JsAudio._(JSObject _) implements JSObject {
  external factory _JsAudio(String src);
  external JSPromise<JSAny?>? play();
  external void pause();
  external set currentTime(num value);
  external void addEventListener(String type, JSFunction listener);
}

class WebOfflineAudioPlayer implements OfflineAudioPlayer {
  _JsAudio? _activeAudio;
  String? _activeUrl;
  int _playToken = 0;

  @override
  bool get isAvailable => true;

  void _releaseIfCurrent(int token, String url) {
    if (_playToken != token) return;
    _activeAudio = null;
    if (_activeUrl == url) {
      _activeUrl = null;
      try {
        _JsUrl.revokeObjectURL(url);
      } catch (_) {}
    }
  }

  @override
  Future<void> playWav(Uint8List wavBytes) async {
    if (wavBytes.isEmpty) return;
    await stop();
    final token = ++_playToken;
    String? createdUrl;
    try {
      final jsBytes = wavBytes.toJS;
      final blob = _JsBlob(
        <JSAny>[jsBytes].toJS,
        _JsBlobOptions(type: 'audio/wav'),
      );
      final url = _JsUrl.createObjectURL(blob);
      createdUrl = url;
      final audio = _JsAudio(url);
      final onDone = (() => _releaseIfCurrent(token, url)).toJS;
      audio.addEventListener('ended', onDone);
      audio.addEventListener('error', onDone);
      if (_playToken != token) {
        _JsUrl.revokeObjectURL(url);
        return;
      }
      _activeUrl = url;
      _activeAudio = audio;
      final promise = audio.play();
      if (promise != null) {
        await promise.toDart;
      }
      if (_playToken != token) {
        audio.pause();
        _JsUrl.revokeObjectURL(url);
      }
    } catch (_) {
      if (createdUrl != null) {
        _releaseIfCurrent(token, createdUrl);
      }
    }
  }

  @override
  Future<void> stop() async {
    _playToken++;
    try {
      _activeAudio?.pause();
      _activeAudio?.currentTime = 0;
    } catch (_) {}
    _activeAudio = null;
    final url = _activeUrl;
    _activeUrl = null;
    if (url != null) {
      try {
        _JsUrl.revokeObjectURL(url);
      } catch (_) {}
    }
  }
}

OfflineAudioPlayer createOfflineAudioPlayer() => WebOfflineAudioPlayer();
