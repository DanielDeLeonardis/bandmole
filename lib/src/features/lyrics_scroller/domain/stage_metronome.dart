import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';

/// Parsed tempo and time-signature defaults for the Stage Metronome.
class StageMetronomeConfig {
  const StageMetronomeConfig({
    required this.bpm,
    required this.beatsPerBar,
    required this.beatUnit,
  });

  static const int minBpm = 30;
  static const int maxBpm = 260;
  static const int defaultBpm = 120;

  static const List<({int beats, int unit})> standardTimeSignatures =
      <({int beats, int unit})>[
        (beats: 2, unit: 4),
        (beats: 3, unit: 4),
        (beats: 4, unit: 4),
        (beats: 5, unit: 4),
        (beats: 6, unit: 8),
      ];

  final int bpm;
  final int beatsPerBar;
  final int beatUnit;

  String get timeSignatureLabel => '$beatsPerBar/$beatUnit';

  Duration get beatInterval =>
      Duration(milliseconds: (60000 / bpm.clamp(minBpm, maxBpm)).round());

  static final RegExp _bpmPattern = RegExp(r'(\d{2,3})');
  static final RegExp _timePattern = RegExp(r'(\d{1,2})\s*/\s*(\d{1,2})');

  /// Extracts `{tempo}` and `{time}` from a parsed ChordPro song, falling back
  /// gracefully to 120 BPM in 4/4 when omitted or unparseable.
  factory StageMetronomeConfig.fromSong(SongFormattingResult song) {
    final bpmMatch = song.tempo == null
        ? null
        : _bpmPattern.firstMatch(song.tempo!);
    final parsedBpm = bpmMatch == null ? null : int.tryParse(bpmMatch.group(1)!);
    final bpm = (parsedBpm ?? defaultBpm).clamp(minBpm, maxBpm);

    final timeMatch = song.time == null
        ? null
        : _timePattern.firstMatch(song.time!);
    final beats = timeMatch == null
        ? 4
        : (int.tryParse(timeMatch.group(1)!) ?? 4).clamp(1, 12);
    final unit = timeMatch == null
        ? 4
        : (int.tryParse(timeMatch.group(2)!) ?? 4).clamp(2, 16);

    return StageMetronomeConfig(bpm: bpm, beatsPerBar: beats, beatUnit: unit);
  }

  /// Calculates average BPM from recent tap timestamps, returning `null` when
  /// fewer than 2 valid taps are present.
  static int? calculateTapTempoBpm(List<DateTime> taps) {
    if (taps.length < 2) return null;
    final intervalsMs = <int>[];
    for (var i = 1; i < taps.length; i++) {
      final delta = taps[i].difference(taps[i - 1]).inMilliseconds;
      if (delta >= 200 && delta <= 2500) {
        intervalsMs.add(delta);
      }
    }
    if (intervalsMs.isEmpty) return null;
    final avgMs = intervalsMs.reduce((a, b) => a + b) / intervalsMs.length;
    return (60000.0 / avgMs).round().clamp(minBpm, maxBpm);
  }
}
