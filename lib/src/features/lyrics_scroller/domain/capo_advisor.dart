import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';

class CapoChordMapping {
  const CapoChordMapping({
    required this.sounding,
    required this.played,
    required this.isOpenFriendly,
  });

  final String sounding;
  final String played;
  final bool isOpenFriendly;
}

class CapoSuggestion {
  const CapoSuggestion({
    required this.capoFret,
    required this.soundingKey,
    required this.playedKey,
    required this.openFriendlyCount,
    required this.totalChordCount,
    required this.easeScore,
    required this.mappings,
  });

  final int capoFret;
  final String? soundingKey;
  final String? playedKey;
  final int openFriendlyCount;
  final int totalChordCount;
  final int easeScore;
  final List<CapoChordMapping> mappings;
}

class CapoAnalysis {
  const CapoAnalysis({
    required this.soundingKey,
    required this.directiveCapo,
    required this.uniqueChords,
    required this.suggestions,
    required this.byFretMap,
  });

  final String? soundingKey;
  final int? directiveCapo;
  final List<String> uniqueChords;
  final List<CapoSuggestion> suggestions;
  final Map<int, CapoSuggestion> byFretMap;

  CapoSuggestion suggestionForFret(int fret) =>
      byFretMap[fret.clamp(0, 9)] ?? suggestions.first;
}

/// Pure-Dart capo calculator and open-chord playability advisor.
///
/// Computes played chord shapes (`sounding - capoFret` semitones) and ranks
/// capo positions `0..9` by how many chords land on ergonomic open shapes.
class CapoAdvisor {
  const CapoAdvisor._();

  static const Set<String> _openFriendlyRoots = <String>{
    'C',
    'G',
    'D',
    'A',
    'E',
    'Am',
    'Em',
    'Dm',
    'C7',
    'G7',
    'D7',
    'A7',
    'E7',
    'Am7',
    'Em7',
    'Dm7',
    'Cmaj7',
    'Gmaj7',
    'Dmaj7',
    'Amaj7',
    'Emaj7',
    'Fmaj7',
    'Cadd9',
    'Gadd9',
    'Dadd9',
    'Aadd9',
    'G6',
    'C6',
    'D6',
    'A6',
    'E6',
    'Dsus2',
    'Dsus4',
    'Asus2',
    'Asus4',
    'Esus4',
    'Gsus4',
    'Csus2',
    'C5',
    'G5',
    'D5',
    'A5',
    'E5',
    'B7',
  };

  static const Set<String> _flatLeaningKeys = <String>{
    'F',
    'Bb',
    'Eb',
    'Ab',
    'Db',
    'Gb',
    'Dm',
    'Gm',
    'Cm',
    'Fm',
    'Bbm',
    'Ebm',
  };

  static String soundingToPlayedChord(
    String soundingChord,
    int capoFret, {
    bool? preferFlats,
  }) => SongFormatter.transposeChord(
    soundingChord,
    -capoFret,
    preferFlats: preferFlats,
  );

  static String playedToSoundingChord(
    String playedChord,
    int capoFret, {
    bool? preferFlats,
  }) => SongFormatter.transposeChord(
    playedChord,
    capoFret,
    preferFlats: preferFlats,
  );

  static bool isOpenFriendlyChord(String chord) {
    final trimmed = chord.trim();
    if (trimmed.isEmpty) return false;
    if (_openFriendlyRoots.contains(trimmed)) return true;
    final slashIdx = trimmed.lastIndexOf('/');
    if (slashIdx > 0) {
      final base = trimmed.substring(0, slashIdx);
      final bass = trimmed.substring(slashIdx + 1);
      if (_openFriendlyRoots.contains(base) &&
          const <String>{'C', 'D', 'E', 'F#', 'G', 'A', 'B'}.contains(bass)) {
        return true;
      }
    }
    return false;
  }

  /// Analyzes [rawText] (at the current [transposeSemitones] sounding pitch)
  /// and returns ranked capo positions `0..9`.
  static CapoAnalysis analyze({
    required String rawText,
    int transposeSemitones = 0,
  }) {
    final parsed = SongFormatter.parse(
      rawText,
      transposeSemitones: transposeSemitones,
    );
    final uniqueChords = <String>[];
    final seen = <String>{};
    for (final song in parsed.allSongs) {
      for (final section in song.sections) {
        for (final line in section.lines) {
          for (final segment in line.segments) {
            final chord = segment.chord?.trim();
            if (chord == null || chord.isEmpty || chord.startsWith('*')) {
              continue;
            }
            if (seen.add(chord)) {
              uniqueChords.add(chord);
            }
          }
        }
      }
    }

    final soundingKey = parsed.key?.trim().isNotEmpty == true
        ? parsed.key!.trim()
        : (uniqueChords.isNotEmpty ? uniqueChords.first : null);

    final byFret = <int, CapoSuggestion>{};
    final ranked = <CapoSuggestion>[];

    for (var capo = 0; capo <= 9; capo++) {
      // Resolve flat spelling first so flat-leaning keys (F, Bb, Eb, Ab, Db,
      // Gb, Dm, Gm, Cm, Fm, Bbm, Ebm) are not mis-spelled as A#, D#, G#.
      final flatCandidate = soundingKey == null
          ? null
          : (capo == 0
                ? soundingKey
                : soundingToPlayedChord(soundingKey, capo, preferFlats: true));
      final preferFlats =
          flatCandidate != null && _flatLeaningKeys.contains(flatCandidate);
      final playedKey = soundingKey == null
          ? null
          : (capo == 0
                ? soundingKey
                : soundingToPlayedChord(
                    soundingKey,
                    capo,
                    preferFlats: preferFlats,
                  ));

      final mappings = <CapoChordMapping>[];
      var openCount = 0;
      for (final chord in uniqueChords) {
        final played = capo == 0
            ? chord
            : soundingToPlayedChord(chord, capo, preferFlats: preferFlats);
        final isOpen = isOpenFriendlyChord(played);
        if (isOpen) openCount++;
        mappings.add(
          CapoChordMapping(
            sounding: chord,
            played: played,
            isOpenFriendly: isOpen,
          ),
        );
      }

      final rawScore = uniqueChords.isEmpty
          ? (capo == 0 ? 100 : (100 - capo * 8))
          : ((openCount * 100) / uniqueChords.length).round();
      final highFretPenalty = capo > 5 ? (capo - 5) * 4 : 0;
      final score = (rawScore - highFretPenalty).clamp(0, 100);

      final suggestion = CapoSuggestion(
        capoFret: capo,
        soundingKey: soundingKey,
        playedKey: playedKey,
        openFriendlyCount: openCount,
        totalChordCount: uniqueChords.length,
        easeScore: score,
        mappings: List<CapoChordMapping>.unmodifiable(mappings),
      );
      byFret[capo] = suggestion;
      ranked.add(suggestion);
    }

    ranked.sort((a, b) {
      final scoreCmp = b.easeScore.compareTo(a.easeScore);
      if (scoreCmp != 0) return scoreCmp;
      final openCmp = b.openFriendlyCount.compareTo(a.openFriendlyCount);
      if (openCmp != 0) return openCmp;
      return a.capoFret.compareTo(b.capoFret);
    });

    return CapoAnalysis(
      soundingKey: soundingKey,
      directiveCapo: parsed.capo,
      uniqueChords: List<String>.unmodifiable(uniqueChords),
      suggestions: List<CapoSuggestion>.unmodifiable(ranked),
      byFretMap: Map<int, CapoSuggestion>.unmodifiable(byFret),
    );
  }
}
