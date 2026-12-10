import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/features/metadata/domain/chordpro_metadata_merger.dart';
import 'package:bandmole/src/features/metadata/domain/filename_metadata_parser.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_service.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';
import 'package:flutter/foundation.dart';

typedef IgnoredTokensLoader = Future<List<String>> Function();

class MetadataReviewController extends ChangeNotifier {
  MetadataReviewController({
    required String chordProText,
    required MetadataLookupService lookupService,
    String? filePath,
    IgnoredTokensLoader? loadIgnoredTokens,
  }) : this._(
         chordProText,
         lookupService,
         filePath,
         loadIgnoredTokens,
       );

  MetadataReviewController._(
    this.chordProText,
    this._lookupService,
    this.filePath,
    this._loadIgnoredTokens,
  ) : existingMetadata = ChordProMetadataMerger.extract(chordProText) {
    for (final field in MetadataField.values) {
      _fieldInputs[field] = '';
    }
  }

  final String chordProText;
  final String? filePath;
  final SongMetadata existingMetadata;
  final MetadataLookupService _lookupService;
  final IgnoredTokensLoader? _loadIgnoredTokens;

  final Map<MetadataField, String> _fieldInputs = <MetadataField, String>{};
  final Set<MetadataField> _selectedFields = <MetadataField>{};

  List<String> _ignoredFilenameTokens =
      BandMoleDatabase.defaultIgnoredFilenameTokens;
  MetadataLookupResult? _lookupResult;
  int? _selectedCandidateIndex;
  bool _searching = false;
  bool _enrichingCredits = false;
  bool _usedMusicBrainz = false;
  int _lookupGeneration = 0;
  int _enrichmentGeneration = 0;
  int _fieldSyncVersion = 0;
  bool _disposed = false;

  MetadataLookupResult? get lookupResult => _lookupResult;
  int? get selectedCandidateIndex => _selectedCandidateIndex;
  bool get searching => _searching;
  bool get enrichingCredits => _enrichingCredits;
  bool get usedMusicBrainz => _usedMusicBrainz;
  int get fieldSyncVersion => _fieldSyncVersion;
  Set<MetadataField> get selectedFields =>
      Set<MetadataField>.unmodifiable(_selectedFields);
  List<String> get ignoredFilenameTokens => _ignoredFilenameTokens;

  String fieldInput(MetadataField field) => _fieldInputs[field] ?? '';

  MetadataCandidate? get selectedCandidate {
    final result = _lookupResult;
    final index = _selectedCandidateIndex;
    if (result == null ||
        index == null ||
        index < 0 ||
        index >= result.candidates.length) {
      return null;
    }
    return result.candidates[index];
  }

  SongMetadata get proposedMetadata {
    var proposed = const SongMetadata();
    for (final field in MetadataField.values) {
      final raw = _fieldInputs[field] ?? '';
      final values = field.isMultiValue
          ? SongMetadata.parseMultiValueInput(raw)
          : (raw.trim().isEmpty ? const <String>[] : <String>[raw.trim()]);
      proposed = proposed.withFieldValues(field, values);
    }
    return proposed;
  }

  List<String> get previewDirectives => ChordProMetadataMerger.previewDirectives(
    proposed: proposedMetadata,
    selectedFields: _selectedFields,
  );

  bool get anyExistingSelected =>
      _selectedFields.any((field) => existingMetadata.hasValue(field));

  bool get hasOverwritableExisting {
    final proposed = proposedMetadata;
    return MetadataField.values.any(
      (field) => existingMetadata.hasValue(field) && proposed.hasValue(field),
    );
  }

  bool isManualEditBlocked(MetadataPreferences prefs) {
    final result = _lookupResult;
    if (result == null) return false;
    final hasConfident = result.candidates.any(
      (candidate) => candidate.score >= prefs.confidentScoreThreshold,
    );
    final noConfident =
        result.status == MetadataLookupStatus.noMatch ||
        (result.status == MetadataLookupStatus.matched && !hasConfident);
    return noConfident &&
        selectedCandidate == null &&
        prefs.noMatchBehavior == MetadataNoMatchBehavior.showMessageOnly;
  }

  Future<MetadataQuery> loadInitialQuery(MetadataPreferences prefs) async {
    final loader = _loadIgnoredTokens;
    if (loader != null) {
      try {
        final tokens = await loader();
        if (tokens.isNotEmpty) {
          _ignoredFilenameTokens = tokens;
        }
      } catch (_) {
        // Keep default ignored tokens if database is unavailable.
      }
    }
    return buildFilenameQuery(
      enableFilenameMatching: prefs.enableFilenameMatching,
    );
  }

  MetadataQuery buildFilenameQuery({required bool enableFilenameMatching}) {
    return FilenameMetadataParser.parse(
      filePath,
      existingMetadata: existingMetadata,
      enableFilenameMatching: enableFilenameMatching,
      ignoredTokens: _ignoredFilenameTokens,
    );
  }

  Future<void> runLookup(
    MetadataQuery query,
    MetadataPreferences prefs, {
    bool forceRefresh = false,
  }) async {
    if (query.isEmpty) return;
    final generation = ++_lookupGeneration;
    _enrichmentGeneration++;
    _searching = true;
    _enrichingCredits = false;
    notifyListeners();

    final result = await _lookupService.lookup(
      query,
      releaseSelectionMode: prefs.releaseSelectionMode,
      forceRefresh: forceRefresh,
      cacheTtl: prefs.cacheTtl,
      limit: prefs.searchResultLimit,
      confidentScoreThreshold: prefs.confidentScoreThreshold,
    );

    if (_disposed || generation != _lookupGeneration) return;

    int? autoIndex;
    if (result.candidates.isNotEmpty &&
        result.candidates.first.score >= prefs.confidentScoreThreshold) {
      autoIndex = 0;
    }

    _searching = false;
    _lookupResult = result;
    _selectedCandidateIndex = autoIndex;
    if (autoIndex != null) {
      _usedMusicBrainz = true;
      _populateAllFields(result.candidates[autoIndex].resolvedMetadata());
    }
    notifyListeners();
  }

  Future<void> selectCandidate(int index, MetadataPreferences prefs) async {
    final result = _lookupResult;
    if (result == null || index < 0 || index >= result.candidates.length) {
      return;
    }
    final lookupGen = _lookupGeneration;
    final enrichGen = ++_enrichmentGeneration;
    final candidate = result.candidates[index];
    _selectedCandidateIndex = index;
    _usedMusicBrainz = true;
    _populateAllFields(candidate.resolvedMetadata());
    notifyListeners();

    if (candidate.metadata.composers.isEmpty &&
        candidate.metadata.lyricists.isEmpty) {
      _enrichingCredits = true;
      notifyListeners();
      final enriched = await _lookupService.enrichCandidateCredits(
        candidate,
        cacheTtl: prefs.cacheTtl,
      );
      if (_disposed ||
          lookupGen != _lookupGeneration ||
          enrichGen != _enrichmentGeneration) {
        return;
      }
      final currentResult = _lookupResult;
      if (currentResult == null || index >= currentResult.candidates.length) {
        _enrichingCredits = false;
        notifyListeners();
        return;
      }
      final updatedCandidates = List<MetadataCandidate>.from(
        currentResult.candidates,
      );
      updatedCandidates[index] = enriched;
      _enrichingCredits = false;
      _lookupResult = MetadataLookupResult(
        query: currentResult.query,
        status: currentResult.status,
        candidates: List<MetadataCandidate>.unmodifiable(updatedCandidates),
        fromCache: currentResult.fromCache,
        errorMessage: currentResult.errorMessage,
      );
      if (_selectedCandidateIndex == index) {
        _applyCreditsOnly(enriched.metadata);
      }
      notifyListeners();
    }
  }

  void selectRelease(String releaseId) {
    final result = _lookupResult;
    final index = _selectedCandidateIndex;
    if (result == null ||
        index == null ||
        index < 0 ||
        index >= result.candidates.length) {
      return;
    }
    final updated = result.candidates[index].copyWith(
      selectedReleaseId: releaseId,
    );
    final updatedCandidates = List<MetadataCandidate>.from(result.candidates);
    updatedCandidates[index] = updated;
    _lookupResult = MetadataLookupResult(
      query: result.query,
      status: result.status,
      candidates: List<MetadataCandidate>.unmodifiable(updatedCandidates),
      fromCache: result.fromCache,
      errorMessage: result.errorMessage,
    );

    // Only update album and year so manual edits & selections on other fields stay intact.
    final resolved = updated.resolvedMetadata();
    for (final field in const <MetadataField>[
      MetadataField.album,
      MetadataField.year,
    ]) {
      final value = resolved.displayValue(field);
      _fieldInputs[field] = value;
      if (!existingMetadata.hasValue(field)) {
        if (value.isNotEmpty) {
          _selectedFields.add(field);
        } else {
          _selectedFields.remove(field);
        }
      }
    }
    _fieldSyncVersion++;
    notifyListeners();
  }

  void updateFieldInput(MetadataField field, String value) {
    _fieldInputs[field] = value;
    final hasInput = field.isMultiValue
        ? SongMetadata.parseMultiValueInput(value).isNotEmpty
        : value.trim().isNotEmpty;
    if (!existingMetadata.hasValue(field)) {
      if (hasInput) {
        _selectedFields.add(field);
      } else {
        _selectedFields.remove(field);
      }
    }
    notifyListeners();
  }

  void setFieldSelected(MetadataField field, bool selected) {
    if (selected) {
      _selectedFields.add(field);
    } else {
      _selectedFields.remove(field);
    }
    notifyListeners();
  }

  void toggleOverwriteAll(bool allowOverwrite) {
    final proposed = proposedMetadata;
    for (final field in MetadataField.values) {
      if (existingMetadata.hasValue(field)) {
        if (allowOverwrite && proposed.hasValue(field)) {
          _selectedFields.add(field);
        } else {
          _selectedFields.remove(field);
        }
      }
    }
    notifyListeners();
  }

  void selectMissingOnly() {
    _selectedFields
      ..clear()
      ..addAll(
        ChordProMetadataMerger.defaultSelectedFields(
          existing: existingMetadata,
          proposed: proposedMetadata,
        ),
      );
    notifyListeners();
  }

  String applySelected() {
    return ChordProMetadataMerger.apply(
      chordProText: chordProText,
      proposed: proposedMetadata,
      selectedFields: Set<MetadataField>.from(_selectedFields),
    );
  }

  void _populateAllFields(SongMetadata proposed) {
    for (final field in MetadataField.values) {
      _fieldInputs[field] = proposed.displayValue(field);
    }
    _selectedFields
      ..clear()
      ..addAll(
        ChordProMetadataMerger.defaultSelectedFields(
          existing: existingMetadata,
          proposed: proposed,
        ),
      );
    _fieldSyncVersion++;
  }

  void _applyCreditsOnly(SongMetadata metadata) {
    for (final field in const <MetadataField>[
      MetadataField.composer,
      MetadataField.lyricist,
    ]) {
      final value = metadata.displayValue(field);
      if (value.isEmpty) continue;
      if ((_fieldInputs[field] ?? '').trim().isEmpty) {
        _fieldInputs[field] = value;
        if (!existingMetadata.hasValue(field)) {
          _selectedFields.add(field);
        }
      }
    }
    _fieldSyncVersion++;
  }

  @override
  void dispose() {
    _disposed = true;
    _lookupGeneration++;
    _enrichmentGeneration++;
    super.dispose();
  }
}
