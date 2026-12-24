import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:flutter/foundation.dart';

/// Musical style categories for the Guitar Licks library.
enum LickStyle {
  rock('rock'),
  blues('blues'),
  jazz('jazz'),
  country('country'),
  funk('funk'),
  acousticFolk('acoustic_folk'),
  metalHardRock('metal_hard_rock');

  const LickStyle(this.id);

  final String id;

  static LickStyle fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    return LickStyle.rock;
  }
}

/// Technical difficulty level of a guitar lick.
enum LickDifficulty {
  beginner('beginner'),
  intermediate('intermediate'),
  advanced('advanced');

  const LickDifficulty(this.id);

  final String id;

  static LickDifficulty fromId(String? id) {
    for (final value in values) {
      if (value.id == id) return value;
    }
    return LickDifficulty.intermediate;
  }
}

/// A single fretted note (or dyad element) in a guitar lick TAB timeline.
@immutable
class LickTabEvent {
  const LickTabEvent({
    required this.step,
    required this.stringIndex,
    required this.fret,
    this.technique,
  });

  /// Horizontal timeline slot (`0, 1, 2, ...`). Events with the same [step]
  /// sound simultaneously (double-stops / chord stabs).
  final int step;

  /// String index from lowest to highest (`0` = low E, `5` = high e).
  final int stringIndex;

  /// Fret number (`0`..`22`).
  final int fret;

  /// Optional technique marker: `h`, `p`, `b`, `r`, `/`, `\`, `~`.
  final String? technique;

  /// Whitelist of supported guitar TAB technique markers.
  static const Set<String> allowedTechniques = <String>{
    'h',
    'p',
    'b',
    'r',
    '/',
    r'\',
    '~',
  };

  /// Returns whether [technique] is `null`, empty, or an allowed marker.
  static bool isValidTechnique(String? technique) {
    if (technique == null || technique.isEmpty) return true;
    return allowedTechniques.contains(technique);
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'step': step,
    'string': stringIndex,
    'fret': fret,
    if (technique != null && technique!.isNotEmpty) 'tech': technique,
  };

  factory LickTabEvent.fromJson(Map<String, Object?> json) => LickTabEvent(
    step: (json['step'] as num).toInt(),
    stringIndex: (json['string'] as num).toInt().clamp(0, 5),
    fret: (json['fret'] as num).toInt().clamp(0, 24),
    technique: json['tech'] as String?,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LickTabEvent &&
          other.step == step &&
          other.stringIndex == stringIndex &&
          other.fret == fret &&
          other.technique == technique;

  @override
  int get hashCode => Object.hash(step, stringIndex, fret, technique);
}

/// A playable, transposable guitar lick with structured TAB events.
@immutable
class GuitarLick {
  const GuitarLick({
    required this.id,
    required this.title,
    required this.style,
    required this.difficulty,
    required this.defaultKey,
    required this.tempoBpm,
    required this.scaleId,
    required this.chordContext,
    required this.description,
    required this.events,
    this.isCustom = false,
  });

  final String id;
  final String title;
  final LickStyle style;
  final LickDifficulty difficulty;
  final String defaultKey;
  final int tempoBpm;
  final String scaleId;
  final String chordContext;
  final String description;
  final List<LickTabEvent> events;
  final bool isCustom;

  GuitarLick copyWith({
    String? id,
    String? title,
    LickStyle? style,
    LickDifficulty? difficulty,
    String? defaultKey,
    int? tempoBpm,
    String? scaleId,
    String? chordContext,
    String? description,
    List<LickTabEvent>? events,
    bool? isCustom,
  }) {
    return GuitarLick(
      id: id ?? this.id,
      title: title ?? this.title,
      style: style ?? this.style,
      difficulty: difficulty ?? this.difficulty,
      defaultKey: defaultKey ?? this.defaultKey,
      tempoBpm: tempoBpm ?? this.tempoBpm,
      scaleId: scaleId ?? this.scaleId,
      chordContext: chordContext ?? this.chordContext,
      description: description ?? this.description,
      events: events ?? this.events,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  /// Returns the key label after shifting by [transposeSemitones].
  String transposedKey(int transposeSemitones) {
    if (transposeSemitones % 12 == 0) return defaultKey;
    return SongFormatter.transposeChord(defaultKey, transposeSemitones);
  }

  /// Returns the chord context with chord tokens shifted by [transposeSemitones].
  ///
  /// Uses [ParsedChord.tryParse] + [SongFormatter.transposeChord] per token so
  /// sharp-ending chords (`F#`, `C#`, `D/F#`), `6/9`, `6add9`, altered chords,
  /// and polychords (`D|C`) transpose accurately without `\b` regex glitches.
  String transposedChordContext(int transposeSemitones) {
    if (transposeSemitones % 12 == 0) return chordContext;
    return chordContext.replaceAllMapped(
      RegExp(r'[^\s,\u2013\u2014\(\)\[\]]+'),
      (match) {
        final token = match.group(0)!;
        if (token == '-') return token;
        if (ParsedChord.tryParse(token) != null) {
          return SongFormatter.transposeChord(token, transposeSemitones);
        }
        if (token.contains('-')) {
          final parts = token.split('-');
          final transposedParts = parts
              .map(
                (part) => ParsedChord.tryParse(part) != null
                    ? SongFormatter.transposeChord(part, transposeSemitones)
                    : part,
              )
              .toList(growable: false);
          return transposedParts.join('-');
        }
        return token;
      },
    );
  }

  /// Computes a playable neck fret offset for [transposeSemitones] so shifted
  /// frets never go negative or run off the fretboard (`0..20`).
  int effectiveFretShift(int transposeSemitones) {
    final normalized = transposeSemitones.clamp(-6, 6);
    if (normalized == 0 || events.isEmpty) return 0;

    var minFret = 99;
    var maxFret = 0;
    for (final e in events) {
      if (e.fret < minFret) minFret = e.fret;
      if (e.fret > maxFret) maxFret = e.fret;
    }

    var shift = normalized;
    if (minFret + shift < 0) {
      shift += 12;
    } else if (maxFret + shift > 20 && minFret + shift - 12 >= 0) {
      shift -= 12;
    }
    return shift;
  }

  /// Renders the lick as clean 6-string ASCII guitar TAB shifted by
  /// [transposeSemitones].
  String renderAsciiTab({int transposeSemitones = 0}) {
    const stringLabels = <String>['e', 'B', 'G', 'D', 'A', 'E'];
    if (events.isEmpty) {
      return stringLabels.map((s) => '$s|----|').join('\n');
    }

    final shift = effectiveFretShift(transposeSemitones);

    // Group events by step.
    final byStep = <int, Map<int, String>>{};
    for (final e in events) {
      final shiftedFret = (e.fret + shift).clamp(0, 22);
      final tech = LickTabEvent.isValidTechnique(e.technique)
          ? (e.technique ?? '')
          : '';
      byStep.putIfAbsent(e.step, () => <int, String>{})[e.stringIndex] =
          '$shiftedFret$tech';
    }

    final buffers = List<StringBuffer>.generate(
      6,
      (row) => StringBuffer('${stringLabels[row]}|-'),
    );

    final sortedSteps = byStep.keys.toList()..sort();
    for (final step in sortedSteps) {
      final stepMap = byStep[step]!;
      var colWidth = 1;
      for (final token in stepMap.values) {
        if (token.length > colWidth) colWidth = token.length;
      }
      for (var row = 0; row < 6; row++) {
        final stringIdx = 5 - row; // row 0 = high e (string 5), row 5 = low E (string 0)
        final token = stepMap[stringIdx] ?? '';
        final padded = token.padRight(colWidth, '-');
        buffers[row].write('$padded-');
      }
    }

    for (var row = 0; row < 6; row++) {
      buffers[row].write('|');
    }

    return buffers.map((b) => b.toString()).join('\n');
  }

  /// Renders a ready-to-paste ChordPro `{start_of_tab}` block with header comment.
  String toChordProTabBlock({int transposeSemitones = 0}) {
    final activeKey = transposedKey(transposeSemitones);
    final tab = renderAsciiTab(transposeSemitones: transposeSemitones);
    return '{comment: $title ($activeKey, $tempoBpm BPM)}\n'
        '{start_of_tab}\n'
        '$tab\n'
        '{end_of_tab}';
  }

  /// Compact editable notation (`string:fret[tech]`, e.g. `1:5 1:8h 2:5 2:7b`)
  /// using musician string numbering (`6` = low E .. `1` = high e), grouping
  /// simultaneous notes with `+` (`3:5+2:5`).
  String toCompactNotation() {
    if (events.isEmpty) return '';
    final byStep = <int, List<LickTabEvent>>{};
    for (final e in events) {
      byStep.putIfAbsent(e.step, () => <LickTabEvent>[]).add(e);
    }
    final steps = byStep.keys.toList()..sort();
    final tokens = <String>[];
    for (final step in steps) {
      final group = byStep[step]!;
      tokens.add(
        group
            .map((e) {
              final humanString = 6 - e.stringIndex; // 6=low E .. 1=high e
              return '$humanString:${e.fret}${e.technique ?? ''}';
            })
            .join('+'),
      );
    }
    return tokens.join(' ');
  }

  /// Parses compact notation (`6:0 5:2h 4:2 3:0+2:0`) into [LickTabEvent]s.
  /// Returns `null` if input has no valid tokens or contains malformed syntax.
  static List<LickTabEvent>? parseCompactNotation(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;
    final tokenPattern = RegExp(r'^([1-6]):(\d{1,2})([hpbr/\\~]?)$');
    final groups = trimmed.split(RegExp(r'\s+'));
    final parsed = <LickTabEvent>[];
    for (var step = 0; step < groups.length; step++) {
      final subTokens = groups[step].split('+');
      for (final sub in subTokens) {
        final match = tokenPattern.firstMatch(sub);
        if (match == null) return null;
        final humanString = int.parse(match.group(1)!);
        final fret = int.parse(match.group(2)!);
        if (fret < 0 || fret > 24) return null;
        final tech = match.group(3)!;
        parsed.add(
          LickTabEvent(
            step: step,
            stringIndex: 6 - humanString,
            fret: fret,
            technique: tech.isEmpty ? null : tech,
          ),
        );
      }
    }
    return parsed.isEmpty ? null : List<LickTabEvent>.unmodifiable(parsed);
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'style': style.id,
    'difficulty': difficulty.id,
    'defaultKey': defaultKey,
    'tempoBpm': tempoBpm,
    'scaleId': scaleId,
    'chordContext': chordContext,
    'description': description,
    'events': events.map((e) => e.toJson()).toList(growable: false),
    'isCustom': isCustom,
  };

  factory GuitarLick.fromJson(Map<String, Object?> json) {
    final rawEvents = (json['events'] as List<Object?>?) ?? const <Object?>[];
    return GuitarLick(
      id: json['id']! as String,
      title: json['title']! as String,
      style: LickStyle.fromId(json['style'] as String?),
      difficulty: LickDifficulty.fromId(json['difficulty'] as String?),
      defaultKey: (json['defaultKey'] as String?) ?? 'A',
      tempoBpm: (json['tempoBpm'] as num?)?.toInt() ?? 100,
      scaleId: (json['scaleId'] as String?) ?? 'minor_pentatonic',
      chordContext: (json['chordContext'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      events: rawEvents
          .map((e) => LickTabEvent.fromJson((e! as Map).cast<String, Object?>()))
          .toList(growable: false),
      isCustom: (json['isCustom'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GuitarLick &&
          other.id == id &&
          other.title == title &&
          other.style == style &&
          other.difficulty == difficulty &&
          other.defaultKey == defaultKey &&
          other.tempoBpm == tempoBpm &&
          other.scaleId == scaleId &&
          other.chordContext == chordContext &&
          other.description == description &&
          other.isCustom == isCustom &&
          listEquals(other.events, events);

  @override
  int get hashCode => Object.hash(
    id,
    title,
    style,
    difficulty,
    defaultKey,
    tempoBpm,
    scaleId,
    chordContext,
    description,
    isCustom,
    Object.hashAll(events),
  );
}

/// Platform-neutral persistence contract for built-in/custom guitar licks and
/// favorite lick IDs.
abstract interface class GuitarLickRepository {
  Future<List<GuitarLick>> loadLicks({bool customOnly = false});
  Future<void> saveCustomLick(GuitarLick lick);
  Future<void> deleteCustomLick(String lickId);
  Future<Set<String>> loadFavoriteLickIds();
  Future<void> toggleFavoriteLick(String lickId);
}
