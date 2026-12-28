import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'offline_audio_player.dart';
import 'offline_audio_player_stub.dart';

typedef AudioCommandRunner = Future<void Function()?> Function(
  String executable,
  List<String> arguments,
);

/// Callback that plays an in-memory WAV buffer natively and returns a cancel
/// callback to stop playback and release native memory.
typedef NativeMemoryWavPlayer = void Function()? Function(Uint8List wavBytes);

typedef _PlaySoundWNative = ffi.Int32 Function(
  ffi.Pointer<ffi.Uint8> pszSound,
  ffi.Pointer<ffi.Void> hmod,
  ffi.Uint32 fdwSound,
);
typedef _PlaySoundWDart = int Function(
  ffi.Pointer<ffi.Uint8> pszSound,
  ffi.Pointer<ffi.Void> hmod,
  int fdwSound,
);

typedef _GetProcessHeapNative = ffi.Pointer<ffi.Void> Function();
typedef _GetProcessHeapDart = ffi.Pointer<ffi.Void> Function();

typedef _HeapAllocNative = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Void> hHeap,
  ffi.Uint32 dwFlags,
  ffi.IntPtr dwBytes,
);
typedef _HeapAllocDart = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Void> hHeap,
  int dwFlags,
  int dwBytes,
);

typedef _HeapFreeNative = ffi.Int32 Function(
  ffi.Pointer<ffi.Void> hHeap,
  ffi.Uint32 dwFlags,
  ffi.Pointer<ffi.Uint8> lpMem,
);
typedef _HeapFreeDart = int Function(
  ffi.Pointer<ffi.Void> hHeap,
  int dwFlags,
  ffi.Pointer<ffi.Uint8> lpMem,
);

/// Zero-dependency Win32 in-memory WAV player using `winmm.dll` `PlaySoundW`
/// (`SND_MEMORY | SND_ASYNC | SND_NODEFAULT`), delivering sub-millisecond
/// playback latency for rapid metronome clicks (60–240+ BPM) and instant
/// chord/scale/lick previews without spawning external processes or temp files.
@visibleForTesting
class WindowsWinMmBackend {
  @visibleForTesting
  WindowsWinMmBackend.raw({
    required this.playSoundW,
    required this.heap,
    required this.heapAlloc,
    required this.heapFree,
  });

  // SND_ASYNC (0x0001) | SND_NODEFAULT (0x0002) | SND_MEMORY (0x0004)
  static const int _sndMemoryAsync = 0x0007;

  final int Function(ffi.Pointer<ffi.Uint8>, ffi.Pointer<ffi.Void>, int)
  playSoundW;
  final ffi.Pointer<ffi.Void> heap;
  final ffi.Pointer<ffi.Uint8> Function(ffi.Pointer<ffi.Void>, int, int)
  heapAlloc;
  final int Function(ffi.Pointer<ffi.Void>, int, ffi.Pointer<ffi.Uint8>)
  heapFree;

  static WindowsWinMmBackend? _cached;
  static bool _loadAttempted = false;

  static WindowsWinMmBackend? tryOpen({bool? isWindowsOverride}) {
    final isWin = isWindowsOverride ?? Platform.isWindows;
    if (!isWin) return null;
    if (_loadAttempted && isWindowsOverride == null) return _cached;
    if (isWindowsOverride == null) _loadAttempted = true;
    try {
      final winmm = ffi.DynamicLibrary.open('winmm.dll');
      final kernel32 = ffi.DynamicLibrary.open('kernel32.dll');
      final playSoundFn = winmm
          .lookupFunction<_PlaySoundWNative, _PlaySoundWDart>('PlaySoundW');
      final getProcessHeap = kernel32
          .lookupFunction<_GetProcessHeapNative, _GetProcessHeapDart>(
            'GetProcessHeap',
          );
      final heapAllocFn = kernel32
          .lookupFunction<_HeapAllocNative, _HeapAllocDart>('HeapAlloc');
      final heapFreeFn = kernel32
          .lookupFunction<_HeapFreeNative, _HeapFreeDart>('HeapFree');
      final procHeap = getProcessHeap();
      if (procHeap == ffi.nullptr) return null;
      final backend = WindowsWinMmBackend.raw(
        playSoundW: playSoundFn,
        heap: procHeap,
        heapAlloc: heapAllocFn,
        heapFree: heapFreeFn,
      );
      if (isWindowsOverride == null) _cached = backend;
      return backend;
    } catch (_) {
      return null;
    }
  }

  void Function()? play(Uint8List wavBytes) {
    final ptr = heapAlloc(heap, 0, wavBytes.length);
    if (ptr == ffi.nullptr) return null;
    ptr.asTypedList(wavBytes.length).setAll(0, wavBytes);
    final ok = playSoundW(ptr, ffi.nullptr, _sndMemoryAsync);
    if (ok == 0) {
      heapFree(heap, 0, ptr);
      return null;
    }
    var freed = false;
    return () {
      if (freed) return;
      freed = true;
      playSoundW(ffi.nullptr, ffi.nullptr, 0);
      heapFree(heap, 0, ptr);
    };
  }
}

class IoOfflineAudioPlayer implements OfflineAudioPlayer {
  IoOfflineAudioPlayer({
    String? operatingSystem,
    String? linuxPlayerExecutable,
    AudioCommandRunner? commandRunner,
    this.windowsMemoryPlayer,
    Directory? tempDirectory,
  }) : _os = operatingSystem ?? Platform.operatingSystem,
       _linuxPlayer =
           linuxPlayerExecutable ??
           ((operatingSystem ?? Platform.operatingSystem) == 'linux'
               ? _detectLinuxPlayer()
               : null),
       _commandRunner = commandRunner ?? _defaultCommandRunner,
       _hasInjectedCommandRunner = commandRunner != null,
       _tempDirectory = tempDirectory ?? Directory.systemTemp;

  final String _os;
  final String? _linuxPlayer;
  final AudioCommandRunner _commandRunner;
  final bool _hasInjectedCommandRunner;
  final NativeMemoryWavPlayer? windowsMemoryPlayer;
  final Directory _tempDirectory;
  void Function()? _cancelActive;
  File? _activeFile;
  int _playToken = 0;

  static String? _detectLinuxPlayer() {
    for (final candidate in const <String>['pw-play', 'paplay', 'aplay']) {
      try {
        final result = Process.runSync('which', <String>[candidate]);
        if (result.exitCode == 0) return candidate;
      } catch (_) {}
    }
    return null;
  }

  static Future<void Function()?> _defaultCommandRunner(
    String executable,
    List<String> arguments,
  ) async {
    final process = await Process.start(executable, arguments);
    return process.kill;
  }

  Future<void> _deleteTempFileSafely(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  @override
  bool get isAvailable {
    if (_os == 'windows' || _os == 'macos') return true;
    if (_os == 'linux') return _linuxPlayer != null;
    return false;
  }

  @override
  Future<void> playWav(Uint8List wavBytes) async {
    if (!isAvailable || wavBytes.isEmpty) return;
    await stop();
    final token = ++_playToken;
    File? tempFile;
    try {
      if (_os == 'windows') {
        final memPlayer =
            windowsMemoryPlayer ??
            (!_hasInjectedCommandRunner
                ? WindowsWinMmBackend.tryOpen()?.play
                : null);
        if (memPlayer != null) {
          final cancel = memPlayer(wavBytes);
          if (cancel != null) {
            if (_playToken != token) {
              cancel();
              return;
            }
            _cancelActive = cancel;
            return;
          }
        }
      }

      tempFile = File(
        '${_tempDirectory.path}${Platform.pathSeparator}'
        'bandmole_audio_${DateTime.now().microsecondsSinceEpoch}_$token.wav',
      );
      await tempFile.writeAsBytes(wavBytes, flush: true);
      if (_playToken != token) {
        await _deleteTempFileSafely(tempFile);
        return;
      }
      _activeFile = tempFile;

      void Function()? cancel;
      if (_os == 'windows') {
        final escapedPath = tempFile.path.replaceAll("'", "''");
        cancel = await _commandRunner('powershell', <String>[
          '-NoProfile',
          '-NonInteractive',
          '-WindowStyle',
          'Hidden',
          '-Command',
          "(New-Object Media.SoundPlayer '$escapedPath').PlaySync()",
        ]);
      } else if (_os == 'macos') {
        cancel = await _commandRunner('afplay', <String>[tempFile.path]);
      } else if (_os == 'linux' && _linuxPlayer != null) {
        cancel = await _commandRunner(_linuxPlayer, <String>[tempFile.path]);
      }

      if (_playToken != token) {
        if (cancel != null) {
          try {
            cancel();
          } catch (_) {}
        }
        await _deleteTempFileSafely(tempFile);
        return;
      }
      _cancelActive = cancel;
    } catch (_) {
      if (tempFile != null && _activeFile?.path == tempFile.path) {
        _activeFile = null;
      }
      if (tempFile != null) {
        await _deleteTempFileSafely(tempFile);
      }
    }
  }

  @override
  Future<void> stop() async {
    _playToken++;
    final cancel = _cancelActive;
    _cancelActive = null;
    if (cancel != null) {
      try {
        cancel();
      } catch (_) {}
    }
    final file = _activeFile;
    _activeFile = null;
    if (file != null) {
      await _deleteTempFileSafely(file);
    }
  }
}

OfflineAudioPlayer createOfflineAudioPlayer() {
  if (Platform.environment.containsKey('FLUTTER_TEST')) {
    return const StubOfflineAudioPlayer();
  }
  return IoOfflineAudioPlayer();
}
