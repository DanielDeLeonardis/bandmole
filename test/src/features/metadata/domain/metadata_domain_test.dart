import 'dart:async';

import 'package:bandmole/src/features/metadata/domain/chordpro_metadata_merger.dart';
import 'package:bandmole/src/features/metadata/domain/filename_metadata_parser.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_cache_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_service.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_remote_source.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_review_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SongMetadata', () {
    test('formats durations, parses multi-values, and serializes JSON', () {
      expect(SongMetadata.formatDurationMs(null), isNull);
      expect(SongMetadata.formatDurationMs(0), isNull);
      expect(SongMetadata.formatDurationMs(215000), '3:35');
      expect(SongMetadata.formatDurationMs(3661000), '1:01:01');

      expect(
        SongMetadata.parseMultiValueInput('John Lennon, Paul McCartney\njohn lennon; George'),
        ['John Lennon', 'Paul McCartney', 'George'],
      );
      expect(SongMetadata.parseMultiValueInput('   '), isEmpty);

      const original = SongMetadata(
        title: 'Yesterday',
        artist: 'The Beatles',
        album: 'Help!',
        year: '1965',
        duration: '2:05',
        composers: ['John Lennon', 'Paul McCartney'],
        lyricists: ['Paul McCartney'],
      );
      expect(original.isEmpty, isFalse);
      expect(original.hasValue(MetadataField.title), isTrue);
      expect(original.displayValue(MetadataField.composer), 'John Lennon, Paul McCartney');

      final roundTrip = SongMetadata.fromJson(original.toJson());
      expect(roundTrip, original);
      expect(roundTrip.hashCode, original.hashCode);

      final updated = original
          .withFieldValues(MetadataField.title, const ['Updated'])
          .withFieldValues(MetadataField.artist, const [])
          .withFieldValues(MetadataField.album, const ['Anthology'])
          .withFieldValues(MetadataField.year, const ['1995'])
          .withFieldValues(MetadataField.duration, const ['2:10'])
          .withFieldValues(MetadataField.composer, const ['McCartney'])
          .withFieldValues(MetadataField.lyricist, const ['Lennon']);
      expect(updated.title, 'Updated');
      expect(updated.artist, isNull);
      expect(updated.album, 'Anthology');
      expect(updated.year, '1995');
      expect(updated.duration, '2:10');
      expect(updated.composers, ['McCartney']);
      expect(updated.lyricists, ['Lennon']);

      expect(const SongMetadata().isEmpty, isTrue);
    });
  });

  group('MetadataPreferences & lookup models', () {
    test('round-trips preferences and handles unknown enum ids', () {
      expect(
        MetadataReleaseSelectionMode.fromId('unknown'),
        MetadataReleaseSelectionMode.ask,
      );
      expect(
        MetadataNoMatchBehavior.fromId('unknown'),
        MetadataNoMatchBehavior.allowManualEdit,
      );

      const prefs = MetadataPreferences(
        enableFilenameMatching: false,
        enableAutomaticLookup: true,
        releaseSelectionMode: MetadataReleaseSelectionMode.autoEarliest,
        noMatchBehavior: MetadataNoMatchBehavior.showMessageOnly,
        cacheTtlDays: 14,
        confidentScoreThreshold: 75,
        searchResultLimit: 12,
        rateLimitMs: 1500,
        baseUrl: 'https://mirror.example/ws/2',
      );
      final restored = MetadataPreferences.fromJson(prefs.toJson());
      expect(restored, prefs);
      expect(restored.hashCode, prefs.hashCode);
      expect(restored.cacheTtl, const Duration(days: 14));
      expect(restored.rateLimitInterval, const Duration(milliseconds: 1500));
      // Rate limit cannot drop below 1000ms MusicBrainz ToS floor.
      expect(prefs.copyWith(rateLimitMs: 200).rateLimitMs, 1000);
      expect(prefs.copyWith(enableFilenameMatching: true).enableFilenameMatching, isTrue);
    });

    test('serializes queries, releases, candidates, and cache expiry', () {
      const query = MetadataQuery(
        title: '  Let It Be ',
        artist: 'The   Beatles',
        release: 'Let It Be',
      );
      expect(query.isEmpty, isFalse);
      expect(query.cacheKey, 't=let it be|a=the beatles|r=let it be');
      expect(MetadataQuery.fromJson(query.toJson()), query);
      expect(query.copyWith(release: '').hashCode, isNot(query.hashCode));

      const rel1 = MetadataReleaseOption(
        id: 'r1',
        title: 'Let It Be',
        year: '1970',
        country: 'GB',
        status: 'Official',
      );
      const rel2 = MetadataReleaseOption(
        id: 'r2',
        title: 'Let It Be... Naked',
        year: '2003',
      );
      expect(rel1.displayLabel, 'Let It Be (1970 · GB · Official)');
      expect(const MetadataReleaseOption(id: 'r3', title: 'Single').displayLabel, 'Single');

      const candidate = MetadataCandidate(
        recordingId: 'rec-1',
        score: 95,
        metadata: SongMetadata(title: 'Let It Be', artist: 'The Beatles'),
        releases: [rel1, rel2],
        selectedReleaseId: 'r2',
      );
      expect(candidate.isConfident, isTrue);
      expect(candidate.selectedRelease, rel2);
      expect(candidate.resolvedMetadata().album, 'Let It Be... Naked');
      expect(candidate.resolvedMetadata().year, '2003');
      expect(candidate.resolvedMetadata(releaseId: 'r1').year, '1970');
      expect(candidate.copyWith(clearSelectedRelease: true).selectedRelease, rel1);
      expect(MetadataCandidate.fromJson(candidate.toJson()), candidate);
      expect(MetadataCandidate.fromJson(candidate.toJson()).hashCode, candidate.hashCode);

      final entry = CachedMetadataEntry(
        cacheKey: query.cacheKey,
        candidates: const [candidate],
        cachedAt: DateTime(2026, 1, 1),
      );
      expect(entry.isExpired(DateTime(2026, 1, 10)), isFalse);
      expect(entry.isExpired(DateTime(2026, 3, 1)), isTrue);
    });
  });

  group('FilenameMetadataParser', () {
    test('parses common filename patterns and respects existing metadata', () {
      expect(
        FilenameMetadataParser.parse('songs/01 - The Beatles - Yesterday.chopro'),
        const MetadataQuery(title: 'Yesterday', artist: 'The Beatles'),
      );
      expect(
        FilenameMetadataParser.parse('songs/Pink Floyd - Dark Side - Time (Acoustic).cho'),
        const MetadataQuery(
          title: 'Time',
          artist: 'Pink Floyd',
          release: 'Dark Side',
        ),
      );
      expect(
        FilenameMetadataParser.parse('Wonderwall (Oasis).chopro'),
        const MetadataQuery(title: 'Wonderwall', artist: 'Oasis'),
      );
      expect(
        FilenameMetadataParser.parse('my_song_title (Live).chopro'),
        const MetadataQuery(title: 'my song title'),
      );
      expect(
        FilenameMetadataParser.parse(
          'The Beatles - Yesterday.chopro',
          existingMetadata: const SongMetadata(title: 'Existing Title'),
        ),
        const MetadataQuery(title: 'Existing Title', artist: 'The Beatles'),
      );
      expect(
        FilenameMetadataParser.parse(
          'The Beatles - Yesterday.chopro',
          existingMetadata: const SongMetadata(artist: 'Custom Artist'),
          enableFilenameMatching: false,
        ),
        const MetadataQuery(artist: 'Custom Artist'),
      );
      // Supports DB-supplied custom ignored tokens (e.g., non-English tags).
      expect(
        FilenameMetadataParser.parse(
          'Cancion (En Vivo).chopro',
          ignoredTokens: const ['en vivo'],
        ),
        const MetadataQuery(title: 'Cancion'),
      );
    });
  });

  group('ChordProMetadataMerger', () {
    test('extracts standard, alias, meta, and repeated directives', () {
      const source = '''
# Song comment
{t: Blackbird}
{meta: artist The Beatles}
{album: The White Album}
{year: 1968}
{duration: 2:18}
{composer: John Lennon}
{composer: Paul McCartney}
{lyricist: Paul McCartney}
{lyricist: John Lennon}
{start_of_verse}
[G]Blackbird singing
{end_of_verse}
''';
      final extracted = ChordProMetadataMerger.extract(source);
      expect(extracted.title, 'Blackbird');
      expect(extracted.artist, 'The Beatles');
      expect(extracted.album, 'The White Album');
      expect(extracted.year, '1968');
      expect(extracted.duration, '2:18');
      expect(extracted.composers, ['John Lennon', 'Paul McCartney']);
      expect(extracted.lyricists, ['Paul McCartney', 'John Lennon']);
    });

    test('fills missing fields by default and preserves comments, unknown directives, and CRLF', () {
      const source = '# Keep comment\r\n'
          '{title: Original Title}\r\n'
          '{x_custom: keep me}\r\n'
          '[C]Hello world\r\n';
      final existing = ChordProMetadataMerger.extract(source);
      const proposed = SongMetadata(
        title: 'New Title',
        artist: 'The Beatles',
        album: 'Help!',
        year: '1965',
        duration: '2:05',
        composers: ['John Lennon', 'Paul McCartney'],
        lyricists: ['Paul McCartney', 'John Lennon'],
      );

      final defaults = ChordProMetadataMerger.defaultSelectedFields(
        existing: existing,
        proposed: proposed,
      );
      expect(defaults.contains(MetadataField.title), isFalse);
      expect(defaults.contains(MetadataField.artist), isTrue);
      expect(defaults.contains(MetadataField.composer), isTrue);
      expect(defaults.contains(MetadataField.lyricist), isTrue);

      final mergedMissingOnly = ChordProMetadataMerger.apply(
        chordProText: source,
        proposed: proposed,
        selectedFields: defaults,
      );
      expect(mergedMissingOnly, contains('\r\n'));
      expect(mergedMissingOnly, endsWith('\r\n'));
      expect(mergedMissingOnly, contains('# Keep comment\r\n'));
      expect(mergedMissingOnly, contains('{title: Original Title}\r\n'));
      expect(mergedMissingOnly, contains('{x_custom: keep me}\r\n'));
      expect(mergedMissingOnly, contains('{artist: The Beatles}\r\n'));
      expect(mergedMissingOnly, contains('{composer: John Lennon}\r\n'));
      expect(mergedMissingOnly, contains('{composer: Paul McCartney}\r\n'));
      expect(mergedMissingOnly, contains('{lyricist: Paul McCartney}\r\n'));
      expect(mergedMissingOnly, contains('{lyricist: John Lennon}\r\n'));

      // Explicit overwrite updates existing title and replaces repeated directives.
      final overwritten = ChordProMetadataMerger.apply(
        chordProText: mergedMissingOnly,
        proposed: proposed.copyWith(
          title: 'Overwritten Title',
          composers: const ['Only Composer'],
        ),
        selectedFields: const {MetadataField.title, MetadataField.composer},
      );
      expect(overwritten, contains('{title: Overwritten Title}\r\n'));
      expect(overwritten, isNot(contains('{title: Original Title}')));
      expect(overwritten, contains('{composer: Only Composer}\r\n'));
      expect(overwritten, isNot(contains('{composer: John Lennon}')));

      // Empty selection leaves document verbatim.
      expect(
        ChordProMetadataMerger.apply(
          chordProText: source,
          proposed: proposed,
          selectedFields: const {},
        ),
        source,
      );
    });

    test('handles UTF-8 BOM, colon syntax in {meta:}, and previews directives', () {
      const bomSource = '\uFEFF{title: BOM Song}\n{meta: artist: Colon Artist}\n[C]Hi\n';
      final extracted = ChordProMetadataMerger.extract(bomSource);
      expect(extracted.title, 'BOM Song');
      expect(extracted.artist, 'Colon Artist');

      const proposed = SongMetadata(
        title: 'Updated BOM',
        artist: 'Colon Artist',
        year: '2026',
        composers: ['A', 'B'],
      );
      final preview = ChordProMetadataMerger.previewDirectives(
        proposed: proposed,
        selectedFields: const {MetadataField.year, MetadataField.composer},
      );
      expect(preview, ['{year: 2026}', '{composer: A}', '{composer: B}']);

      final applied = ChordProMetadataMerger.apply(
        chordProText: bomSource,
        proposed: proposed,
        selectedFields: const {MetadataField.title, MetadataField.year},
      );
      expect(applied.startsWith('\uFEFF'), isTrue);
      expect(RegExp(r'\{title:').allMatches(applied).length, 1);
      expect(applied, contains('{title: Updated BOM}\n'));
      expect(applied, contains('{year: 2026}\n'));
    });

    test('extract handles blank values and malformed meta directives, and apply clears sole directive', () {
      const weird = '{artist:   }\n{meta: bad}\n{meta: unknown foo}\n';
      final extracted = ChordProMetadataMerger.extract(weird);
      expect(extracted.artist, isNull);

      final cleared = ChordProMetadataMerger.apply(
        chordProText: '\uFEFF{artist: Old Artist}',
        proposed: const SongMetadata(artist: ''),
        selectedFields: const {MetadataField.artist},
      );
      expect(cleared, '\uFEFF');
    });
  });

  group('MetadataLookupService edge cases', () {
    test('tolerates cache errors, handles generic remote failures, enriches credits edge cases, and breaks release ties', () async {
      final cache = _FaultyCacheRepo();
      final remote = _ControllableRemoteSource();
      final service = MetadataLookupService(
        remoteSource: remote,
        cacheRepository: cache,
      );

      cache.throwOnGet = true;
      remote.searchError = StateError('unexpected failure');
      final errResult = await service.lookup(const MetadataQuery(title: 'Song'));
      expect(errResult.status, MetadataLookupStatus.error);
      expect(errResult.errorMessage, contains('unexpected failure'));

      remote.searchError = null;
      cache.throwOnGet = false;
      cache.throwOnPut = true;
      remote.searchCandidates = const [
        MetadataCandidate(
          recordingId: 'rec-tie',
          score: 95,
          metadata: SongMetadata(title: 'Tie Song'),
          releases: [
            MetadataReleaseOption(id: 'r-no-year', title: 'Undated', status: 'Official'),
            MetadataReleaseOption(id: 'r-dated', title: 'Dated', year: '1999', status: 'Official'),
          ],
        ),
      ];
      final earliest = await service.lookup(
        const MetadataQuery(title: 'Tie Song'),
        releaseSelectionMode: MetadataReleaseSelectionMode.autoEarliest,
      );
      expect(earliest.candidates.single.selectedReleaseId, 'r-dated');

      remote.searchCandidates = const [
        MetadataCandidate(
          recordingId: 'rec-best',
          score: 95,
          metadata: SongMetadata(title: 'Best Song'),
          releases: [
            MetadataReleaseOption(id: 'r-boot', title: 'Boot', year: '1990', status: 'Bootleg'),
            MetadataReleaseOption(id: 'r-off-null', title: 'Official Undated', status: 'Official'),
            MetadataReleaseOption(id: 'r-off-year', title: 'Official Dated', year: '2005', status: 'Official'),
          ],
        ),
      ];
      final best = await service.lookup(
        const MetadataQuery(title: 'Best Song'),
        releaseSelectionMode: MetadataReleaseSelectionMode.autoBestMatch,
      );
      expect(best.candidates.single.selectedReleaseId, 'r-off-year');

      const noId = MetadataCandidate(recordingId: '', score: 90, metadata: SongMetadata(title: 'X'));
      expect(await service.enrichCandidateCredits(noId), same(noId));

      const alreadyCredited = MetadataCandidate(
        recordingId: 'rec-c',
        score: 90,
        metadata: SongMetadata(title: 'X', composers: ['Bach']),
      );
      expect(await service.enrichCandidateCredits(alreadyCredited), same(alreadyCredited));

      cache.workCredits['rec-empty'] = CachedWorkCreditsEntry(
        recordingId: 'rec-empty',
        composers: const <String>[],
        lyricists: const <String>[],
        cachedAt: DateTime.now(),
      );
      const emptyCached = MetadataCandidate(recordingId: 'rec-empty', score: 90, metadata: SongMetadata(title: 'X'));
      expect(await service.enrichCandidateCredits(emptyCached), same(emptyCached));

      cache.throwOnGet = true;
      cache.throwOnPut = true;
      remote.creditsResult = (composers: const ['Mozart'], lyricists: const []);
      const needsCredits = MetadataCandidate(recordingId: 'rec-fetch', score: 90, metadata: SongMetadata(title: 'X'));
      final fetched = await service.enrichCandidateCredits(needsCredits);
      expect(fetched.metadata.composers, ['Mozart']);

      remote.creditsError = StateError('work fetch failed');
      final failedCredits = await service.enrichCandidateCredits(needsCredits);
      expect(failedCredits, same(needsCredits));
    });
  });

  group('MetadataReviewController unit tests', () {
    test('handles ignored token loaders, stale lookup/enrichment guards, release clearing, field edits, and post-dispose safety', () async {
      final cache = _FaultyCacheRepo();
      final remote = _ControllableRemoteSource();
      final service = MetadataLookupService(
        remoteSource: remote,
        cacheRepository: cache,
      );

      final customCtrl = MetadataReviewController(
        chordProText: '{title: Existing}\n[C]Lyrics',
        filePath: '/songs/Artist - Song (customtoken).chopro',
        lookupService: service,
        loadIgnoredTokens: () async => const ['customtoken'],
      );
      addTearDown(customCtrl.dispose);
      final q = await customCtrl.loadInitialQuery(const MetadataPreferences());
      expect(customCtrl.ignoredFilenameTokens, ['customtoken']);
      expect(q.title, isNot(contains('customtoken')));

      final throwingCtrl = MetadataReviewController(
        chordProText: '[C]Lyrics',
        lookupService: service,
        loadIgnoredTokens: () async => throw StateError('db offline'),
      );
      addTearDown(throwingCtrl.dispose);
      await throwingCtrl.loadInitialQuery(const MetadataPreferences());

      await customCtrl.runLookup(const MetadataQuery(), const MetadataPreferences());
      await customCtrl.selectCandidate(-1, const MetadataPreferences());
      customCtrl.selectRelease('rel-none');

      final firstLookup = Completer<List<MetadataCandidate>>();
      final secondLookup = Completer<List<MetadataCandidate>>();
      var callNum = 0;
      remote.onSearch = (_) => (++callNum == 1 ? firstLookup : secondLookup).future;

      final f1 = customCtrl.runLookup(
        const MetadataQuery(title: 'First'),
        const MetadataPreferences(),
      );
      final f2 = customCtrl.runLookup(
        const MetadataQuery(title: 'Second'),
        const MetadataPreferences(),
      );
      secondLookup.complete(const [
        MetadataCandidate(
          recordingId: 'rec-2',
          score: 98,
          metadata: SongMetadata(title: 'Second Hit', artist: 'Band B'),
          releases: [
            MetadataReleaseOption(id: 'r-dated', title: 'Album', year: '2020'),
            MetadataReleaseOption(id: 'r-nodate', title: 'Undated Album'),
          ],
          selectedReleaseId: 'r-dated',
        ),
        MetadataCandidate(
          recordingId: 'rec-3',
          score: 80,
          metadata: SongMetadata(title: 'Third Hit', artist: 'Band C'),
        ),
      ]);
      await f2;
      firstLookup.complete(const [
        MetadataCandidate(
          recordingId: 'rec-1',
          score: 99,
          metadata: SongMetadata(title: 'Stale First'),
        ),
      ]);
      await f1;
      expect(customCtrl.lookupResult!.candidates.first.recordingId, 'rec-2');

      customCtrl.selectRelease('r-nodate');
      expect(customCtrl.selectedFields, isNot(contains(MetadataField.year)));
      customCtrl.updateFieldInput(MetadataField.artist, '');
      expect(customCtrl.selectedFields, isNot(contains(MetadataField.artist)));
      customCtrl.setFieldSelected(MetadataField.title, true);
      expect(customCtrl.selectedFields, contains(MetadataField.title));
      customCtrl.setFieldSelected(MetadataField.title, false);
      expect(customCtrl.selectedFields, isNot(contains(MetadataField.title)));
      customCtrl.toggleOverwriteAll(false);
      expect(customCtrl.selectedFields, isNot(contains(MetadataField.title)));

      cache.workCredits.clear();
      final firstEnrich = Completer<({List<String> composers, List<String> lyricists})>();
      final secondEnrich = Completer<({List<String> composers, List<String> lyricists})>();
      var enrichNum = 0;
      remote.onCredits = (_) => (++enrichNum == 1 ? firstEnrich : secondEnrich).future;

      final e1 = customCtrl.selectCandidate(0, const MetadataPreferences());
      final e2 = customCtrl.selectCandidate(1, const MetadataPreferences());
      secondEnrich.complete((composers: const <String>['Composer Only'], lyricists: const <String>[]));
      await e2;
      firstEnrich.complete((composers: const ['Stale Composer'], lyricists: const ['Stale Lyricist']));
      await e1;
      expect(customCtrl.fieldInput(MetadataField.composer), 'Composer Only');
      expect(customCtrl.fieldInput(MetadataField.lyricist), isEmpty);

      final disposeLookup = Completer<List<MetadataCandidate>>();
      remote.onSearch = (_) => disposeLookup.future;
      final disposableCtrl = MetadataReviewController(
        chordProText: '[C]Lyrics',
        lookupService: service,
      );
      final pendingLookup = disposableCtrl.runLookup(
        const MetadataQuery(title: 'Pending'),
        const MetadataPreferences(),
      );
      disposableCtrl.dispose();
      disposeLookup.complete(const [
        MetadataCandidate(recordingId: 'rec-late', score: 95, metadata: SongMetadata(title: 'Late')),
      ]);
      await pendingLookup;
    });
  });
}

class _FaultyCacheRepo implements MetadataCacheRepository {
  bool throwOnGet = false;
  bool throwOnPut = false;
  final Map<String, CachedWorkCreditsEntry> workCredits = {};

  @override
  Future<void> clear() async {}

  @override
  Future<CachedMetadataEntry?> get(String cacheKey) async {
    if (throwOnGet) throw StateError('cache get failed');
    return null;
  }

  @override
  Future<CachedWorkCreditsEntry?> getWorkCredits(String recordingId) async {
    if (throwOnGet) throw StateError('credits get failed');
    return workCredits[recordingId];
  }

  @override
  Future<void> pruneExpired({
    Duration ttl = CachedMetadataEntry.defaultTtl,
    DateTime? now,
  }) async {}

  @override
  Future<void> put(String cacheKey, List<MetadataCandidate> candidates, {DateTime? cachedAt}) async {
    if (throwOnPut) throw StateError('cache put failed');
  }

  @override
  Future<void> putWorkCredits(
    String recordingId, {
    required List<String> composers,
    required List<String> lyricists,
    DateTime? cachedAt,
  }) async {
    if (throwOnPut) throw StateError('credits put failed');
    workCredits[recordingId] = CachedWorkCreditsEntry(
      recordingId: recordingId,
      composers: composers,
      lyricists: lyricists,
      cachedAt: cachedAt ?? DateTime.now(),
    );
  }
}

class _ControllableRemoteSource implements MetadataRemoteSource {
  Object? searchError;
  Object? creditsError;
  List<MetadataCandidate> searchCandidates = const [];
  ({List<String> composers, List<String> lyricists}) creditsResult = (
    composers: const [],
    lyricists: const [],
  );
  Future<List<MetadataCandidate>> Function(MetadataQuery query)? onSearch;
  Future<({List<String> composers, List<String> lyricists})> Function(String id)? onCredits;

  @override
  Future<List<MetadataCandidate>> searchRecordings(MetadataQuery query, {int limit = 8}) async {
    if (onSearch != null) return onSearch!(query);
    if (searchError != null) throw searchError!;
    return searchCandidates;
  }

  @override
  Future<({List<String> composers, List<String> lyricists})> fetchWorkCredits(String recordingId) async {
    if (onCredits != null) return onCredits!(recordingId);
    if (creditsError != null) throw creditsError!;
    return creditsResult;
  }
}
