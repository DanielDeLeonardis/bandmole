import 'dart:convert';

import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_name_formatter.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/instrument_tuning_repository_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum SongChartsError { loadFavoritesFailed, saveFavoriteFailed }

class SongChartsState {
  const SongChartsState({
    required this.instrument,
    required this.activeTuning,
    required this.query,
    required this.aspect,
    this.inversionFilter = ChordInversionFilter.all,
    required this.searchResult,
    required this.favorites,
    this.customTunings = const <InstrumentTuning>[],
    this.selectedTuningIds = const <String, String>{},
    this.showFavoritesOnly = false,
    this.showAllInstrumentsFavorites = false,
    this.leftHanded = false,
    this.isLoadingFavorites = false,
    this.error,
  });

  final ChordInstrument instrument;
  final InstrumentTuning activeTuning;
  final String query;
  final ChordSearchAspect aspect;
  final ChordInversionFilter inversionFilter;
  final ChordChartSearchResult searchResult;
  final List<ChordChart> favorites;
  final List<InstrumentTuning> customTunings;
  final Map<String, String> selectedTuningIds;
  final bool showFavoritesOnly;
  final bool showAllInstrumentsFavorites;
  final bool leftHanded;
  final bool isLoadingFavorites;
  final SongChartsError? error;

  List<InstrumentTuning> availableTuningsFor(ChordInstrument target) {
    return <InstrumentTuning>[
      ...BuiltInInstrumentCatalog.builtInTuningsFor(target),
      ...customTunings.where((t) => t.instrumentId == target.id),
    ];
  }

  List<InstrumentTuning> get availableTunings =>
      availableTuningsFor(instrument);

  bool isFavorite(ChordChart chart) {
    return favorites.any(
      (item) =>
          item.instrument == chart.instrument &&
          item.normalizedChordName == chart.normalizedChordName &&
          item.id == chart.id,
    );
  }

  List<ChordChart> get visibleCharts {
    if (!showFavoritesOnly) return searchResult.charts;
    final trimmed = query.trim();
    if (trimmed.isEmpty) return favorites;
    final lower = trimmed.toLowerCase();
    final parsedKey = ParsedChord.tryParse(trimmed)?.normalizedKey;
    return favorites
        .where((chart) {
          if (chart.chordName.toLowerCase().contains(lower) ||
              chart.normalizedChordName.contains(lower) ||
              chart.instrument.id.contains(lower)) {
            return true;
          }
          if (parsedKey != null && chart.normalizedChordName == parsedKey) {
            return true;
          }
          final fullName = ChordNameFormatter.fullNameForSymbol(
            chart.chordName,
          ).toLowerCase();
          return fullName.isNotEmpty && fullName.contains(lower);
        })
        .toList(growable: false);
  }

  ChordChart? favoriteForChord(
    String chordName,
    ChordInstrument target, {
    String? tuningId,
  }) {
    final trimmed = chordName.trim();
    final rawLower = trimmed.toLowerCase();
    final normalizedKey = ParsedChord.normalizeChordKey(trimmed);
    ChordChart? fallback;
    for (final chart in favorites) {
      if (chart.instrument == target &&
          (chart.chordName.toLowerCase() == rawLower ||
              chart.normalizedChordName == rawLower ||
              chart.normalizedChordName == normalizedKey)) {
        if (tuningId == null || chart.tuningId == tuningId) {
          return chart;
        }
        fallback ??= chart;
      }
    }
    return fallback;
  }

  SongChartsState copyWith({
    ChordInstrument? instrument,
    InstrumentTuning? activeTuning,
    String? query,
    ChordSearchAspect? aspect,
    ChordInversionFilter? inversionFilter,
    ChordChartSearchResult? searchResult,
    List<ChordChart>? favorites,
    List<InstrumentTuning>? customTunings,
    Map<String, String>? selectedTuningIds,
    bool? showFavoritesOnly,
    bool? showAllInstrumentsFavorites,
    bool? leftHanded,
    bool? isLoadingFavorites,
    SongChartsError? error,
    bool clearError = false,
  }) {
    return SongChartsState(
      instrument: instrument ?? this.instrument,
      activeTuning: activeTuning ?? this.activeTuning,
      query: query ?? this.query,
      aspect: aspect ?? this.aspect,
      inversionFilter: inversionFilter ?? this.inversionFilter,
      searchResult: searchResult ?? this.searchResult,
      favorites: favorites ?? this.favorites,
      customTunings: customTunings ?? this.customTunings,
      selectedTuningIds: selectedTuningIds ?? this.selectedTuningIds,
      showFavoritesOnly: showFavoritesOnly ?? this.showFavoritesOnly,
      showAllInstrumentsFavorites:
          showAllInstrumentsFavorites ?? this.showAllInstrumentsFavorites,
      leftHanded: leftHanded ?? this.leftHanded,
      isLoadingFavorites: isLoadingFavorites ?? this.isLoadingFavorites,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final chordChartSearchServiceProvider = Provider<ChordChartSearchService>(
  (ref) => ChordChartSearchService(),
);

final songChartsControllerProvider =
    NotifierProvider<SongChartsController, SongChartsState>(
      SongChartsController.new,
    );

class SongChartsController extends Notifier<SongChartsState> {
  static const instrumentPrefKey = 'song_charts_selected_instrument';
  static const selectedTuningsPrefKey = 'song_charts_selected_tunings';
  static const leftHandedPrefKey = 'song_charts_left_handed';

  ChordChartSearchService get _searchService =>
      ref.read(chordChartSearchServiceProvider);

  ChordChartFavoritesRepository get _repository =>
      ref.read(chordChartFavoritesRepositoryProvider);

  InstrumentTuningRepository get _tuningRepository =>
      ref.read(instrumentTuningRepositoryProvider);

  @override
  SongChartsState build() {
    final defaultTuning = BuiltInInstrumentCatalog.defaultTuningFor(
      ChordInstrument.guitar,
    );
    final initialResult = _searchService.search(
      query: '',
      instrument: ChordInstrument.guitar,
      tuning: defaultTuning,
    );
    return SongChartsState(
      instrument: ChordInstrument.guitar,
      activeTuning: defaultTuning,
      query: '',
      aspect: ChordSearchAspect.all,
      searchResult: initialResult,
      favorites: const <ChordChart>[],
    );
  }

  Future<void> initialize({
    ChordChartFavoritesRepository? repository,
    InstrumentTuningRepository? tuningRepository,
  }) async {
    var targetInstrument = state.instrument;
    var leftHanded = state.leftHanded;
    var savedTuningIds = Map<String, String>.from(state.selectedTuningIds);
    var customTunings = state.customTunings;

    try {
      final settings = ref.read(appSettingsRepositoryProvider);
      final savedInstrument = await settings.getString(instrumentPrefKey);
      if (savedInstrument != null) {
        final parsed = ChordInstrument.tryFromId(savedInstrument);
        if (parsed != null) {
          targetInstrument = parsed;
        }
      }
      final rawTuningsMap = await settings.getString(selectedTuningsPrefKey);
      if (rawTuningsMap != null && rawTuningsMap.trim().isNotEmpty) {
        final decoded = jsonDecode(rawTuningsMap);
        if (decoded is Map<Object?, Object?>) {
          savedTuningIds = <String, String>{
            for (final entry in decoded.entries)
              if (entry.key is String && entry.value is String)
                entry.key! as String: entry.value! as String,
          };
        }
      }
      leftHanded = (await settings.getBool(leftHandedPrefKey)) ?? false;
    } catch (_) {
      // Keep defaults if preferences are unavailable
    }

    try {
      final tRepo = tuningRepository ?? _tuningRepository;
      customTunings = await tRepo.loadCustomTunings();
    } catch (_) {
      // Non-fatal custom tuning load failure
    }
    if (!ref.mounted) return;

    final resolvedTuning = BuiltInInstrumentCatalog.findTuning(
      targetInstrument,
      savedTuningIds[targetInstrument.id],
      customTunings: customTunings,
    );

    final result = _searchService.search(
      query: state.query,
      instrument: targetInstrument,
      tuning: resolvedTuning,
      inversionFilter: state.inversionFilter,
    );
    state = state.copyWith(
      instrument: targetInstrument,
      activeTuning: resolvedTuning,
      inversionFilter: result.inversionFilter,
      customTunings: List<InstrumentTuning>.unmodifiable(customTunings),
      selectedTuningIds: Map<String, String>.unmodifiable(savedTuningIds),
      leftHanded: leftHanded,
      searchResult: result,
    );
    await loadFavorites(repository: repository);
  }

  Future<void> loadFavorites({
    ChordChartFavoritesRepository? repository,
  }) async {
    final repo = repository ?? _repository;
    final requestedInstrument = state.showAllInstrumentsFavorites
        ? null
        : state.instrument;
    state = state.copyWith(isLoadingFavorites: true, clearError: true);
    try {
      final loaded = await repo.loadFavorites(instrument: requestedInstrument);
      if (!ref.mounted) return;
      if (requestedInstrument != null &&
          !state.showAllInstrumentsFavorites &&
          state.instrument != requestedInstrument) {
        return;
      }
      state = state.copyWith(favorites: loaded, isLoadingFavorites: false);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingFavorites: false,
        error: SongChartsError.loadFavoritesFailed,
      );
    }
  }

  Future<void> setInstrument(
    ChordInstrument instrument, {
    InstrumentTuning? tuning,
    ChordChartFavoritesRepository? repository,
  }) async {
    final resolvedTuning =
        tuning ??
        BuiltInInstrumentCatalog.findTuning(
          instrument,
          state.selectedTuningIds[instrument.id],
          customTunings: state.customTunings,
        );
    final updatedMap = <String, String>{
      ...state.selectedTuningIds,
      instrument.id: resolvedTuning.id,
    };
    final result = _searchService.search(
      query: state.query,
      instrument: instrument,
      tuning: resolvedTuning,
      inversionFilter: state.inversionFilter,
    );
    state = state.copyWith(
      instrument: instrument,
      activeTuning: resolvedTuning,
      inversionFilter: result.inversionFilter,
      selectedTuningIds: Map<String, String>.unmodifiable(updatedMap),
      searchResult: result,
      clearError: true,
    );
    try {
      final settings = ref.read(appSettingsRepositoryProvider);
      await settings.setString(instrumentPrefKey, instrument.id);
      if (tuning != null) {
        await settings.setString(
          selectedTuningsPrefKey,
          jsonEncode(updatedMap),
        );
      }
    } catch (_) {
      // Non-fatal preference persistence error
    }
    if (!ref.mounted) return;
    await loadFavorites(repository: repository);
  }

  Future<void> setTuning(InstrumentTuning tuning) async {
    final updatedMap = <String, String>{
      ...state.selectedTuningIds,
      state.instrument.id: tuning.id,
    };
    final result = _searchService.search(
      query: state.query,
      instrument: state.instrument,
      tuning: tuning,
      inversionFilter: state.inversionFilter,
    );
    state = state.copyWith(
      activeTuning: tuning,
      inversionFilter: result.inversionFilter,
      selectedTuningIds: Map<String, String>.unmodifiable(updatedMap),
      searchResult: result,
      clearError: true,
    );
    try {
      await ref
          .read(appSettingsRepositoryProvider)
          .setString(selectedTuningsPrefKey, jsonEncode(updatedMap));
    } catch (_) {
      // Non-fatal preference persistence error
    }
  }

  Future<void> saveCustomTuning(
    InstrumentTuning tuning, {
    InstrumentTuningRepository? tuningRepository,
    bool selectAfterSave = true,
  }) async {
    final repo = tuningRepository ?? _tuningRepository;
    final normalized = tuning.copyWith(
      isCustom: true,
      isDefault: false,
      isReentrant: InstrumentTuning.detectReentrant(tuning.openStringMidi),
    );
    await repo.saveCustomTuning(normalized);
    final loaded = await repo.loadCustomTunings();
    if (!ref.mounted) return;

    var nextActive = state.activeTuning;
    var nextSelectedMap = Map<String, String>.from(state.selectedTuningIds);
    if (selectAfterSave && normalized.instrumentId == state.instrument.id) {
      nextActive = normalized;
      nextSelectedMap[state.instrument.id] = normalized.id;
    } else if (state.activeTuning.id == normalized.id) {
      nextActive = normalized;
    }

    final result = _searchService.search(
      query: state.query,
      instrument: state.instrument,
      tuning: nextActive,
      inversionFilter: state.inversionFilter,
    );
    state = state.copyWith(
      customTunings: List<InstrumentTuning>.unmodifiable(loaded),
      activeTuning: nextActive,
      inversionFilter: result.inversionFilter,
      selectedTuningIds: Map<String, String>.unmodifiable(nextSelectedMap),
      searchResult: result,
    );
    try {
      await ref
          .read(appSettingsRepositoryProvider)
          .setString(selectedTuningsPrefKey, jsonEncode(nextSelectedMap));
    } catch (_) {
      // Non-fatal preference persistence error
    }
  }

  Future<void> deleteCustomTuning(
    String tuningId, {
    InstrumentTuningRepository? tuningRepository,
  }) async {
    final repo = tuningRepository ?? _tuningRepository;
    await repo.deleteCustomTuning(tuningId);
    final loaded = await repo.loadCustomTunings();
    if (!ref.mounted) return;

    final nextSelectedMap = Map<String, String>.from(state.selectedTuningIds)
      ..removeWhere((_, value) => value == tuningId);
    final nextActive = state.activeTuning.id == tuningId
        ? BuiltInInstrumentCatalog.defaultTuningFor(state.instrument)
        : state.activeTuning;
    final result = _searchService.search(
      query: state.query,
      instrument: state.instrument,
      tuning: nextActive,
      inversionFilter: state.inversionFilter,
    );
    state = state.copyWith(
      customTunings: List<InstrumentTuning>.unmodifiable(loaded),
      activeTuning: nextActive,
      inversionFilter: result.inversionFilter,
      selectedTuningIds: Map<String, String>.unmodifiable(nextSelectedMap),
      searchResult: result,
    );
    try {
      await ref
          .read(appSettingsRepositoryProvider)
          .setString(selectedTuningsPrefKey, jsonEncode(nextSelectedMap));
    } catch (_) {
      // Non-fatal preference persistence error
    }
  }

  Future<void> setLeftHanded(bool leftHanded) async {
    state = state.copyWith(leftHanded: leftHanded);
    try {
      await ref
          .read(appSettingsRepositoryProvider)
          .setBool(leftHandedPrefKey, leftHanded);
    } catch (_) {
      // Non-fatal preference persistence error
    }
  }

  void setQuery(String query) {
    final result = _searchService.search(
      query: query,
      instrument: state.instrument,
      tuning: state.activeTuning,
    );
    state = state.copyWith(
      query: query,
      inversionFilter: ChordInversionFilter.all,
      searchResult: result,
    );
  }

  void setInversionFilter(ChordInversionFilter filter) {
    final result = _searchService.search(
      query: state.query,
      instrument: state.instrument,
      tuning: state.activeTuning,
      inversionFilter: filter,
    );
    state = state.copyWith(
      inversionFilter: result.inversionFilter,
      searchResult: result,
    );
  }

  void setAspect(ChordSearchAspect aspect) {
    state = state.copyWith(aspect: aspect);
  }

  Future<void> setShowFavoritesOnly(
    bool showFavoritesOnly, {
    ChordChartFavoritesRepository? repository,
  }) async {
    state = state.copyWith(showFavoritesOnly: showFavoritesOnly);
    if (!showFavoritesOnly && state.showAllInstrumentsFavorites) {
      state = state.copyWith(showAllInstrumentsFavorites: false);
      await loadFavorites(repository: repository);
    }
  }

  Future<void> setShowAllInstrumentsFavorites(
    bool showAll, {
    ChordChartFavoritesRepository? repository,
  }) async {
    state = state.copyWith(
      showAllInstrumentsFavorites: showAll,
      showFavoritesOnly: showAll ? true : state.showFavoritesOnly,
    );
    await loadFavorites(repository: repository);
  }

  Future<void> inspectFavoriteVoicings(
    ChordChart chart, {
    ChordChartFavoritesRepository? repository,
  }) async {
    final targetTuning = BuiltInInstrumentCatalog.findTuning(
      chart.instrument,
      chart.tuningId,
      customTunings: state.customTunings,
    );
    final result = _searchService.search(
      query: chart.chordName,
      instrument: chart.instrument,
      tuning: targetTuning,
    );
    final updatedSelectedTunings = Map<String, String>.from(
      state.selectedTuningIds,
    )..[chart.instrument.id] = targetTuning.id;
    state = state.copyWith(
      instrument: chart.instrument,
      activeTuning: targetTuning,
      selectedTuningIds: updatedSelectedTunings,
      query: chart.chordName,
      inversionFilter: ChordInversionFilter.all,
      searchResult: result,
      showFavoritesOnly: false,
      showAllInstrumentsFavorites: false,
    );
    try {
      final settings = ref.read(appSettingsRepositoryProvider);
      await settings.setString(instrumentPrefKey, chart.instrument.id);
      await settings.setString(
        selectedTuningsPrefKey,
        jsonEncode(updatedSelectedTunings),
      );
    } catch (_) {}
    await loadFavorites(repository: repository);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  Future<void> toggleFavorite(
    ChordChart chart, {
    ChordChartFavoritesRepository? repository,
  }) async {
    final repo = repository ?? _repository;
    try {
      if (state.isFavorite(chart)) {
        await repo.removeFavorite(
          instrument: chart.instrument,
          normalizedChordName: chart.normalizedChordName,
          chartId: chart.id,
        );
      } else {
        await repo.saveFavorite(chart);
      }
      if (!ref.mounted) return;
      final loaded = await repo.loadFavorites(
        instrument: state.showAllInstrumentsFavorites ? null : state.instrument,
      );
      if (!ref.mounted) return;
      state = state.copyWith(favorites: loaded, clearError: true);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(error: SongChartsError.saveFavoriteFailed);
    }
  }
}
