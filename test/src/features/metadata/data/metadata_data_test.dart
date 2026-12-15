import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/features/metadata/data/musicbrainz_client.dart';
import 'package:bandmole/src/features/metadata/data/rate_limiter.dart';
import 'package:bandmole/src/features/metadata/data/shared_preferences_metadata_preferences_repository.dart';
import 'package:bandmole/src/features/metadata/data/sqlite_metadata_cache_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_cache_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_service.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_remote_source.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeRemoteSource implements MetadataRemoteSource {
  List<MetadataCandidate> searchResult = const <MetadataCandidate>[];
  ({List<String> composers, List<String> lyricists}) creditsResult = (
    composers: const <String>[],
    lyricists: const <String>[],
  );
  Object? searchError;
  Object? creditsError;
  int searchCalls = 0;
  int creditCalls = 0;

  @override
  Future<List<MetadataCandidate>> searchRecordings(
    MetadataQuery query, {
    int limit = 8,
  }) async {
    searchCalls++;
    if (searchError != null) throw searchError!;
    return searchResult;
  }

  @override
  Future<({List<String> composers, List<String> lyricists})> fetchWorkCredits(
    String recordingId,
  ) async {
    creditCalls++;
    if (creditsError != null) throw creditsError!;
    return creditsResult;
  }
}

class _InMemoryCache implements MetadataCacheRepository {
  final Map<String, CachedMetadataEntry> entries = <String, CachedMetadataEntry>{};
  final Map<String, CachedWorkCreditsEntry> credits =
      <String, CachedWorkCreditsEntry>{};

  @override
  Future<void> clear() async {
    entries.clear();
    credits.clear();
  }

  @override
  Future<CachedMetadataEntry?> get(String cacheKey) async => entries[cacheKey];

  @override
  Future<void> put(
    String cacheKey,
    List<MetadataCandidate> candidates, {
    DateTime? cachedAt,
  }) async {
    entries[cacheKey] = CachedMetadataEntry(
      cacheKey: cacheKey,
      candidates: candidates,
      cachedAt: cachedAt ?? DateTime.now(),
    );
  }

  @override
  Future<CachedWorkCreditsEntry?> getWorkCredits(String recordingId) async =>
      credits[recordingId];

  @override
  Future<void> putWorkCredits(
    String recordingId, {
    required List<String> composers,
    required List<String> lyricists,
    DateTime? cachedAt,
  }) async {
    credits[recordingId] = CachedWorkCreditsEntry(
      recordingId: recordingId,
      composers: composers,
      lyricists: lyricists,
      cachedAt: cachedAt ?? DateTime.now(),
    );
  }

  @override
  Future<void> pruneExpired({
    Duration ttl = CachedMetadataEntry.defaultTtl,
    DateTime? now,
  }) async {
    final reference = now ?? DateTime.now();
    entries.removeWhere((_, entry) => entry.isExpired(reference, ttl: ttl));
    credits.removeWhere((_, entry) => entry.isExpired(reference, ttl: ttl));
  }
}

void main() {
  group('RequestRateLimiter', () {
    test('spaces consecutive calls by minInterval and propagates errors', () async {
      var clock = DateTime(2026, 1, 1, 12, 0, 0);
      final slept = <Duration>[];
      final limiter = RequestRateLimiter(
        minInterval: const Duration(milliseconds: 1100),
        now: () => clock,
        sleep: (duration) async {
          slept.add(duration);
          clock = clock.add(duration);
        },
      );

      final first = await limiter.schedule(() async => 1);
      clock = clock.add(const Duration(milliseconds: 300));
      final second = await limiter.schedule(() async => 2);

      expect(first, 1);
      expect(second, 2);
      expect(slept, [const Duration(milliseconds: 800)]);

      await expectLater(
        limiter.schedule(() async => throw StateError('boom')),
        throwsStateError,
      );
    });
  });

  group('MusicBrainzClient', () {
    test('builds Lucene query, sends User-Agent, parses recordings & work credits', () async {
      final seenRequests = <http.Request>[];
      final mockHttp = MockClient((request) async {
        seenRequests.add(request);
        if (request.url.path.endsWith('/recording')) {
          return http.Response(
            jsonEncode({
              'recordings': [
                {
                  'id': 'rec-1',
                  'score': 98,
                  'title': 'Yesterday',
                  'length': 125000,
                  'first-release-date': '1965-08-06',
                  'artist-credit': [
                    {'name': 'The Beatles', 'joinphrase': ''},
                  ],
                  'releases': [
                    {
                      'id': 'rel-1',
                      'title': 'Help!',
                      'date': '1965-08-06',
                      'country': 'GB',
                      'status': 'Official',
                    },
                    {
                      'id': 'rel-dup',
                      'title': 'Help!',
                      'date': '1965-08-06',
                      'country': 'GB',
                      'status': 'Official',
                    },
                    {
                      'id': 'rel-2',
                      'title': 'Yesterday and Today',
                      'date': '1966-06-20',
                      'country': 'US',
                      'status': 'Official',
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/recording/rec-1')) {
          return http.Response(
            jsonEncode({
              'relations': [
                {
                  'type': 'performance',
                  'work': {'id': 'work-1'},
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/work/work-1')) {
          return http.Response(
            jsonEncode({
              'relations': [
                {
                  'type': 'composer',
                  'artist': {'name': 'Paul McCartney'},
                },
                {
                  'type': 'composer',
                  'artist': {'name': 'John Lennon'},
                },
                {
                  'type': 'lyricist',
                  'artist': {'name': 'Paul McCartney'},
                },
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final client = MusicBrainzClient(
        httpClient: mockHttp,
        rateLimiter: RequestRateLimiter(minInterval: Duration.zero),
      );

      final candidates = await client.searchRecordings(
        const MetadataQuery(title: 'Yesterday', artist: 'The Beatles', release: 'Help!'),
      );
      expect(candidates, hasLength(1));
      expect(candidates.single.metadata.title, 'Yesterday');
      expect(candidates.single.metadata.artist, 'The Beatles');
      expect(candidates.single.metadata.album, 'Help!');
      expect(candidates.single.metadata.year, '1965');
      expect(candidates.single.metadata.duration, '2:05');
      expect(candidates.single.releases, hasLength(2));
      expect(seenRequests.first.headers['User-Agent'], contains('BandMole'));
      expect(seenRequests.first.headers['Accept'], 'application/json');

      final credits = await client.fetchWorkCredits('rec-1');
      expect(credits.composers, ['Paul McCartney', 'John Lennon']);
      expect(credits.lyricists, ['Paul McCartney']);

      expect(await client.searchRecordings(const MetadataQuery()), isEmpty);
      final emptyCredits = await client.fetchWorkCredits(' ');
      expect(emptyCredits.composers, isEmpty);
      expect(emptyCredits.lyricists, isEmpty);
    });

    test('maps writer relations and handles HTTP & offline errors', () async {
      final writerClient = MusicBrainzClient(
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/recording/rec-w')) {
            return http.Response(
              jsonEncode({
                'relations': [
                  {
                    'type': 'writer',
                    'artist': {'name': 'Bob Dylan'},
                  },
                ],
              }),
              200,
            );
          }
          return http.Response('Rate limited', 503);
        }),
        rateLimiter: RequestRateLimiter(minInterval: Duration.zero),
        retrySleep: (_) async {},
      );

      final credits = await writerClient.fetchWorkCredits('rec-w');
      expect(credits.composers, ['Bob Dylan']);
      expect(credits.lyricists, ['Bob Dylan']);

      await expectLater(
        writerClient.searchRecordings(const MetadataQuery(title: 'Test')),
        throwsA(isA<MetadataRemoteException>()),
      );

      // Retries once on 503 respecting Retry-After and succeeds.
      var retryCalls = 0;
      final retrySleeps = <Duration>[];
      final retryingClient = MusicBrainzClient(
        httpClient: MockClient((_) async {
          retryCalls++;
          if (retryCalls == 1) {
            return http.Response('busy', 503, headers: {'retry-after': '2'});
          }
          return http.Response(
            jsonEncode({
              'recordings': [
                {'id': 'rec-retry', 'score': 90, 'title': 'Recovered'},
              ],
            }),
            200,
          );
        }),
        rateLimiter: RequestRateLimiter(minInterval: Duration.zero),
        retrySleep: (duration) async => retrySleeps.add(duration),
      );
      final recovered = await retryingClient.searchRecordings(
        const MetadataQuery(title: 'Recovered'),
      );
      expect(recovered.single.metadata.title, 'Recovered');
      expect(retrySleeps, [const Duration(seconds: 2)]);

      final offlineClient = MusicBrainzClient(
        httpClient: MockClient((_) async => throw http.ClientException('offline')),
        rateLimiter: RequestRateLimiter(minInterval: Duration.zero),
      );
      await expectLater(
        offlineClient.searchRecordings(const MetadataQuery(title: 'Test')),
        throwsA(isA<MetadataOfflineException>()),
      );

      final timeoutClient = MusicBrainzClient(
        httpClient: MockClient((_) async => throw TimeoutException('timed out')),
        rateLimiter: RequestRateLimiter(minInterval: Duration.zero),
      );
      await expectLater(
        timeoutClient.searchRecordings(const MetadataQuery(title: 'Test')),
        throwsA(isA<MetadataOfflineException>()),
      );

      final badStatusClient = MusicBrainzClient(
        httpClient: MockClient((_) async => http.Response('error', 500)),
        rateLimiter: RequestRateLimiter(minInterval: Duration.zero),
      );
      await expectLater(
        badStatusClient.searchRecordings(const MetadataQuery(title: 'Test')),
        throwsA(isA<MetadataRemoteException>()),
      );
    });

    test('omits User-Agent header when omitUserAgentHeader is true (Web Fetch compliance)', () async {
      final capturedHeaders = <Map<String, String>>[];
      final mockHttp = MockClient((request) async {
        capturedHeaders.add(Map<String, String>.from(request.headers));
        return http.Response(jsonEncode({'recordings': []}), 200);
      });

      final webClient = MusicBrainzClient(
        httpClient: mockHttp,
        rateLimiter: RequestRateLimiter(minInterval: Duration.zero),
        omitUserAgentHeader: true,
      );
      await webClient.searchRecordings(const MetadataQuery(title: 'Test'));

      expect(capturedHeaders, hasLength(1));
      expect(capturedHeaders.single['Accept'], 'application/json');
      expect(capturedHeaders.single.containsKey('User-Agent'), isFalse);

      final nativeClient = MusicBrainzClient(
        httpClient: mockHttp,
        rateLimiter: RequestRateLimiter(minInterval: Duration.zero),
        omitUserAgentHeader: false,
      );
      await nativeClient.searchRecordings(const MetadataQuery(title: 'Test'));
      expect(capturedHeaders, hasLength(2));
      expect(capturedHeaders.last['User-Agent'], MusicBrainzClient.defaultUserAgent);
    });
  });

  group('SQLite & SharedPreferences cache and preferences repositories', () {
    test('SqliteMetadataCacheRepository persists across reopen and clears', () async {
      sqfliteFfiInit();
      final tempDir = await Directory.systemTemp.createTemp('bandmole_meta_db');
      addTearDown(() => tempDir.delete(recursive: true));
      final dbPath = '${tempDir.path}${Platform.pathSeparator}meta_cache.db';

      final repo1 = SqliteMetadataCacheRepository(
        databaseFactory: databaseFactoryFfi,
        databasePath: () async => dbPath,
      );
      addTearDown(repo1.close);

      const candidate = MetadataCandidate(
        recordingId: 'rec-1',
        score: 92,
        metadata: SongMetadata(
          title: 'Hotel California',
          artist: 'Eagles',
          composers: ['Don Felder', 'Don Henley'],
          lyricists: ['Don Henley', 'Glenn Frey'],
        ),
      );

      expect(await repo1.get('missing'), isNull);
      await repo1.put(
        't=hotel california|a=eagles|r=',
        const [candidate],
        cachedAt: DateTime(2026, 2, 1),
      );
      await repo1.close();

      final repo2 = SqliteMetadataCacheRepository(
        databaseFactory: databaseFactoryFfi,
        databasePath: () async => dbPath,
      );
      addTearDown(repo2.close);

      final loaded = await repo2.get('t=hotel california|a=eagles|r=');
      expect(loaded, isNotNull);
      expect(loaded!.candidates, [candidate]);
      expect(loaded.cachedAt, DateTime(2026, 2, 1));

      // Work credits cache and TTL pruning.
      await repo2.putWorkCredits(
        'rec-1',
        composers: const ['Don Felder'],
        lyricists: const ['Don Henley'],
        cachedAt: DateTime(2026, 2, 1),
      );
      final workCredits = await repo2.getWorkCredits('rec-1');
      expect(workCredits?.composers, ['Don Felder']);

      await repo2.pruneExpired(
        ttl: const Duration(days: 10),
        now: DateTime(2026, 3, 1),
      );
      expect(await repo2.get('t=hotel california|a=eagles|r='), isNull);
      expect(await repo2.getWorkCredits('rec-1'), isNull);

      // LRU cap evicts oldest entry when maxEntries is exceeded.
      final cappedRepo = SqliteMetadataCacheRepository(
        databaseFactory: databaseFactoryFfi,
        databasePath: () async =>
            '${tempDir.path}${Platform.pathSeparator}capped.db',
        maxEntries: 2,
      );
      addTearDown(cappedRepo.close);
      await cappedRepo.put('k1', const [candidate], cachedAt: DateTime(2026, 1, 1));
      await cappedRepo.put('k2', const [candidate], cachedAt: DateTime(2026, 1, 2));
      await cappedRepo.put('k3', const [candidate], cachedAt: DateTime(2026, 1, 3));
      expect(await cappedRepo.get('k1'), isNull);
      expect(await cappedRepo.get('k2'), isNotNull);
      expect(await cappedRepo.get('k3'), isNotNull);

      await repo2.clear();
      expect(await repo2.get('t=hotel california|a=eagles|r='), isNull);
    });

    test('SharedPreferencesMetadataCacheRepository & PreferencesRepository round-trip', () async {
      SharedPreferences.setMockInitialValues({});
      final cache = SharedPreferencesMetadataCacheRepository();
      const candidate = MetadataCandidate(
        recordingId: 'rec-2',
        score: 88,
        metadata: SongMetadata(title: 'Imagine', artist: 'John Lennon'),
      );
      await cache.put('key-1', const [candidate], cachedAt: DateTime(2026, 3, 1));
      final loaded = await cache.get('key-1');
      expect(loaded?.candidates, [candidate]);
      await cache.clear();
      expect(await cache.get('key-1'), isNull);

      // Corrupt JSON falls back gracefully.
      SharedPreferences.setMockInitialValues({
        SharedPreferencesMetadataCacheRepository.storageKey: '{not valid',
        SharedPreferencesMetadataPreferencesRepository.storageKey: '{not valid',
      });
      expect(await cache.get('key-1'), isNull);

      final prefsRepo = SharedPreferencesMetadataPreferencesRepository();
      expect(await prefsRepo.load(), const MetadataPreferences());

      const custom = MetadataPreferences(
        enableFilenameMatching: false,
        enableAutomaticLookup: true,
        releaseSelectionMode: MetadataReleaseSelectionMode.autoBestMatch,
        noMatchBehavior: MetadataNoMatchBehavior.showMessageOnly,
      );
      await prefsRepo.save(custom);
      expect(await prefsRepo.load(), custom);
    });
  });

  group('MetadataLookupService', () {
    test('uses cache, enriches top match, handles offline/stale cache, and selects releases', () async {
      final remote = _FakeRemoteSource();
      final cache = _InMemoryCache();
      var now = DateTime(2026, 4, 1);

      const candidate = MetadataCandidate(
        recordingId: 'rec-1',
        score: 95,
        metadata: SongMetadata(title: 'Hallelujah', artist: 'Leonard Cohen'),
        releases: [
          MetadataReleaseOption(
            id: 'r-new',
            title: 'Greatest Hits',
            year: '2009',
            status: 'Promotion',
          ),
          MetadataReleaseOption(
            id: 'r-old',
            title: 'Various Positions',
            year: '1984',
            status: 'Official',
          ),
        ],
      );
      remote.searchResult = const [candidate];
      remote.creditsResult = (
        composers: const ['Leonard Cohen'],
        lyricists: const ['Leonard Cohen'],
      );

      final service = MetadataLookupService(
        remoteSource: remote,
        cacheRepository: cache,
        now: () => now,
      );

      // Empty query
      final emptyResult = await service.lookup(const MetadataQuery());
      expect(emptyResult.status, MetadataLookupStatus.noMatch);

      // Live lookup caches & enriches credits
      const query = MetadataQuery(title: 'Hallelujah', artist: 'Leonard Cohen');
      final first = await service.lookup(
        query,
        releaseSelectionMode: MetadataReleaseSelectionMode.autoEarliest,
      );
      expect(first.status, MetadataLookupStatus.matched);
      expect(first.fromCache, isFalse);
      expect(first.candidates.single.selectedReleaseId, 'r-old');
      expect(first.candidates.single.metadata.composers, ['Leonard Cohen']);
      expect(remote.searchCalls, 1);
      expect(remote.creditCalls, 1);

      // Second lookup hits cache without calling remote
      final cached = await service.lookup(
        query,
        releaseSelectionMode: MetadataReleaseSelectionMode.autoBestMatch,
      );
      expect(cached.fromCache, isTrue);
      expect(cached.candidates.single.selectedReleaseId, 'r-old');
      expect(remote.searchCalls, 1);

      // Stale cache fallback when offline
      now = now.add(const Duration(days: 45));
      remote.searchError = const MetadataOfflineException('offline');
      final staleFallback = await service.lookup(query);
      expect(staleFallback.status, MetadataLookupStatus.matched);
      expect(staleFallback.fromCache, isTrue);

      // Offline with no cache
      await cache.clear();
      final offlineResult = await service.lookup(query);
      expect(offlineResult.status, MetadataLookupStatus.offline);

      // Remote error
      remote.searchError = const MetadataRemoteException('500 error', statusCode: 500);
      final errorResult = await service.lookup(query);
      expect(errorResult.status, MetadataLookupStatus.error);
    });

    test('RequestRateLimiter serializes concurrent callers and recovers after errors', () async {
      final sleeps = <Duration>[];
      var now = DateTime(2026, 12, 10, 12, 0, 0);
      final limiter = RequestRateLimiter(
        minInterval: const Duration(milliseconds: 1000),
        now: () => now,
        sleep: (d) async {
          sleeps.add(d);
          now = now.add(d);
        },
      );

      final order = <String>[];
      final f1 = limiter.schedule(() async {
        order.add('first');
        throw StateError('transient boom');
      });
      final f2 = limiter.schedule(() async {
        order.add('second');
        return 'ok';
      });

      await expectLater(f1, throwsStateError);
      expect(await f2, 'ok');
      expect(order, ['first', 'second']);
      expect(sleeps, [const Duration(milliseconds: 1000)]);
    });

    test('MusicBrainzClient classifies offline vs format errors, invalid Retry-After, and malformed JSON entries', () async {
      final limiter = RequestRateLimiter(
        minInterval: Duration.zero,
        sleep: (_) async {},
      );

      // SocketException maps to MetadataOfflineException.
      final socketClient = MusicBrainzClient(
        httpClient: MockClient((_) async => throw const SocketException('unreachable')),
        rateLimiter: limiter,
        retrySleep: (_) async {},
      );
      await expectLater(
        socketClient.searchRecordings(const MetadataQuery(title: 'Test')),
        throwsA(isA<MetadataOfflineException>()),
      );

      // Direct MetadataOfflineException rethrown as-is.
      final directOffline = MusicBrainzClient(
        httpClient: MockClient((_) async => throw const MetadataOfflineException('offline')),
        rateLimiter: limiter,
        retrySleep: (_) async {},
      );
      await expectLater(
        directOffline.searchRecordings(const MetadataQuery(title: 'Test')),
        throwsA(isA<MetadataOfflineException>()),
      );

      // Non-offline FormatException maps to MetadataRemoteException.
      final formatErr = MusicBrainzClient(
        httpClient: MockClient((_) async => throw const FormatException('bad payload')),
        rateLimiter: limiter,
        retrySleep: (_) async {},
      );
      await expectLater(
        formatErr.searchRecordings(const MetadataQuery(title: 'Test')),
        throwsA(isA<MetadataRemoteException>()),
      );

      // Invalid/zero Retry-After falls back cleanly on 503 retry.
      var retryCalls = 0;
      final retryClient = MusicBrainzClient(
        httpClient: MockClient((_) async {
          retryCalls++;
          if (retryCalls == 1) {
            return http.Response('busy', 503, headers: {'retry-after': 'abc'});
          }
          return http.Response(
            jsonEncode({
              'recordings': [
                'not-a-map',
                {'id': '', 'title': ''},
                {
                  'id': 'rec-valid',
                  'title': 'Clean Track',
                  'score': 90,
                  'artist-credit': ['not-a-map', {'name': 'Artist'}],
                  'releases': [
                    'not-a-map',
                    {'id': '', 'title': ''},
                    {'id': 'rel-1', 'title': 'LP', 'date': '2021'},
                  ],
                },
              ],
            }),
            200,
          );
        }),
        rateLimiter: limiter,
        retrySleep: (_) async {},
      );
      final parsed = await retryClient.searchRecordings(
        const MetadataQuery(title: 'Clean Track'),
      );
      expect(parsed, hasLength(1));
      expect(parsed.single.recordingId, 'rec-valid');
      expect(parsed.single.releases, hasLength(1));

      // fetchWorkCredits tolerates non-map relations in recording & work payloads.
      final creditsClient = MusicBrainzClient(
        httpClient: MockClient((request) async {
          if (request.url.path.contains('/recording/')) {
            return http.Response(
              jsonEncode({
                'relations': [
                  'not-a-map',
                  {'type': 'performance', 'work': {'id': 'work-1'}},
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'relations': [
                'not-a-map',
                {'type': 'composer', 'artist': {'name': 'Alice'}},
              ],
            }),
            200,
          );
        }),
        rateLimiter: limiter,
        retrySleep: (_) async {},
      );
      final credits = await creditsClient.fetchWorkCredits('rec-valid');
      expect(credits.composers, ['Alice']);
    });

    test('SQLite and SharedPreferences metadata cache edge cases (maxEntries 0, close, work credits, corrupt entries)', () async {
      sqfliteFfiInit();
      final tempDir = await Directory.systemTemp.createTemp('bandmole_meta_edge');
      addTearDown(() => tempDir.delete(recursive: true));

      final unified = BandMoleDatabase(
        databaseFactory: databaseFactoryFfi,
        databasePath: () async =>
            '${tempDir.path}${Platform.pathSeparator}bandmole.db',
      );
      addTearDown(unified.close);

      final zeroCap = SqliteMetadataCacheRepository.shared(
        openDatabase: () => unified.database,
        maxEntries: 0,
      );
      await zeroCap.put('k0', const [
        MetadataCandidate(recordingId: 'r0', score: 90, metadata: SongMetadata(title: 'Zero')),
      ]);
      await zeroCap.close(); // shared close is a safe no-op

      final unopened = SqliteMetadataCacheRepository(
        databaseFactory: databaseFactoryFfi,
        databasePath: () async =>
            '${tempDir.path}${Platform.pathSeparator}unopened.db',
      );
      await unopened.close();

      // SharedPreferencesMetadataCacheRepository work credits, corrupt JSON, and pruneExpired.
      SharedPreferences.setMockInitialValues({
        'metadata_cache_v1': jsonEncode({
          'bad_non_map': 'oops',
          'missing_ts': {'candidates': <Object?>[]},
          'expired_ok': {
            'cachedAt': DateTime(2020, 1, 1).toIso8601String(),
            'candidates': <Object?>[],
          },
        }),
        'metadata_work_credits_cache_v1': jsonEncode({
          'bad_non_map': 42,
          'missing_ts': {'composers': ['A'], 'lyricists': <String>[]},
        }),
      });
      final spCache = SharedPreferencesMetadataCacheRepository();
      expect(await spCache.get('bad_non_map'), isNull);
      expect(await spCache.get('missing_ts'), isNull);
      expect(await spCache.getWorkCredits('bad_non_map'), isNull);
      expect(await spCache.getWorkCredits('missing_ts'), isNull);

      await spCache.putWorkCredits(
        'rec-sp',
        composers: const ['Comp A'],
        lyricists: const ['Lyr B'],
        cachedAt: DateTime(2026, 12, 1),
      );
      final loadedCredits = await spCache.getWorkCredits('rec-sp');
      expect(loadedCredits?.composers, ['Comp A']);
      expect(loadedCredits?.lyricists, ['Lyr B']);

      await spCache.pruneExpired(
        ttl: const Duration(days: 5),
        now: DateTime(2026, 12, 10),
      );
      expect(await spCache.get('expired_ok'), isNull);
      expect(await spCache.getWorkCredits('rec-sp'), isNull);
    });
  });
}
