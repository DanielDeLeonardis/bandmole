import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum SongChartsError { loadFavoritesFailed, saveFavoriteFailed }

class SongChartsState {
  const SongChartsState({
    required this.instrument,
    required this.query,
    required this.aspect,
    required this.searchResult,
    required this.favorites,
    this.showFavoritesOnly = false,
    this.showAllInstrumentsFavorites = false,
    this.leftHanded = false,
    this.isLoadingFavorites = false,
    this.error,
  });

  final ChordInstrument instrument;
  final String query;
  final ChordSearchAspect aspect;
  final ChordChartSearchResult searchResult;
  final List<ChordChart> favorites;
  final bool showFavoritesOnly;
  final bool showAllInstrumentsFavorites;
  final bool leftHanded;
  final bool isLoadingFavorites;
  final SongChartsError? error;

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
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return favorites;
    return favorites
        .where(
          (chart) =>
              chart.chordName.toLowerCase().contains(trimmed) ||
              chart.normalizedChordName.contains(trimmed) ||
              chart.instrument.id.contains(trimmed),
        )
        .toList(growable: false);
  }

  ChordChart? favoriteForChord(String chordName, ChordInstrument target) {
    final normalized = chordName.trim().toLowerCase();
    for (final chart in favorites) {
      if (chart.instrument == target &&
          (chart.chordName.toLowerCase() == normalized ||
              chart.normalizedChordName == normalized)) {
        return chart;
      }
    }
    return null;
  }

  SongChartsState copyWith({
    ChordInstrument? instrument,
    String? query,
    ChordSearchAspect? aspect,
    ChordChartSearchResult? searchResult,
    List<ChordChart>? favorites,
    bool? showFavoritesOnly,
    bool? showAllInstrumentsFavorites,
    bool? leftHanded,
    bool? isLoadingFavorites,
    SongChartsError? error,
    bool clearError = false,
  }) {
    return SongChartsState(
      instrument: instrument ?? this.instrument,
      query: query ?? this.query,
      aspect: aspect ?? this.aspect,
      searchResult: searchResult ?? this.searchResult,
      favorites: favorites ?? this.favorites,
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
  static const leftHandedPrefKey = 'song_charts_left_handed';

  ChordChartSearchService get _searchService =>
      ref.read(chordChartSearchServiceProvider);

  ChordChartFavoritesRepository get _repository =>
      ref.read(chordChartFavoritesRepositoryProvider);

  @override
  SongChartsState build() {
    final initialResult = _searchService.search(
      query: '',
      instrument: ChordInstrument.guitar,
    );
    return SongChartsState(
      instrument: ChordInstrument.guitar,
      query: '',
      aspect: ChordSearchAspect.all,
      searchResult: initialResult,
      favorites: const <ChordChart>[],
    );
  }

  Future<void> initialize({ChordChartFavoritesRepository? repository}) async {
    var targetInstrument = state.instrument;
    var leftHanded = state.leftHanded;
    try {
      final settings = ref.read(appSettingsRepositoryProvider);
      final savedInstrument = await settings.getString(instrumentPrefKey);
      if (savedInstrument != null) {
        targetInstrument = ChordInstrument.fromId(savedInstrument);
      }
      leftHanded = (await settings.getBool(leftHandedPrefKey)) ?? false;
    } catch (_) {
      // Keep defaults if preferences are unavailable
    }
    if (!ref.mounted) return;

    final result = _searchService.search(
      query: state.query,
      instrument: targetInstrument,
    );
    state = state.copyWith(
      instrument: targetInstrument,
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
    ChordChartFavoritesRepository? repository,
  }) async {
    final result = _searchService.search(
      query: state.query,
      instrument: instrument,
    );
    state = state.copyWith(
      instrument: instrument,
      searchResult: result,
      clearError: true,
    );
    try {
      await ref
          .read(appSettingsRepositoryProvider)
          .setString(instrumentPrefKey, instrument.id);
    } catch (_) {
      // Non-fatal preference persistence error
    }
    if (!ref.mounted) return;
    await loadFavorites(repository: repository);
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
    );
    state = state.copyWith(query: query, searchResult: result);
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
    final result = _searchService.search(
      query: chart.chordName,
      instrument: chart.instrument,
    );
    state = state.copyWith(
      instrument: chart.instrument,
      query: chart.chordName,
      searchResult: result,
      showFavoritesOnly: false,
      showAllInstrumentsFavorites: false,
    );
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
