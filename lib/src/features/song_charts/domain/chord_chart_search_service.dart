import 'dart:collection';

import 'package:bandmole/src/features/song_charts/domain/built_in_chord_library.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_generator.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';

class ChordChartSearchResult {
  const ChordChartSearchResult({
    required this.query,
    required this.instrument,
    required this.tuning,
    required this.parsedChord,
    required this.charts,
    this.inversionFilter = ChordInversionFilter.all,
    this.isStarterSet = false,
    this.isInvalidQuery = false,
  });

  final String query;
  final ChordInstrument instrument;
  final InstrumentTuning tuning;
  final ParsedChord? parsedChord;
  final List<ChordChart> charts;
  final ChordInversionFilter inversionFilter;
  final bool isStarterSet;
  final bool isInvalidQuery;
}

class ChordChartSearchService {
  ChordChartSearchService({
    this.builtInLibrary = const BuiltInChordLibrary(),
    this.generator = const ChordChartGenerator(),
    this.maxCacheEntries = 64,
  });

  final BuiltInChordLibrary builtInLibrary;
  final ChordChartGenerator generator;
  final int maxCacheEntries;

  final LinkedHashMap<String, ChordChartSearchResult> _cache =
      LinkedHashMap<String, ChordChartSearchResult>();

  void clearCache() => _cache.clear();

  ChordChartSearchResult search({
    required String query,
    required ChordInstrument instrument,
    InstrumentTuning? tuning,
    ChordInversionFilter inversionFilter = ChordInversionFilter.all,
    int maxResults = 10,
  }) {
    final activeTuning =
        tuning ?? BuiltInInstrumentCatalog.defaultTuningFor(instrument);
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      final cacheKey = 'starter:${activeTuning.cacheSignature}';
      final cached = _cache[cacheKey];
      if (cached != null) return cached;

      final starters = <ChordChart>[];
      for (final name in BuiltInChordLibrary.starterChordNames) {
        final parsed = ParsedChord.tryParse(name);
        if (parsed == null) continue;
        final builtIn = builtInLibrary.lookup(
          parsed,
          instrument,
          tuning: activeTuning,
        );
        if (builtIn.isNotEmpty) {
          starters.add(builtIn.first);
        } else {
          final generated = generator.generate(
            parsed,
            instrument,
            tuning: activeTuning,
            maxResults: 1,
          );
          if (generated.isNotEmpty) {
            starters.add(generated.first);
          }
        }
      }
      final result = ChordChartSearchResult(
        query: '',
        instrument: instrument,
        tuning: activeTuning,
        parsedChord: null,
        charts: List<ChordChart>.unmodifiable(starters),
        isStarterSet: true,
      );
      _putCache(cacheKey, result);
      return result;
    }

    final parsed = ParsedChord.tryParse(trimmed);
    if (parsed == null) {
      return ChordChartSearchResult(
        query: trimmed,
        instrument: instrument,
        tuning: activeTuning,
        parsedChord: null,
        charts: const <ChordChart>[],
        isInvalidQuery: true,
      );
    }

    final effectiveFilter =
        (parsed.isSlashChord ||
            parsed.isPolychord ||
            parsed.bassPitchClassForInversion(inversionFilter) == null)
        ? ChordInversionFilter.all
        : inversionFilter;
    final requiredBassPc = effectiveFilter == ChordInversionFilter.all
        ? null
        : parsed.bassPitchClassForInversion(effectiveFilter);

    final cacheKey =
        '${activeTuning.cacheSignature}:${parsed.canonicalName}:${effectiveFilter.id}:$maxResults';
    final cached = _cache.remove(cacheKey);
    if (cached != null) {
      _cache[cacheKey] = cached;
      return ChordChartSearchResult(
        query: trimmed,
        instrument: cached.instrument,
        tuning: cached.tuning,
        parsedChord: cached.parsedChord,
        charts: cached.charts,
        inversionFilter: cached.inversionFilter,
      );
    }

    final rawBuiltInCharts = builtInLibrary.lookup(
      parsed,
      instrument,
      tuning: activeTuning,
    );
    final builtInCharts = requiredBassPc == null
        ? rawBuiltInCharts
        : rawBuiltInCharts
              .where(
                (chart) => _matchesBassPitchClass(
                  chart,
                  activeTuning,
                  requiredBassPc,
                ),
              )
              .toList(growable: false);
    final excludeIds = builtInCharts.map((chart) => chart.id).toSet();
    final remainingSlots = maxResults > builtInCharts.length
        ? maxResults - builtInCharts.length
        : 0;
    final generatedCharts = remainingSlots > 0
        ? generator.generate(
            parsed,
            instrument,
            tuning: activeTuning,
            maxResults: remainingSlots,
            excludeIds: excludeIds,
            requiredBassPitchClass: requiredBassPc,
          )
        : const <ChordChart>[];

    final merged = <ChordChart>[...builtInCharts, ...generatedCharts]
      ..sort((a, b) {
        final scoreCmp = b.ranking.overallScore.compareTo(
          a.ranking.overallScore,
        );
        if (scoreCmp != 0) return scoreCmp;
        if (a.source != b.source) {
          return a.source == ChordChartSource.builtIn ? -1 : 1;
        }
        return a.baseFret.compareTo(b.baseFret);
      });

    final capped = merged.length > maxResults
        ? merged.sublist(0, maxResults)
        : merged;

    final result = ChordChartSearchResult(
      query: trimmed,
      instrument: instrument,
      tuning: activeTuning,
      parsedChord: parsed,
      charts: List<ChordChart>.unmodifiable(capped),
      inversionFilter: effectiveFilter,
    );
    _putCache(cacheKey, result);
    return result;
  }

  static bool _matchesBassPitchClass(
    ChordChart chart,
    InstrumentTuning tuning,
    int requiredBassPc,
  ) {
    if (chart.lowestPitchClass != null &&
        chart.lowestPitchClass == requiredBassPc) {
      return true;
    }
    if (!chart.isKeyboard && tuning.isReentrant && chart.frets.isNotEmpty) {
      final firstFret = chart.frets.first;
      if (firstFret >= 0) {
        final midi = tuning.midiForStringFret(0, firstFret);
        if (midi != null && midi % 12 == requiredBassPc) return true;
      }
    }
    return false;
  }

  void _putCache(String key, ChordChartSearchResult value) {
    if (maxCacheEntries <= 0) return;
    _cache[key] = value;
    while (_cache.length > maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
  }
}
