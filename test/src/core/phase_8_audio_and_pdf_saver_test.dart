import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:bandmole/src/core/audio/offline_audio_player.dart';
import 'package:bandmole/src/core/audio/offline_audio_player_io.dart';
import 'package:bandmole/src/core/audio/offline_audio_player_stub.dart';
import 'package:bandmole/src/core/audio/offline_audio_synth.dart';
import 'package:bandmole/src/core/data/pdf_file_saver.dart';
import 'package:bandmole/src/core/data/pdf_file_saver_io.dart';
import 'package:bandmole/src/core/data/pdf_file_saver_stub.dart';
import 'package:bandmole/src/features/song_charts/domain/built_in_guitar_licks.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OfflineAudioSynth', () {
    test('computes MIDI frequencies and extracts fretted/keyboard MIDI notes', () {
      expect(OfflineAudioSynth.midiToFrequency(69), closeTo(440.0, 0.01));
      expect(OfflineAudioSynth.midiToFrequency(60), closeTo(261.63, 0.05));

      const guitarC = ChordChart(
        id: 'c_open',
        chordName: 'C',
        normalizedChordName: 'C',
        instrument: ChordInstrument.guitar,
        voicingName: 'Open',
        frets: [-1, 3, 2, 0, 1, 0],
        fingers: [0, 3, 2, 0, 1, 0],
        baseFret: 1,
        notes: ['C', 'E', 'G'],
        intervals: ['1', '3', '5'],
        source: ChordChartSource.builtIn,
        ranking: ChordChartRanking(
          musicalPreference: 1.0,
          commonVoicing: 1.0,
          difficultyScore: 0.1,
          fretMovement: 0.1,
          overallScore: 0.95,
          confidence: 0.95,
          difficulty: ChordDifficulty.easy,
        ),
      );
      expect(
        OfflineAudioSynth.midiNotesForChordChart(guitarC),
        [48, 52, 55, 60, 64],
      );

      const pianoC = ChordChart(
        id: 'piano_c',
        chordName: 'C',
        normalizedChordName: 'C',
        instrument: ChordInstrument.piano,
        voicingName: 'Root',
        frets: [],
        fingers: [],
        keys: [0, 4, 7],
        baseFret: 1,
        notes: ['C', 'E', 'G'],
        intervals: ['1', '3', '5'],
        source: ChordChartSource.builtIn,
        ranking: ChordChartRanking(
          musicalPreference: 1.0,
          commonVoicing: 1.0,
          difficultyScore: 0.1,
          fretMovement: 0.0,
          overallScore: 0.95,
          confidence: 0.95,
          difficulty: ChordDifficulty.easy,
        ),
      );
      expect(OfflineAudioSynth.midiNotesForChordChart(pianoC), [48, 52, 55]);
    });

    test('synthesizes valid RIFF/WAVE PCM16 payloads for chords, scales, licks, and metronome clicks', () {
      void expectValidWav(Uint8List bytes) {
        expect(bytes.length, greaterThan(44));
        expect(ascii.decode(bytes.sublist(0, 4)), 'RIFF');
        expect(ascii.decode(bytes.sublist(8, 12)), 'WAVE');
        expect(ascii.decode(bytes.sublist(12, 16)), 'fmt ');
        expect(ascii.decode(bytes.sublist(36, 40)), 'data');
      }

      expectValidWav(OfflineAudioSynth.synthesizeChordWav(const [48, 52, 55]));
      expectValidWav(
        OfflineAudioSynth.synthesizeChordWav(
          const [60, 64, 67],
          isKeyboard: true,
        ),
      );
      expectValidWav(OfflineAudioSynth.synthesizeChordWav(const []));
      expectValidWav(
        OfflineAudioSynth.synthesizeScaleWav(const [60, 62, 64, 65, 67]),
      );
      expectValidWav(OfflineAudioSynth.synthesizeScaleWav(const []));

      final lick = BuiltInGuitarLicks.all.first;
      expectValidWav(OfflineAudioSynth.synthesizeLickWav(lick));
      expectValidWav(
        OfflineAudioSynth.synthesizeLickWav(lick, transposeSemitones: -4),
      );
      final highFretLick = GuitarLick(
        id: 'high_test',
        title: 'High',
        style: LickStyle.rock,
        difficulty: LickDifficulty.intermediate,
        defaultKey: 'A',
        scaleId: 'minor_pentatonic',
        chordContext: 'Am7',
        description: 'High fret test',
        tempoBpm: 120,
        events: const [
          LickTabEvent(step: 0, stringIndex: 0, fret: 18, technique: 'b'),
          LickTabEvent(step: 0, stringIndex: 2, fret: 17), // dyad at same step
          LickTabEvent(step: 1, stringIndex: 0, fret: 18, technique: 'r'),
          LickTabEvent(step: 2, stringIndex: 1, fret: 15, technique: '/'),
          LickTabEvent(step: 3, stringIndex: 1, fret: 17, technique: r'\'),
          LickTabEvent(step: 4, stringIndex: 2, fret: 14, technique: 'h'),
          LickTabEvent(step: 5, stringIndex: 2, fret: 12, technique: 'p'),
          LickTabEvent(step: 6, stringIndex: 2, fret: 14, technique: '~'),
          LickTabEvent(step: 7, stringIndex: 9, fret: 5), // Out-of-bounds ignored
        ],
      );
      expectValidWav(
        OfflineAudioSynth.synthesizeLickWav(highFretLick, transposeSemitones: 6),
      );
      for (final style in LickStyle.values) {
        expectValidWav(
          OfflineAudioSynth.synthesizeLickWav(
            highFretLick.copyWith(style: style),
          ),
        );
      }
      final emptyLick = highFretLick.copyWith(events: const []);
      expectValidWav(OfflineAudioSynth.synthesizeLickWav(emptyLick));

      expectValidWav(
        OfflineAudioSynth.synthesizeMetronomeClickWav(accented: true),
      );
      expectValidWav(
        OfflineAudioSynth.synthesizeMetronomeClickWav(accented: false),
      );
    });
  });

  group('OfflineAudioPlayer & PdfFileSaver', () {
    test('IoOfflineAudioPlayer handles Windows, macOS, Linux, Android, stop, and errors', () async {
      final tempDir = await Directory.systemTemp.createTemp('bandmole_audio_t');
      addTearDown(() => tempDir.delete(recursive: true));

      final invocations = <(String, List<String>)>[];
      var cancelled = 0;
      Future<void Function()?> fakeRunner(String exe, List<String> args) async {
        invocations.add((exe, args));
        return () => cancelled++;
      }

      final wav = OfflineAudioSynth.synthesizeMetronomeClickWav(accented: true);

      final win = IoOfflineAudioPlayer(
        operatingSystem: 'windows',
        commandRunner: fakeRunner,
        tempDirectory: tempDir,
      );
      expect(win.isAvailable, isTrue);
      await win.playWav(wav);
      expect(invocations.last.$1, 'powershell');
      await win.stop();
      expect(cancelled, 1);

      // Low-latency in-memory Windows playback path (used for fast metronome & previews).
      var memPlayed = 0;
      var memStopped = 0;
      final winFast = IoOfflineAudioPlayer(
        operatingSystem: 'windows',
        windowsMemoryPlayer: (bytes) {
          memPlayed++;
          return () => memStopped++;
        },
        tempDirectory: tempDir,
      );
      await winFast.playWav(wav);
      await winFast.playWav(wav);
      expect(memPlayed, 2);
      expect(memStopped, 1);
      await winFast.stop();
      expect(memStopped, 2);

      // WindowsWinMmBackend handles non-Windows, null allocation, PlaySound failure, and clean play/stop.
      expect(WindowsWinMmBackend.tryOpen(isWindowsOverride: false), isNull);
      final nullAllocBackend = WindowsWinMmBackend.raw(
        playSoundW: (_, _, _) => 1,
        heap: ffi.nullptr,
        heapAlloc: (_, _, _) => ffi.nullptr,
        heapFree: (_, _, _) => 1,
      );
      expect(nullAllocBackend.play(wav), isNull);

      // Exercise WindowsWinMmBackend play/double-stop/failure on all OSes (Win32 heap on Windows, libc malloc/free on Linux/macOS).
      final silentWav = OfflineAudioSynth.encodePcm16Wav(const [0.0, 0.0]);
      late final ffi.Pointer<ffi.Void> testHeap;
      late final ffi.Pointer<ffi.Uint8> Function(ffi.Pointer<ffi.Void>, int, int)
      testAlloc;
      late final int Function(
        ffi.Pointer<ffi.Void>,
        int,
        ffi.Pointer<ffi.Uint8>,
      )
      testFree;

      if (Platform.isWindows) {
        final realWinMm = WindowsWinMmBackend.tryOpen();
        expect(realWinMm, isNotNull);
        final cancelReal = realWinMm!.play(silentWav);
        expect(cancelReal, isNotNull);
        cancelReal!();
        cancelReal(); // idempotent double stop

        final kernel32 = ffi.DynamicLibrary.open('kernel32.dll');
        testHeap = kernel32.lookupFunction<
          ffi.Pointer<ffi.Void> Function(),
          ffi.Pointer<ffi.Void> Function()
        >('GetProcessHeap')();
        testAlloc = kernel32.lookupFunction<
          ffi.Pointer<ffi.Uint8> Function(
            ffi.Pointer<ffi.Void>,
            ffi.Uint32,
            ffi.IntPtr,
          ),
          ffi.Pointer<ffi.Uint8> Function(ffi.Pointer<ffi.Void>, int, int)
        >('HeapAlloc');
        testFree = kernel32.lookupFunction<
          ffi.Int32 Function(
            ffi.Pointer<ffi.Void>,
            ffi.Uint32,
            ffi.Pointer<ffi.Uint8>,
          ),
          int Function(ffi.Pointer<ffi.Void>, int, ffi.Pointer<ffi.Uint8>)
        >('HeapFree');
      } else {
        final libc = ffi.DynamicLibrary.process();
        final cMalloc = libc.lookupFunction<
          ffi.Pointer<ffi.Uint8> Function(ffi.IntPtr),
          ffi.Pointer<ffi.Uint8> Function(int)
        >('malloc');
        final cFree = libc.lookupFunction<
          ffi.Void Function(ffi.Pointer<ffi.Uint8>),
          void Function(ffi.Pointer<ffi.Uint8>)
        >('free');
        testHeap = ffi.nullptr;
        testAlloc = (_, _, size) => cMalloc(size);
        testFree = (_, _, ptr) {
          cFree(ptr);
          return 1;
        };
      }

      var playCalls = 0;
      var freeCalls = 0;
      final okBackend = WindowsWinMmBackend.raw(
        playSoundW: (_, _, _) {
          playCalls++;
          return 1;
        },
        heap: testHeap,
        heapAlloc: testAlloc,
        heapFree: (h, f, p) {
          freeCalls++;
          return testFree(h, f, p);
        },
      );
      final cancelOk = okBackend.play(silentWav);
      expect(cancelOk, isNotNull);
      cancelOk!();
      cancelOk(); // idempotent double stop
      expect(playCalls, 2);
      expect(freeCalls, 1);

      var freedOnFail = 0;
      final failPlayBackend = WindowsWinMmBackend.raw(
        playSoundW: (_, _, _) => 0,
        heap: testHeap,
        heapAlloc: testAlloc,
        heapFree: (h, f, p) {
          freedOnFail++;
          return testFree(h, f, p);
        },
      );
      expect(failPlayBackend.play(silentWav), isNull);
      expect(freedOnFail, 1);

      final mac = IoOfflineAudioPlayer(
        operatingSystem: 'macos',
        commandRunner: fakeRunner,
        tempDirectory: tempDir,
      );
      expect(mac.isAvailable, isTrue);
      await mac.playWav(wav);
      expect(invocations.last.$1, 'afplay');
      await mac.stop();

      final linuxOk = IoOfflineAudioPlayer(
        operatingSystem: 'linux',
        linuxPlayerExecutable: 'paplay',
        commandRunner: fakeRunner,
        tempDirectory: tempDir,
      );
      expect(linuxOk.isAvailable, isTrue);
      await linuxOk.playWav(wav);
      expect(invocations.last.$1, 'paplay');
      await linuxOk.stop();

      final android = IoOfflineAudioPlayer(
        operatingSystem: 'android',
        commandRunner: fakeRunner,
        tempDirectory: tempDir,
      );
      expect(android.isAvailable, isFalse);
      await android.playWav(wav); // safe no-op

      final throwingPlayer = IoOfflineAudioPlayer(
        operatingSystem: 'windows',
        commandRunner: (_, _) async => throw StateError('audio fail'),
        tempDirectory: tempDir,
      );
      await throwingPlayer.playWav(wav); // swallowed safely
      await throwingPlayer.stop();

      const stub = StubOfflineAudioPlayer();
      expect(stub.isAvailable, isFalse);
      await stub.playWav(wav);
      await stub.stop();
      // Under FLUTTER_TEST, createPlatformOfflineAudioPlayer returns stub.
      expect(createPlatformOfflineAudioPlayer().isAvailable, isFalse);
    });

    test('IoPdfFileSaver writes PDF via custom picker, handles cancel, and StubPdfFileSaver returns null', () async {
      final tempDir = await Directory.systemTemp.createTemp('bandmole_pdf_t');
      addTearDown(() => tempDir.delete(recursive: true));
      final targetPath = '${tempDir.path}${Platform.pathSeparator}out';

      final saver = IoPdfFileSaver(
        pathPicker: ({required dialogTitle, required fileName, required bytes}) async =>
            targetPath,
      );
      final res = await saver.savePdf(
        bytes: Uint8List.fromList([0x25, 0x50, 0x44, 0x46]),
        suggestedFileName: 'song_sheet',
        dialogTitle: 'Export PDF',
      );
      expect(res?.fileName, 'song_sheet.pdf');
      expect(res?.savedPath, '$targetPath.pdf');
      expect(await File('$targetPath.pdf').readAsBytes(), [0x25, 0x50, 0x44, 0x46]);

      final cancelledSaver = IoPdfFileSaver(
        pathPicker: ({required dialogTitle, required fileName, required bytes}) async =>
            null,
      );
      expect(
        await cancelledSaver.savePdf(
          bytes: Uint8List(4),
          suggestedFileName: 'a.pdf',
          dialogTitle: 'Export',
        ),
        isNull,
      );

      const stubSaver = StubPdfFileSaver();
      expect(
        await stubSaver.savePdf(
          bytes: Uint8List(4),
          suggestedFileName: 'a.pdf',
          dialogTitle: 'Export',
        ),
        isNull,
      );
      expect(createPlatformPdfFileSaver(), isA<PdfFileSaver>());
    });
  });
}
