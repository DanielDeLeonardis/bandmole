import 'package:bandmole/src/features/song_charts/domain/built_in_chord_library.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';

class ChordChartGenerator {
  const ChordChartGenerator();

  List<ChordChart> generate(
    ParsedChord chord,
    ChordInstrument instrument, {
    InstrumentTuning? tuning,
    int maxResults = 8,
    Set<String> excludeIds = const <String>{},
    int referenceFret = 1,
    int? requiredBassPitchClass,
  }) {
    final activeTuning =
        tuning ?? BuiltInInstrumentCatalog.defaultTuningFor(instrument);
    if (instrument.isKeyboard) {
      return _generateKeyboard(
        chord: chord,
        instrument: instrument,
        tuning: activeTuning,
        maxResults: maxResults,
        excludeIds: excludeIds,
        requiredBassPitchClass: requiredBassPitchClass,
      );
    }

    final strict = _generatePass(
      chord: chord,
      instrument: instrument,
      tuning: activeTuning,
      maxResults: maxResults,
      excludeIds: excludeIds,
      referenceFret: referenceFret,
      allowInversionFallback: false,
      requiredBassPitchClass: requiredBassPitchClass,
    );

    if (strict.length >= maxResults) {
      return strict.sublist(0, maxResults);
    }

    final seen = <String>{...excludeIds, ...strict.map((c) => c.id)};
    final relaxed = _generatePass(
      chord: chord,
      instrument: instrument,
      tuning: activeTuning,
      maxResults: maxResults - strict.length,
      excludeIds: seen,
      referenceFret: referenceFret,
      allowInversionFallback: true,
      requiredBassPitchClass: requiredBassPitchClass,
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

  List<ChordChart> _generateKeyboard({
    required ParsedChord chord,
    required ChordInstrument instrument,
    required InstrumentTuning tuning,
    required int maxResults,
    required Set<String> excludeIds,
    int? requiredBassPitchClass,
  }) {
    if (chord.isPolychord) {
      return _generateKeyboardPolychord(
        chord: chord,
        instrument: instrument,
        tuning: tuning,
        maxResults: maxResults,
        excludeIds: excludeIds,
      );
    }

    final results = <ChordChart>[];
    final seenIds = <String>{...excludeIds};
    final intervals = chord.intervals.toList()..sort();
    final pcs = intervals
        .map((interval) => (chord.rootPitchClass + interval) % 12)
        .toList(growable: false);
    if (pcs.isEmpty) return results;

    final targetBass =
        requiredBassPitchClass ??
        (chord.isSlashChord ? chord.bassPitchClass : null);

    void addCandidate(
      List<int> rawKeys,
      String voicingName,
      ChordVoicingType type,
      double commonScore,
    ) {
      if (results.length >= maxResults || rawKeys.isEmpty) return;
      final normalized = _normalizeKeyboardKeys(rawKeys);
      if (normalized.isEmpty) return;
      if (targetBass != null && normalized.first % 12 != targetBass) return;
      final chart = BuiltInChordLibrary.buildKeyboardChart(
        chord: chord,
        instrument: instrument,
        tuning: tuning,
        keys: normalized,
        voicingName: voicingName,
        voicingType: type,
        source: ChordChartSource.generated,
        commonVoicingScore: commonScore,
      );
      if (seenIds.add(chart.id)) {
        results.add(chart);
      }
    }

    // 1. Inversions (root, 1st, 2nd, 3rd) for close-position voicings
    const inversionNames = <String>[
      'Root position',
      '1st inversion',
      '2nd inversion',
      '3rd inversion',
    ];
    for (var rot = 0; rot < pcs.length && rot < inversionNames.length; rot++) {
      final rotated = <int>[
        ...pcs.sublist(rot),
        ...pcs.sublist(0, rot),
      ];
      if (targetBass != null && rotated.first != targetBass) {
        continue;
      }
      final keys = _stackAscendingKeys(rotated);
      addCandidate(
        keys,
        inversionNames[rot],
        rot == 0 ? ChordVoicingType.openVoicing : ChordVoicingType.inversion,
        0.92 - (rot * 0.04),
      );

      // Also provide a spread/open voicing when filtering to a specific bass note
      if (targetBass != null && keys.length >= 3) {
        final spread = <int>[
          keys[0],
          ...keys.sublist(2),
          keys[1] + 12,
        ]..sort();
        if (spread.last < 24) {
          addCandidate(
            spread,
            '${inversionNames[rot]} (open)',
            rot == 0
                ? ChordVoicingType.openVoicing
                : ChordVoicingType.inversion,
            0.84 - (rot * 0.03),
          );
        }
      }
    }

    // 2. Open/spread voicing (raise the middle tone up an octave for 3-4 note chords)
    if (pcs.length >= 3 && targetBass == null) {
      final close = _stackAscendingKeys(pcs);
      if (close.length >= 3) {
        final spread = <int>[
          close[0],
          ...close.sublist(2),
          close[1] + 12,
        ]..sort();
        if (spread.last < 24) {
          addCandidate(
            spread,
            'Open voicing',
            ChordVoicingType.openVoicing,
            0.84,
          );
        }
      }
    }

    // 3. Slash bass + upper chord inversions
    if (targetBass != null) {
      final upperPcs = pcs.where((pc) => pc != targetBass).toList();
      for (var rot = 0; rot < upperPcs.length && rot < 3; rot++) {
        final rotatedUpper = <int>[
          ...upperPcs.sublist(rot),
          ...upperPcs.sublist(0, rot),
        ];
        final keys = _stackAscendingKeys(<int>[
          targetBass,
          ...rotatedUpper,
        ]);
        addCandidate(
          keys,
          chord.isSlashChord ? 'Slash voicing' : 'Inversion',
          chord.isSlashChord
              ? ChordVoicingType.slashVoicing
              : ChordVoicingType.inversion,
          0.9 - (rot * 0.04),
        );
      }
    }

    return results;
  }

  List<ChordChart> _generateKeyboardPolychord({
    required ParsedChord chord,
    required ChordInstrument instrument,
    required InstrumentTuning tuning,
    required int maxResults,
    required Set<String> excludeIds,
  }) {
    final results = <ChordChart>[];
    final seenIds = <String>{...excludeIds};
    final lower = chord.lowerChord!;
    final upper = chord.upperChord!;

    final lowerPcs = (lower.intervals.toList()..sort())
        .map((i) => (lower.rootPitchClass + i) % 12)
        .toList(growable: false);
    final upperPcs = (upper.intervals.toList()..sort())
        .map((i) => (upper.rootPitchClass + i) % 12)
        .toList(growable: false);
    if (lowerPcs.isEmpty || upperPcs.isEmpty) return results;

    void tryAdd(
      List<int> lowerOrder,
      List<int> upperOrder,
      String name,
      double commonScore,
    ) {
      if (results.length >= maxResults) return;
      final lowerKeys = _stackAscendingKeys(lowerOrder, maxKeyExclusive: 36);
      if (lowerKeys.length < lowerOrder.length) return;
      final floor = lowerKeys.last + 1;
      final upperKeys = <int>[];
      var cursor = floor;
      for (final pc in upperOrder) {
        var key = pc % 12;
        while (key < cursor) {
          key += 12;
        }
        if (key < 36) {
          upperKeys.add(key);
          cursor = key + 1;
        }
      }
      if (upperKeys.length < upperOrder.length) return;
      final chart = BuiltInChordLibrary.buildKeyboardPolychordChart(
        chord: chord,
        instrument: instrument,
        tuning: tuning,
        lowerKeys: lowerKeys,
        upperKeys: upperKeys,
        voicingName: name,
        source: ChordChartSource.generated,
        commonVoicingScore: commonScore,
      );
      if (seenIds.add(chart.id)) {
        results.add(chart);
      }
    }

    const upperLabels = <String>[
      'Polychord (root stack)',
      'Polychord (upper 1st inv)',
      'Polychord (upper 2nd inv)',
    ];
    for (var rot = 0; rot < upperPcs.length && rot < upperLabels.length; rot++) {
      final rotatedUpper = <int>[
        ...upperPcs.sublist(rot),
        ...upperPcs.sublist(0, rot),
      ];
      tryAdd(lowerPcs, rotatedUpper, upperLabels[rot], 0.9 - (rot * 0.04));
    }

    if (lowerPcs.length >= 2) {
      final rotatedLower = <int>[...lowerPcs.sublist(1), lowerPcs.first];
      tryAdd(rotatedLower, upperPcs, 'Polychord (lower 1st inv)', 0.8);
    }

    return results;
  }

  static List<int> _stackAscendingKeys(
    List<int> orderedPitchClasses, {
    int maxKeyExclusive = 24,
  }) {
    final keys = <int>[];
    for (final pc in orderedPitchClasses) {
      var candidate = pc % 12;
      while (keys.isNotEmpty && candidate <= keys.last) {
        candidate += 12;
      }
      if (candidate < maxKeyExclusive) {
        keys.add(candidate);
      }
    }
    return keys;
  }

  static List<int> _normalizeKeyboardKeys(List<int> keys) {
    final sorted = List<int>.of(keys)..sort();
    while (sorted.isNotEmpty && sorted.first >= 12) {
      for (var i = 0; i < sorted.length; i++) {
        sorted[i] -= 12;
      }
    }
    return sorted.where((k) => k >= 0 && k < 24).toList(growable: false);
  }

  List<ChordChart> _generatePass({
    required ParsedChord chord,
    required ChordInstrument instrument,
    required InstrumentTuning tuning,
    required int maxResults,
    required Set<String> excludeIds,
    required int referenceFret,
    required bool allowInversionFallback,
    int? requiredBassPitchClass,
  }) {
    final candidates = <ChordChart>[];
    final seenIds = <String>{...excludeIds};
    final allowedPcs = chord.pitchClasses;
    final requiredPcs = chord.requiredPitchClasses;
    final stringCount = tuning.stringCount;
    if (stringCount <= 0) return candidates;
    final explicitBassPc =
        requiredBassPitchClass ??
        (chord.isSlashChord ? chord.bassPitchClass : null);

    final isBassFamily =
        instrument == ChordInstrument.bass ||
        instrument == ChordInstrument.bass5;
    final minSounded = isBassFamily
        ? (requiredPcs.length >= 3 && !allowInversionFallback ? 3 : 2)
        : (requiredPcs.length <= 2 ? 2 : 3);
    final maxInteriorMutes =
        (stringCount <= 4 && !isBassFamily) ? 0 : 1;
    final maxPerWindow = maxResults > 4 ? maxResults : 4;
    final maxLeavesPerWindow = stringCount >= 7 ? 3500 : 12000;

    final maxWindowStart = tuning.maxFret - tuning.maxSpan + 1;
    for (var windowStart = 1; windowStart <= maxWindowStart; windowStart++) {
      final windowEnd = windowStart + tuning.maxSpan - 1;
      final optionsPerString = <List<int>>[];

      for (var s = 0; s < stringCount; s++) {
        final options = <int>[];
        final isShortDrone = s == 0 && tuning.shortStringCapo != null;
        final openMidi = tuning.midiForStringFret(s, 0);
        if (openMidi != null &&
            (windowStart <= 2 || isShortDrone) &&
            allowedPcs.contains(openMidi % 12)) {
          options.add(0);
        }
        for (var fret = windowStart; fret <= windowEnd; fret++) {
          final midi = tuning.midiForStringFret(s, fret);
          if (midi != null && allowedPcs.contains(midi % 12)) {
            options.add(fret);
          }
        }
        options.add(-1);
        optionsPerString.add(options);
      }

      final windowCandidates = <ChordChart>[];
      final current = List<int>.filled(stringCount, -1);
      var checkedLeaves = 0;

      void search(int stringIndex, int soundedCount) {
        if (windowCandidates.length >= maxPerWindow * 3 ||
            checkedLeaves >= maxLeavesPerWindow) {
          return;
        }

        if (stringIndex == stringCount) {
          checkedLeaves++;
          if (soundedCount < minSounded) return;
          final id = ChordChart.buildId(
            instrument,
            current,
            tuningId: tuning.id,
          );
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
          final soundedByMidi = <({int stringIndex, int midi, int pc})>[];
          int? lowestMidi;
          int? lowestPc;
          for (var s = 0; s < stringCount; s++) {
            if (current[s] < 0) continue;
            final midi = tuning.midiForStringFret(s, current[s]);
            if (midi == null) return;
            final pc = midi % 12;
            soundedPcs.add(pc);
            soundedByMidi.add((stringIndex: s, midi: midi, pc: pc));
            if (lowestMidi == null || midi < lowestMidi) {
              lowestMidi = midi;
              lowestPc = pc;
            }
          }

          List<String>? customIntervals;
          String? polychordLowerLabel;
          String? polychordUpperLabel;

          if (chord.isPolychord) {
            final lower = chord.lowerChord!;
            final upper = chord.upperChord!;
            final lowerAllowed = lower.pitchClasses;
            final upperAllowed = upper.pitchClasses;
            soundedByMidi.sort((a, b) => a.midi.compareTo(b.midi));

            // Lowest sounded note must anchor the lower chord.
            if (!allowInversionFallback && lowestPc != lower.bassPitchClass) {
              return;
            }
            if (allowInversionFallback && !lowerAllowed.contains(lowestPc)) {
              return;
            }

            final split = (soundedByMidi.length / 2).floor().clamp(
              1,
              soundedByMidi.length - 1,
            );
            final lowerVoice = soundedByMidi.sublist(0, split);
            final upperVoice = soundedByMidi.sublist(split);

            final lowerHitPcs = lowerVoice
                .where((n) => lowerAllowed.contains(n.pc))
                .map((n) => n.pc)
                .toSet();
            final upperHitPcs = upperVoice
                .where((n) => upperAllowed.contains(n.pc))
                .map((n) => n.pc)
                .toSet();

            final minLowerHits =
                (stringCount >= 5 && !allowInversionFallback) ? 2 : 1;
            final minUpperHits = allowInversionFallback ? 1 : 2;
            if (lowerHitPcs.length < minLowerHits ||
                upperHitPcs.length < minUpperHits) {
              return;
            }
            if (!allowInversionFallback &&
                !upperHitPcs.contains(upper.rootPitchClass)) {
              return;
            }

            final lowerStringIndices = lowerVoice
                .map((n) => n.stringIndex)
                .toSet();
            final lowerNotes = lowerVoice
                .map(
                  (n) => ChordInstrument.midiNoteName(
                    n.midi,
                    preferFlats: lower.preferFlats || chord.preferFlats,
                  ),
                )
                .toList(growable: false);
            final upperNotes = upperVoice
                .map(
                  (n) => ChordInstrument.midiNoteName(
                    n.midi,
                    preferFlats: upper.preferFlats || chord.preferFlats,
                  ),
                )
                .toList(growable: false);
            polychordLowerLabel =
                '${lower.canonicalName}: ${lowerNotes.join(' ')}';
            polychordUpperLabel =
                '${upper.canonicalName}: ${upperNotes.join(' ')}';

            customIntervals = <String>[];
            for (var s = 0; s < stringCount; s++) {
              if (current[s] < 0) continue;
              final midi = tuning.midiForStringFret(s, current[s])!;
              final pc = midi % 12;
              if (lowerStringIndices.contains(s)) {
                final semi = (pc - lower.rootPitchClass + 12) % 12;
                customIntervals.add(
                  'L:${ParsedChord.intervalLabel(semi, chordIntervals: lower.intervals)}',
                );
              } else {
                final semi = (pc - upper.rootPitchClass + 12) % 12;
                customIntervals.add(
                  'U:${ParsedChord.intervalLabel(semi, chordIntervals: upper.intervals)}',
                );
              }
            }
          } else {
            // Bass requirement:
            // - Slash chords or explicit inversion filters: match lowest pitch
            //   OR string-0 on re-entrant tunings.
            // - Non-slash chords: root in bass during strict pass (unless re-entrant).
            if (explicitBassPc != null) {
              final string0Midi = current[0] >= 0
                  ? tuning.midiForStringFret(0, current[0])
                  : null;
              final matchesBass =
                  lowestPc == explicitBassPc ||
                  (tuning.isReentrant &&
                      string0Midi != null &&
                      string0Midi % 12 == explicitBassPc);
              if (!matchesBass) return;
            } else if (!allowInversionFallback &&
                !tuning.isReentrant &&
                lowestPc != chord.rootPitchClass) {
              return;
            }

            // Required tone coverage
            var targetRequiredCount = requiredPcs.length > stringCount
                ? stringCount
                : (isBassFamily && requiredPcs.length > 3
                      ? 3
                      : requiredPcs.length);
            if (allowInversionFallback && targetRequiredCount > 2) {
              targetRequiredCount -= 1;
            }
            final coveredRequired = requiredPcs
                .where(soundedPcs.contains)
                .length;
            if (coveredRequired < targetRequiredCount) return;
          }

          final fingering = assignFingering(
            current,
            maxSpan: tuning.maxSpan,
          );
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
            tuning: tuning,
            frets: fretsCopy,
            fingers: fingering.fingers,
            barres: fingering.barres,
            voicingName: voicing.name,
            voicingType: voicing.type,
            voicingFret: voicing.fret,
            source: ChordChartSource.generated,
            referenceFret: referenceFret,
            customIntervals: customIntervals,
            polychordLowerLabel: polychordLowerLabel,
            polychordUpperLabel: polychordUpperLabel,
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
    List<int> frets, {
    int maxSpan = 4,
  }) {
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
    final allowedDelta = maxSpan > 4 ? maxSpan - 1 : 3;
    if (maxFret - minFret > allowedDelta) return null;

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

    if (chord.isPolychord) {
      return hasOpen
          ? (
              name: 'Open polychord',
              type: ChordVoicingType.polychord,
              fret: null,
            )
          : (
              name: 'Polychord (fret $minFret)',
              type: ChordVoicingType.polychord,
              fret: minFret,
            );
    }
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
