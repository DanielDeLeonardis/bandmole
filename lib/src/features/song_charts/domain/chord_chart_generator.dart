import 'package:bandmole/src/features/song_charts/domain/built_in_chord_library.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';

class ChordChartGenerator {
  const ChordChartGenerator();

  List<ChordChart> generate(
    ParsedChord chord,
    ChordInstrument instrument, {
    int maxResults = 8,
    Set<String> excludeIds = const <String>{},
    int referenceFret = 1,
  }) {
    final strict = _generatePass(
      chord: chord,
      instrument: instrument,
      maxResults: maxResults,
      excludeIds: excludeIds,
      referenceFret: referenceFret,
      allowInversionFallback: false,
    );

    if (strict.length >= maxResults) {
      return strict.sublist(0, maxResults);
    }

    // Relaxed fallback allowing scored inversions when strict root-position
    // yields fewer than maxResults (e.g., dense 4-string bass altered chords).
    final seen = <String>{...excludeIds, ...strict.map((c) => c.id)};
    final relaxed = _generatePass(
      chord: chord,
      instrument: instrument,
      maxResults: maxResults - strict.length,
      excludeIds: seen,
      referenceFret: referenceFret,
      allowInversionFallback: true,
    );

    final combined = <ChordChart>[...strict, ...relaxed]
      ..sort((a, b) {
        final scoreCmp = b.ranking.overallScore.compareTo(
          a.ranking.overallScore,
        );
        if (scoreCmp != 0) return scoreCmp;
        return a.baseFret.compareTo(b.baseFret);
      });

    if (combined.length <= maxResults) return combined;
    return combined.sublist(0, maxResults);
  }

  List<ChordChart> _generatePass({
    required ParsedChord chord,
    required ChordInstrument instrument,
    required int maxResults,
    required Set<String> excludeIds,
    required int referenceFret,
    required bool allowInversionFallback,
  }) {
    final candidates = <ChordChart>[];
    final seenIds = <String>{...excludeIds};
    final allowedPcs = chord.pitchClasses;
    final requiredPcs = chord.requiredPitchClasses;
    final stringCount = instrument.stringCount;
    final minSounded = instrument == ChordInstrument.bass
        ? (requiredPcs.length >= 3 && !allowInversionFallback ? 3 : 2)
        : (requiredPcs.length <= 2 ? 2 : 3);
    final maxInteriorMutes = instrument == ChordInstrument.ukulele ? 0 : 1;
    final maxPerWindow = maxResults > 4 ? maxResults : 4;

    final maxWindowStart = instrument.maxFret - instrument.maxSpan + 1;
    for (var windowStart = 1; windowStart <= maxWindowStart; windowStart++) {
      final windowEnd = windowStart + instrument.maxSpan - 1;
      final optionsPerString = <List<int>>[];

      for (var s = 0; s < stringCount; s++) {
        final openMidi = instrument.openStringMidi[s];
        final options = <int>[];
        if (windowStart <= 2 && allowedPcs.contains(openMidi % 12)) {
          options.add(0);
        }
        for (var fret = windowStart; fret <= windowEnd; fret++) {
          if (allowedPcs.contains((openMidi + fret) % 12)) {
            options.add(fret);
          }
        }
        options.add(-1);
        optionsPerString.add(options);
      }

      final windowCandidates = <ChordChart>[];
      final current = List<int>.filled(stringCount, -1);

      void search(int stringIndex, int soundedCount) {
        if (windowCandidates.length >= maxPerWindow * 3) return;

        if (stringIndex == stringCount) {
          if (soundedCount < minSounded) return;
          final id = ChordChart.buildId(instrument, current);
          if (seenIds.contains(id)) return;

          // Check interior mutes
          var firstSounded = -1;
          var lastSounded = -1;
          for (var s = 0; s < stringCount; s++) {
            if (current[s] >= 0) {
              if (firstSounded == -1) firstSounded = s;
              lastSounded = s;
            }
          }
          var interiorMutes = 0;
          for (var s = firstSounded + 1; s < lastSounded; s++) {
            if (current[s] < 0) interiorMutes++;
          }
          if (interiorMutes > maxInteriorMutes) return;

          // Check pitch classes & lowest sounded pitch
          final soundedPcs = <int>{};
          int? lowestMidi;
          int? lowestPc;
          for (var s = 0; s < stringCount; s++) {
            if (current[s] < 0) continue;
            final midi = instrument.openStringMidi[s] + current[s];
            final pc = midi % 12;
            soundedPcs.add(pc);
            if (lowestMidi == null || midi < lowestMidi) {
              lowestMidi = midi;
              lowestPc = pc;
            }
          }

          // Bass requirement:
          // - Slash chords: match lowest pitch OR string-0 re-entrant G on ukulele.
          // - Non-slash chords: root in bass during strict pass; allow inversions in fallback.
          if (chord.isSlashChord) {
            final string0Pc = current[0] >= 0
                ? (instrument.openStringMidi[0] + current[0]) % 12
                : null;
            final matchesSlash =
                lowestPc == chord.bassPitchClass ||
                (instrument == ChordInstrument.ukulele &&
                    string0Pc == chord.bassPitchClass);
            if (!matchesSlash) return;
          } else if (!allowInversionFallback &&
              instrument != ChordInstrument.ukulele &&
              lowestPc != chord.rootPitchClass) {
            return;
          }

          // Required tone coverage
          var targetRequiredCount = requiredPcs.length > stringCount
              ? stringCount
              : (instrument == ChordInstrument.bass && requiredPcs.length > 3
                    ? 3
                    : requiredPcs.length);
          if (allowInversionFallback && targetRequiredCount > 2) {
            targetRequiredCount -= 1;
          }
          final coveredRequired = requiredPcs.where(soundedPcs.contains).length;
          if (coveredRequired < targetRequiredCount) return;

          final fingering = assignFingering(current);
          if (fingering == null) return;

          final fretsCopy = List<int>.of(current, growable: false);
          final voicing = _describeVoicing(
            chord: chord,
            frets: fretsCopy,
            barres: fingering.barres,
            lowestPc: lowestPc ?? chord.rootPitchClass,
          );

          final chart = BuiltInChordLibrary.buildChartFromShape(
            chord: chord,
            instrument: instrument,
            frets: fretsCopy,
            fingers: fingering.fingers,
            barres: fingering.barres,
            voicingName: voicing.name,
            voicingType: voicing.type,
            voicingFret: voicing.fret,
            source: ChordChartSource.generated,
            referenceFret: referenceFret,
          );
          seenIds.add(id);
          windowCandidates.add(chart);
          return;
        }

        final remainingStrings = stringCount - stringIndex;
        for (final fret in optionsPerString[stringIndex]) {
          final nextSounded = soundedCount + (fret >= 0 ? 1 : 0);
          if (nextSounded + remainingStrings - 1 < minSounded) continue;
          current[stringIndex] = fret;
          search(stringIndex + 1, nextSounded);
        }
      }

      search(0, 0);

      if (windowCandidates.isNotEmpty) {
        windowCandidates.sort(
          (a, b) => b.ranking.overallScore.compareTo(a.ranking.overallScore),
        );
        candidates.addAll(
          windowCandidates.length > maxPerWindow
              ? windowCandidates.sublist(0, maxPerWindow)
              : windowCandidates,
        );
      }
    }

    candidates.sort((a, b) {
      final scoreCmp = b.ranking.overallScore.compareTo(a.ranking.overallScore);
      if (scoreCmp != 0) return scoreCmp;
      return a.baseFret.compareTo(b.baseFret);
    });

    return candidates;
  }

  static ({List<int> fingers, List<ChordBarre> barres})? assignFingering(
    List<int> frets,
  ) {
    final frettedIndices = <int>[];
    var minFret = 999;
    var maxFret = 0;
    for (var s = 0; s < frets.length; s++) {
      if (frets[s] > 0) {
        frettedIndices.add(s);
        if (frets[s] < minFret) minFret = frets[s];
        if (frets[s] > maxFret) maxFret = frets[s];
      }
    }

    if (frettedIndices.isEmpty) {
      return (
        fingers: List<int>.filled(frets.length, 0),
        barres: const <ChordBarre>[],
      );
    }
    if (maxFret - minFret > 3) return null;

    final fingers = List<int>.filled(frets.length, 0);
    final barres = <ChordBarre>[];

    // 1. Index-finger barre on minFret across >= 2 strings (no open strings between)
    final minFretStrings = frettedIndices
        .where((s) => frets[s] == minFret)
        .toList(growable: false);
    final hasOpenBetweenMin =
        minFretStrings.length >= 2 &&
        _hasOpenBetween(frets, minFretStrings.first, minFretStrings.last);

    final useIndexBarre =
        minFretStrings.length >= 2 &&
        !hasOpenBetweenMin &&
        (frettedIndices.length > 4 || minFretStrings.length >= 3);

    var nextFinger = 1;
    if (useIndexBarre) {
      for (final s in minFretStrings) {
        fingers[s] = 1;
      }
      barres.add(
        ChordBarre(
          fret: minFret,
          startString: minFretStrings.first,
          endString: minFretStrings.last,
          finger: 1,
        ),
      );
      nextFinger = 2;
    }

    // 2. Partial upper-finger barre (e.g., A-shape ring-finger barre x-2-4-4-4-2)
    final remainingBeforeUpper = frettedIndices
        .where((s) => fingers[s] == 0)
        .toList();
    if (remainingBeforeUpper.length >= 3) {
      final byFret = <int, List<int>>{};
      for (final s in remainingBeforeUpper) {
        byFret.putIfAbsent(frets[s], () => <int>[]).add(s);
      }
      final needsBarre = remainingBeforeUpper.length > (5 - nextFinger);
      for (final entry in byFret.entries) {
        final strings = entry.value..sort();
        if ((strings.length >= 3 || (needsBarre && strings.length >= 2)) &&
            _isContiguousWithoutLowerFret(
              frets,
              strings.first,
              strings.last,
              entry.key,
            )) {
          final barreFinger = entry.key - minFret >= 2 ? 3 : nextFinger;
          if (barreFinger <= 4) {
            for (final s in strings) {
              fingers[s] = barreFinger;
            }
            barres.add(
              ChordBarre(
                fret: entry.key,
                startString: strings.first,
                endString: strings.last,
                finger: barreFinger,
              ),
            );
            break;
          }
        }
      }
    }

    // 3. Assign remaining fretted notes sorted by fret then low-to-high string
    final usedFingers = fingers.where((f) => f > 0).toSet();
    final remaining = frettedIndices.where((s) => fingers[s] == 0).toList()
      ..sort((a, b) {
        final fretCmp = frets[a].compareTo(frets[b]);
        return fretCmp != 0 ? fretCmp : a.compareTo(b);
      });

    for (final s in remaining) {
      while (usedFingers.contains(nextFinger)) {
        nextFinger++;
      }
      if (nextFinger > 4) return null;
      fingers[s] = nextFinger;
      usedFingers.add(nextFinger);
      nextFinger++;
    }

    return (fingers: fingers, barres: barres);
  }

  static bool _hasOpenBetween(List<int> frets, int start, int end) {
    for (var s = start + 1; s < end; s++) {
      if (frets[s] == 0) return true;
    }
    return false;
  }

  static bool _isContiguousWithoutLowerFret(
    List<int> frets,
    int start,
    int end,
    int barreFret,
  ) {
    for (var s = start; s <= end; s++) {
      if (frets[s] < barreFret) return false;
    }
    return true;
  }

  static ({String name, ChordVoicingType type, int? fret}) _describeVoicing({
    required ParsedChord chord,
    required List<int> frets,
    required List<ChordBarre> barres,
    required int lowestPc,
  }) {
    final positive = frets.where((f) => f > 0).toList()..sort();
    final hasOpen = frets.any((f) => f == 0);
    final minFret = positive.isEmpty ? 0 : positive.first;

    if (chord.isSlashChord) {
      return hasOpen
          ? (name: 'Open slash', type: ChordVoicingType.openSlash, fret: null)
          : (
              name: 'Slash voicing (fret $minFret)',
              type: ChordVoicingType.slashVoicing,
              fret: minFret,
            );
    }
    if (lowestPc != chord.rootPitchClass) {
      return (
        name: 'Inversion (fret $minFret)',
        type: ChordVoicingType.inversion,
        fret: minFret,
      );
    }
    if (barres.isNotEmpty) {
      return (
        name: 'Barre (fret ${barres.first.fret})',
        type: ChordVoicingType.barre,
        fret: barres.first.fret,
      );
    }
    if (hasOpen) {
      return (
        name: 'Open voicing',
        type: ChordVoicingType.openVoicing,
        fret: null,
      );
    }
    return (
      name: 'Position $minFret',
      type: ChordVoicingType.position,
      fret: minFret,
    );
  }
}
