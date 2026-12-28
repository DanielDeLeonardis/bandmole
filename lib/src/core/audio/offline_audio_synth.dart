import 'dart:math' as math;
import 'dart:typed_data';

import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';

/// Pure-Dart offline PCM16 WAV synthesizer for chord voicings, scales, guitar
/// licks (Karplus-Strong physical plucked-string modeling with bend/slide/
/// vibrato/legato articulation), and crisp percussive metronome clicks.
class OfflineAudioSynth {
  const OfflineAudioSynth._();

  static const int defaultSampleRate = 44100;
  static const List<int> _standardGuitarMidi = <int>[40, 45, 50, 55, 59, 64];

  /// Converts a MIDI note number (`69` = A4 = `440.0 Hz`) to frequency in Hz.
  static double midiToFrequency(int midi) =>
      440.0 * math.pow(2.0, (midi - 69) / 12.0);

  /// Extracts playable MIDI note numbers from a fretted or keyboard [ChordChart].
  static List<int> midiNotesForChordChart(
    ChordChart chart, {
    InstrumentTuning? tuning,
  }) {
    if (chart.isKeyboard && chart.keys.isNotEmpty) {
      final notes = chart.keys
          .map((k) => (48 + k).clamp(24, 108))
          .toList(growable: false)
        ..sort();
      return notes;
    }

    final openMidi =
        tuning?.openStringMidi ??
        BuiltInInstrumentCatalog.findTuning(
          chart.instrument,
          chart.tuningId,
        ).openStringMidi;
    if (openMidi.isEmpty || chart.frets.isEmpty) return const <int>[];

    final notes = <int>[];
    final count = math.min(chart.frets.length, openMidi.length);
    for (var s = 0; s < count; s++) {
      final fret = chart.frets[s];
      if (fret < 0) continue; // Muted string
      notes.add((openMidi[s] + fret).clamp(24, 108));
    }
    return notes;
  }

  /// Synthesizes a chord voicing as a 16-bit PCM WAV buffer. Fretted chords use
  /// Karplus-Strong plucked guitar strings with a natural strum stagger;
  /// keyboard chords sound simultaneously with a warm electric-piano envelope.
  static Uint8List synthesizeChordWav(
    List<int> midiNotes, {
    bool isKeyboard = false,
    int sampleRate = defaultSampleRate,
  }) {
    if (midiNotes.isEmpty) {
      return encodePcm16Wav(const <double>[0.0], sampleRate: sampleRate);
    }
    final strumStepSec = isKeyboard ? 0.008 : 0.030;
    final noteDurationSec = isKeyboard ? 1.20 : 1.45;
    final totalDurationSec =
        noteDurationSec + strumStepSec * (midiNotes.length - 1);
    final totalSamples = (totalDurationSec * sampleRate).round();
    final mix = List<double>.filled(totalSamples, 0.0);

    for (var idx = 0; idx < midiNotes.length; idx++) {
      final freq = midiToFrequency(midiNotes[idx]);
      final startSample = (idx * strumStepSec * sampleRate).round();
      final noteSamples = (noteDurationSec * sampleRate).round();
      if (isKeyboard) {
        _renderKeyboardNote(
          mix,
          startSample: startSample,
          lengthSamples: noteSamples,
          frequency: freq,
          sampleRate: sampleRate,
        );
      } else {
        _renderGuitarStringNote(
          mix,
          startSample: startSample,
          lengthSamples: noteSamples,
          frequency: freq,
          sampleRate: sampleRate,
          seed: 1009 + idx * 97 + midiNotes[idx] * 13,
          pickPosition: 0.19,
          brightness: 0.56,
          warmDrive: 0.18,
        );
      }
    }
    return encodePcm16Wav(mix, sampleRate: sampleRate);
  }

  /// Synthesizes an ascending scale sequence as a 16-bit PCM WAV buffer using
  /// warm plucked guitar strings.
  static Uint8List synthesizeScaleWav(
    List<int> midiNotes, {
    int sampleRate = defaultSampleRate,
  }) {
    if (midiNotes.isEmpty) {
      return encodePcm16Wav(const <double>[0.0], sampleRate: sampleRate);
    }
    const stepSec = 0.22;
    const noteTailSec = 0.44;
    final totalDurationSec = stepSec * (midiNotes.length - 1) + noteTailSec;
    final totalSamples = (totalDurationSec * sampleRate).round();
    final mix = List<double>.filled(totalSamples, 0.0);

    for (var i = 0; i < midiNotes.length; i++) {
      final freq = midiToFrequency(midiNotes[i]);
      final startSample = (i * stepSec * sampleRate).round();
      final lenSamples = (noteTailSec * sampleRate).round();
      _renderGuitarStringNote(
        mix,
        startSample: startSample,
        lengthSamples: lenSamples,
        frequency: freq,
        sampleRate: sampleRate,
        seed: 2027 + i * 53 + midiNotes[i] * 7,
        pickPosition: 0.21,
        brightness: 0.54,
        warmDrive: 0.14,
      );
    }
    return encodePcm16Wav(mix, sampleRate: sampleRate);
  }

  /// Synthesizes a [GuitarLick] using Karplus-Strong physical guitar string
  /// modeling with authentic pick attack, per-string note choking, warm amp
  /// body tone, and technique articulation (hammer-on, pull-off, bend, release,
  /// slide up/down, and vibrato).
  static Uint8List synthesizeLickWav(
    GuitarLick lick, {
    int transposeSemitones = 0,
    int sampleRate = defaultSampleRate,
  }) {
    if (lick.events.isEmpty) {
      return encodePcm16Wav(const <double>[0.0], sampleRate: sampleRate);
    }

    // Match GuitarLick's octave-safe playable fret shift.
    var shift = transposeSemitones;
    final minFret = lick.events.map((e) => e.fret).reduce(math.min);
    final maxFret = lick.events.map((e) => e.fret).reduce(math.max);
    if (minFret + shift < 0) {
      shift += 12;
    } else if (maxFret + shift > 22 && minFret + shift >= 12) {
      shift -= 12;
    }

    // Treat each TAB step as an eighth-note at tempoBpm, capped to 6.5 seconds.
    final bpm = lick.tempoBpm.clamp(40, 240);
    final stepSec = (60.0 / bpm) * 0.5;
    final maxStep = lick.events.map((e) => e.step).reduce(math.max);
    final totalDurationSec = math.min(6.5, (maxStep + 1) * stepSec + 0.65);
    final totalSamples = (totalDurationSec * sampleRate).round();
    final mix = List<double>.filled(totalSamples, 0.0);

    // Sort valid events chronologically so same-string notes choke cleanly.
    final validEvents =
        lick.events
            .where(
              (e) =>
                  e.stringIndex >= 0 &&
                  e.stringIndex < _standardGuitarMidi.length,
            )
            .toList(growable: false)
          ..sort((a, b) {
            final stepDiff = a.step.compareTo(b.step);
            return stepDiff != 0
                ? stepDiff
                : a.stringIndex.compareTo(b.stringIndex);
          });

    // Style-aware guitar tone (bright clean acoustic/country vs warm driven rock/blues/metal).
    final (double warmDrive, double brightness, double pickPos) =
        switch (lick.style) {
          LickStyle.acousticFolk => (0.08, 0.60, 0.22),
          LickStyle.jazz => (0.14, 0.36, 0.30),
          LickStyle.country => (0.18, 0.66, 0.14),
          LickStyle.funk => (0.20, 0.64, 0.15),
          LickStyle.blues => (0.42, 0.55, 0.18),
          LickStyle.rock => (0.52, 0.58, 0.16),
          LickStyle.metalHardRock => (0.72, 0.62, 0.14),
        };

    for (var i = 0; i < validEvents.length; i++) {
      final event = validEvents[i];
      final shiftedFret = (event.fret + shift).clamp(0, 24);
      final midi = _standardGuitarMidi[event.stringIndex] + shiftedFret;
      final startSample = (event.step * stepSec * sampleRate).round();
      if (startSample >= totalSamples) continue;

      // Find the next note on the SAME string to choke naturally like a real guitar.
      var defaultNoteSec = math.max(0.45, stepSec * 2.4);
      if (event.technique == '~' || event.technique == 'b') {
        defaultNoteSec = math.max(defaultNoteSec, stepSec * 3.0);
      }
      var endSample = math.min(
        totalSamples,
        startSample + (defaultNoteSec * sampleRate).round(),
      );
      for (var j = i + 1; j < validEvents.length; j++) {
        final next = validEvents[j];
        if (next.stringIndex == event.stringIndex && next.step > event.step) {
          final nextStart = (next.step * stepSec * sampleRate).round();
          // Leave a tiny 10ms overlap for smooth cross-choke.
          final chokeEnd = nextStart + (0.010 * sampleRate).round();
          if (chokeEnd < endSample) {
            endSample = chokeEnd;
          }
          break;
        }
      }

      final lengthSamples = math.max(1, endSample - startSample);
      final isLegato = event.technique == 'h' || event.technique == 'p';
      _renderGuitarStringNote(
        mix,
        startSample: startSample,
        lengthSamples: lengthSamples,
        frequency: midiToFrequency(midi),
        sampleRate: sampleRate,
        seed: 4099 + i * 131 + midi * 17,
        pickPosition: pickPos,
        brightness: isLegato ? brightness * 0.78 : brightness,
        warmDrive: warmDrive,
        technique: event.technique,
        gain: isLegato ? 0.84 : 1.0,
      );
    }

    return encodePcm16Wav(mix, sampleRate: sampleRate);
  }

  /// Synthesizes a crisp, short percussive woodblock click for the stage
  /// metronome (optimized for tight, low-latency playback up to 240+ BPM).
  static Uint8List synthesizeMetronomeClickWav({
    required bool accented,
    int sampleRate = defaultSampleRate,
  }) {
    const durationSec = 0.036;
    final totalSamples = (durationSec * sampleRate).round();
    final samples = List<double>.filled(totalSamples, 0.0);
    final baseFreq = accented ? 1480.0 : 980.0;
    final twoPi = 2.0 * math.pi;
    final attackSamples = math.max(1, (0.0012 * sampleRate).round());

    var rngState = accented ? 0x13579BDF : 0x2468ACE1;
    double nextNoise() {
      rngState = (rngState * 1664525 + 1013904223) & 0x7FFFFFFF;
      return (rngState / 0x3FFFFFFF) - 1.0;
    }

    for (var i = 0; i < totalSamples; i++) {
      final t = i / sampleRate;
      final attack = i < attackSamples ? i / attackSamples : 1.0;
      final env = attack * math.exp(-t * 115.0);
      final transient = math.exp(-t * 480.0) * 0.35 * nextNoise();
      final tone =
          math.sin(twoPi * baseFreq * t) +
          0.40 * math.sin(twoPi * baseFreq * 1.98 * t) +
          0.18 * math.sin(twoPi * baseFreq * 3.12 * t);
      samples[i] = (tone * env + transient * attack) * (accented ? 0.95 : 0.70);
    }
    return encodePcm16Wav(samples, sampleRate: sampleRate);
  }

  /// Physical-modeling Karplus-Strong plucked guitar string synthesizer with
  /// pick-position comb filtering, fractional delay interpolation, natural
  /// high-frequency string damping, warm amp/body coloration, and pitch
  /// articulation for bends, releases, slides, vibrato, and legato.
  static void _renderGuitarStringNote(
    List<double> buffer, {
    required int startSample,
    required int lengthSamples,
    required double frequency,
    required int sampleRate,
    required int seed,
    required double pickPosition,
    required double brightness,
    required double warmDrive,
    String? technique,
    double gain = 1.0,
  }) {
    final end = math.min(buffer.length, startSample + lengthSamples);
    final total = end - startSample;
    if (total <= 0 || frequency < 30.0) return;

    // Allocate ring buffer large enough for worst-case downward pitch slide (-3 semitones).
    final minFreq = frequency * 0.80;
    final ringSize = math.max(64, (sampleRate / minFreq).ceil() + 8);
    final ring = Float64List(ringSize);
    final baseDelay = (sampleRate / frequency).clamp(4.0, ringSize - 4.0);
    final initLen = baseDelay.round().clamp(4, ringSize - 2);

    // Deterministic PRNG for noise burst excitation.
    var rng = (seed ^ 0x5DEECE66D) & 0x7FFFFFFF;
    double nextNoise() {
      rng = (rng * 1664525 + 1013904223) & 0x7FFFFFFF;
      return (rng / 0x3FFFFFFF) - 1.0;
    }

    // Generate warm pick-plucked excitation (smoothed noise + pick-position comb).
    final rawNoise = Float64List(initLen);
    var lp = 0.0;
    final noiseSmooth = (0.35 + brightness * 0.45).clamp(0.25, 0.85);
    for (var i = 0; i < initLen; i++) {
      final n = nextNoise();
      lp = lp + noiseSmooth * (n - lp);
      rawNoise[i] = lp;
    }
    final pickDelay = math.max(1, (initLen * pickPosition).round());
    var dcSum = 0.0;
    for (var i = 0; i < initLen; i++) {
      final delayed = i >= pickDelay ? rawNoise[i - pickDelay] : 0.0;
      // Pick-position comb creates authentic guitar string harmonic profile.
      final pluck = rawNoise[i] - 0.62 * delayed;
      ring[i] = pluck;
      dcSum += pluck;
    }
    // Remove DC offset from excitation burst.
    final dcMean = dcSum / initLen;
    for (var i = 0; i < initLen; i++) {
      ring[i] -= dcMean;
    }

    // Frequency-aware loop damping: low strings sustain slightly longer than high strings.
    final freqNorm = ((frequency - 82.0) / 900.0).clamp(0.0, 1.0);
    final baseDecay = 0.9968 - freqNorm * 0.0042;
    final blend = (0.38 + brightness * 0.36).clamp(0.30, 0.78);

    final attackSamples = math.max(
      1,
      ((technique == 'h' || technique == 'p' ? 0.006 : 0.002) * sampleRate)
          .round(),
    );
    final releaseSamples = math.max(1, (0.018 * sampleRate).round());

    var writeIdx = initLen % ringSize;
    var prevLoop = ring[(writeIdx - 1 + ringSize) % ringSize];
    // 1-pole high-pass (~75 Hz) + gentle body resonance state.
    var hpPrevIn = 0.0;
    var hpPrevOut = 0.0;
    final hpAlpha = 1.0 / (1.0 + (2.0 * math.pi * 75.0 / sampleRate));
    var bodyLp = 0.0;
    final bodyAlpha = (2.0 * math.pi * 220.0 / sampleRate).clamp(0.005, 0.15);

    for (var local = 0; local < total; local++) {
      final frac = local / total;
      final t = local / sampleRate;

      // Compute instantaneous pitch shift in semitones for guitar techniques.
      var semitoneOffset = 0.0;
      if (technique == 'b') {
        final ramp = (frac / 0.38).clamp(0.0, 1.0);
        final eased = 1.0 - (1.0 - ramp) * (1.0 - ramp);
        semitoneOffset = 2.0 * eased;
      } else if (technique == 'r') {
        final ramp = (frac / 0.38).clamp(0.0, 1.0);
        semitoneOffset = 2.0 * (1.0 - ramp);
      } else if (technique == '/') {
        final ramp = (frac / 0.16).clamp(0.0, 1.0);
        semitoneOffset = -2.0 * (1.0 - ramp);
      } else if (technique == r'\') {
        if (frac > 0.70) {
          final ramp = ((frac - 0.70) / 0.30).clamp(0.0, 1.0);
          semitoneOffset = -2.5 * ramp;
        }
      } else if (technique == '~') {
        final vibRamp = ((t - 0.06) / 0.10).clamp(0.0, 1.0);
        semitoneOffset = 0.22 * vibRamp * math.sin(2.0 * math.pi * 5.6 * t);
      }

      final currentDelay =
          (baseDelay / math.pow(2.0, semitoneOffset / 12.0)).clamp(
            4.0,
            ringSize - 3.0,
          );
      final readPos = writeIdx - currentDelay;
      var idx0 = readPos.floor();
      final mu = readPos - idx0;
      idx0 = ((idx0 % ringSize) + ringSize) % ringSize;
      final idx1 = (idx0 + 1) % ringSize;
      final delayedSample = ring[idx0] * (1.0 - mu) + ring[idx1] * mu;

      // Two-point weighted low-pass string damping inside the feedback loop.
      final filtered = baseDecay * (blend * delayedSample + (1.0 - blend) * prevLoop);
      prevLoop = delayedSample;
      ring[writeIdx] = filtered;
      writeIdx = (writeIdx + 1) % ringSize;

      // Gentle high-pass + acoustic/cabinet low-mid body warmth.
      final hpOut = hpAlpha * (hpPrevOut + filtered - hpPrevIn);
      hpPrevIn = filtered;
      hpPrevOut = hpOut;
      bodyLp += bodyAlpha * (hpOut - bodyLp);
      var out = hpOut + 0.22 * bodyLp;

      // Subtle warm tube/amp soft saturation for electric guitar presence.
      if (warmDrive > 0.0) {
        final driven = out * (1.0 + warmDrive * 2.4);
        out = driven / (1.0 + warmDrive * 1.4 * driven.abs());
      }

      final attack = local < attackSamples ? local / attackSamples : 1.0;
      final remaining = total - local;
      final release = remaining < releaseSamples
          ? remaining / releaseSamples
          : 1.0;
      buffer[startSample + local] += out * attack * release * gain;
    }
  }

  static void _renderKeyboardNote(
    List<double> buffer, {
    required int startSample,
    required int lengthSamples,
    required double frequency,
    required int sampleRate,
  }) {
    final end = math.min(buffer.length, startSample + lengthSamples);
    if (startSample >= end) return;
    final twoPi = 2.0 * math.pi;
    final attackSamples = math.max(1, (0.005 * sampleRate).round());
    final releaseSamples = math.max(1, (0.03 * sampleRate).round());

    for (var i = startSample; i < end; i++) {
      final local = i - startSample;
      final t = local / sampleRate;
      final attack = local < attackSamples ? local / attackSamples : 1.0;
      final remaining = end - i;
      final release = remaining < releaseSamples
          ? remaining / releaseSamples
          : 1.0;
      final env = attack * release * math.exp(-t * 2.9);
      final wave =
          math.sin(twoPi * frequency * t) +
          0.32 * math.exp(-t * 5.5) * math.sin(twoPi * frequency * 2.0 * t) +
          0.12 * math.exp(-t * 9.0) * math.sin(twoPi * frequency * 3.0 * t);
      buffer[i] += wave * env;
    }
  }

  /// Encodes normalized mono floating-point [samples] into a standard 16-bit
  /// PCM RIFF/WAVE binary payload.
  static Uint8List encodePcm16Wav(
    List<double> samples, {
    int sampleRate = defaultSampleRate,
  }) {
    var peak = 0.0;
    for (final s in samples) {
      final a = s.abs();
      if (a > peak) peak = a;
    }
    final gain = peak > 0.0001 ? 0.85 / peak : 1.0;

    final dataSize = samples.length * 2;
    final byteData = ByteData(44 + dataSize);

    void writeAscii(int offset, String text) {
      for (var i = 0; i < text.length; i++) {
        byteData.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    byteData.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little); // PCM chunk size
    byteData.setUint16(20, 1, Endian.little); // Format = PCM
    byteData.setUint16(22, 1, Endian.little); // Mono
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little); // ByteRate
    byteData.setUint16(32, 2, Endian.little); // BlockAlign
    byteData.setUint16(34, 16, Endian.little); // BitsPerSample
    writeAscii(36, 'data');
    byteData.setUint32(40, dataSize, Endian.little);

    var offset = 44;
    for (final sample in samples) {
      final scaled = (sample * gain * 32767.0).round().clamp(-32768, 32767);
      byteData.setInt16(offset, scaled, Endian.little);
      offset += 2;
    }

    return byteData.buffer.asUint8List();
  }
}
