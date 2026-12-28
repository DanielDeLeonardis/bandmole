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

      // Retries up to 3 times with backoff on transient global 503 load shedding.
      var multiCalls = 0;
      final multiSleeps = <Duration>[];
      final backoffClient = MusicBrainzClient(
        httpClient: MockClient((_) async {
          multiCalls++;
          if (multiCalls <= 3) {
            return http.Response(
              '{"error":"The MusicBrainz web server is currently busy."}',
              503,
              headers: const {
                'retry-after': '1',
                'x-ratelimit-zone': 'global',
              },
            );
          }
          return http.Response(
            jsonEncode({
              'recordings': [
                {'id': 'rec-ok', 'score': 95, 'title': 'Survived Busy Burst'},
              ],
            }),
            200,
          );
        }),
        rateLimiter: RequestRateLimiter(minInterval: Duration.zero),
        retrySleep: (duration) async => multiSleeps.add(duration),
      );
      final survived = await backoffClient.searchRecordings(
        const MetadataQuery(title: 'Survived Busy Burst'),
      );
      expect(survived.single.metadata.title, 'Survived Busy Burst');
      expect(multiSleeps, const [
        Duration(seconds: 1),
        Duration(seconds: 2),
        Duration(seconds: 3),
      ]);

      // Exhausted global 503 surfaces a clear server-busy message (distinct from per-client 429).
      final globalBusyClient = MusicBrainzClient(
        httpClient: MockClient(
          (_) async => http.Response(
            '{"error":"The MusicBrainz web server is currently busy."}',
            503,
            headers: const {'x-ratelimit-zone': 'global'},
          ),
        ),
        rateLimiter: RequestRateLimiter(minInterval: Duration.zero),
        retrySleep: (_) async {},
      );
      await expectLater(
        globalBusyClient.searchRecordings(const MetadataQuery(title: 'Busy')),
        throwsA(
          isA<MetadataRemoteException>().having(
            (e) => e.message,
            'message',
            contains('servers are currently busy'),
          ),
        ),
      );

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

    test('prefers original official studio album over compilations, live albums, singles, bootlegs, and later reissues (Phase 8)', () async {
      final mockHttp = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'recordings': [
              {
                'id': 'rec-hotel',
                'score': 99,
                'title': 'Hotel California',
                'length': 391000,
                'artist-credit': [
                  {'name': 'Eagles', 'joinphrase': ''},
                ],
                'releases': [
                  {
                    'id': 'rel-comp',
                    'title': 'The Very Best of Eagles',
                    'date': '2003-10-21',
                    'country': 'US',
                    'status': 'Official',
                    'release-group': {
                      'primary-type': 'Album',
                      'secondary-types': ['Compilation'],
                      'first-release-date': '2003-10-21',
                    },
                  },
                  {
                    'id': 'rel-live',
                    'title': 'Hell Freezes Over',
                    'date': '1994-11-08',
                    'country': 'US',
                    'status': 'Official',
                    'release-group': {
                      'primary-type': 'Album',
                      'secondary-types': ['Live'],
                    },
                  },
                  {
                    'id': 'rel-single',
                    'title': 'Hotel California (Single)',
                    'date': '1977-02-22',
                    'country': 'US',
                    'status': 'Official',
                    'release-group': {
                      'primary-type': 'Single',
                      'secondary-types': <String>[],
                    },
                  },
                  {
                    'id': 'rel-remaster',
                    'title': 'Hotel California (40th Anniversary Deluxe)',
                    'date': '2017-11-24',
                    'country': 'US',
                    'status': 'Official',
                    'release-group': {
                      'primary-type': 'Album',
                      'secondary-types': <String>[],
                    },
                  },
                  {
                    'id': 'rel-bootleg',
                    'title': 'LA Forum 1976',
                    'date': '1976-10-20',
                    'country': 'US',
                    'status': 'Bootleg',
                    'release-group': {
                      'primary-type': 'Album',
                      'secondary-types': <String>[],
                    },
                  },
                  {
                    'id': 'rel-studio-orig',
                    'title': 'Hotel California',
                    'date': '1976-12-08',
                    'country': 'US',
                    'status': 'Official',
                    'release-group': {
                      'primary-type': 'Album',
                      'secondary-types': <String>[],
                      'first-release-date': '1976-12-08',
                    },
                  },
                ],
              },
            ],
          }),
          200,
        );
      });

      final client = MusicBrainzClient(
        httpClient: mockHttp,
        rateLimiter: RequestRateLimiter(minInterval: Duration.zero),
      );
      final candidates = await client.searchRecordings(
        const MetadataQuery(title: 'Hotel California', artist: 'Eagles'),
      );
      expect(candidates, hasLength(1));
      final candidate = candidates.single;

      // Ranked releases put Official original studio album (1976) first, ahead of 2017 reissue, Live, Single, Compilation, Bootleg.
      expect(candidate.releases.map((r) => r.id).toList(), [
        'rel-studio-orig',
        'rel-remaster',
        'rel-live',
        'rel-single',
        'rel-comp',
        'rel-bootleg',
      ]);
      expect(candidate.selectedReleaseId, 'rel-studio-orig');
      expect(candidate.metadata.album, 'Hotel California');
      expect(candidate.metadata.year, '1976');
      expect(
        candidate.releases.first.displayLabel,
        'Hotel California (1976 · Album · US · Official)',
      );
      expect(
        candidate.releases[4].displayLabel,
        'The Very Best of Eagles (2003 · Compilation · US · Official)',
      );

      // All release selection modes choose the original studio album even when
      // input releases are in unsorted order.
      final unsorted = candidate.copyWith(
        releases: candidate.releases.reversed.toList(growable: false),
        clearSelectedRelease: true,
      );
      expect(
        MetadataLookupService.applyReleaseSelection(
          unsorted,
          MetadataReleaseSelectionMode.autoBestMatch,
        ).selectedReleaseId,
        'rel-studio-orig',
      );
      expect(
        MetadataLookupService.applyReleaseSelection(
          unsorted,
          MetadataReleaseSelectionMode.autoEarliest,
        ).selectedReleaseId,
        'rel-studio-orig',
      );

      // JSON round-trip preserves release-group metadata and handles legacy JSON without it.
      final roundTrip = MetadataReleaseOption.fromJson(
        candidate.releases.first.toJson(),
      );
      expect(roundTrip, candidate.releases.first);
      expect(roundTrip.hashCode, candidate.releases.first.hashCode);

      final legacy = MetadataReleaseOption.fromJson(const {
        'id': 'legacy-1',
        'title': 'Legacy Album',
        'year': '1970',
        'status': 'Official',
      });
      expect(legacy.primaryType, isNull);
      expect(legacy.secondaryTypes, isEmpty);
      expect(legacy.displayLabel, 'Legacy Album (1970 · Official)');

      // Non-album fallback ordering: dated non-album uses earliest year with tier tie-break,
      // and undated releases fall back to bestRelease.
      const fallbackCandidate = MetadataCandidate(
        recordingId: 'rec-fallback',
        score: 85,
        metadata: SongMetadata(title: 'Single Track'),
        releases: [
          MetadataReleaseOption(
            id: 'comp-1980',
            title: 'Hits 1980',
            year: '1980',
            status: 'Official',
            primaryType: 'Album',
            secondaryTypes: ['Compilation'],
          ),
          MetadataReleaseOption(
            id: 'single-1980',
            title: 'Single 1980',
            year: '1980',
            status: 'Official',
            primaryType: 'Single',
          ),
        ],
      );
      expect(
        MetadataLookupService.applyReleaseSelection(
          fallbackCandidate,
          MetadataReleaseSelectionMode.autoEarliest,
        ).selectedReleaseId,
        'single-1980',
      );

      const undatedCandidate = MetadataCandidate(
        recordingId: 'rec-undated',
        score: 80,
        metadata: SongMetadata(title: 'Undated Track'),
        releases: [
          MetadataReleaseOption(
            id: 'boot-u',
            title: 'Bootleg',
            status: 'Bootleg',
            primaryType: 'Album',
          ),
          MetadataReleaseOption(
            id: 'studio-u',
            title: 'Studio LP',
            primaryType: 'Album',
          ),
        ],
      );
      expect(
        MetadataLookupService.applyReleaseSelection(
          undatedCandidate,
          MetadataReleaseSelectionMode.autoEarliest,
        ).selectedReleaseId,
        'studio-u',
      );
    });

    test('ranks earliest original studio album by the artist first across tied recordings, Various Artists, and cached entries', () async {
      final payload = <String, Object?>{
        'recordings': [
          // Recording 0: score 100, Live recording returned first by MusicBrainz
          {
            'id': 'rec-live',
            'score': 100,
            'title': 'Brown Sugar',
            'disambiguation': 'live at Madison Square Garden',
            'artist-credit': [
              {'name': 'The Rolling Stones', 'joinphrase': ''},
            ],
            'releases': [
              {
                'id': 'rel-live',
                'title': 'Get Yer Ya-Ya\'s Out!',
                'date': '1970-09-04',
                'status': 'Official',
                'release-group': {
                  'primary-type': 'Album',
                  'secondary-types': ['Live'],
                },
              },
            ],
          },
          // Recording 1: score 100, Compilation / Various Artists / untagged Greatest Hits
          {
            'id': 'rec-comp',
            'score': 100,
            'title': 'Brown Sugar',
            'artist-credit': [
              {'name': 'The Rolling Stones', 'joinphrase': ''},
            ],
            'releases': [
              {
                'id': 'rel-va',
                'title': 'Classic Rock 1971',
                'date': '1971-01-01',
                'status': 'Official',
                'artist-credit': [
                  {'name': 'Various Artists', 'joinphrase': ''},
                ],
                'release-group': {'primary-type': 'Album'},
              },
              {
                'id': 'rel-hits',
                'title': 'Greatest Hits',
                'date': '1971-02-01',
                'status': 'Official',
                'release-group': {'primary-type': 'Album'},
              },
            ],
          },
          // Recording 2: score 99, Original 1971 studio album by the artist (with later US reissue)
          {
            'id': 'rec-orig',
            'score': 99,
            'title': 'Brown Sugar',
            'artist-credit': [
              {'name': 'The Rolling Stones', 'joinphrase': ''},
            ],
            'releases': [
              {
                'id': 'rel-reissue',
                'title': 'Sticky Fingers',
                'date': '1971-11-15',
                'country': 'US',
                'status': 'Official',
                'release-group': {'primary-type': 'Album'},
              },
              {
                'id': 'rel-original',
                'title': 'Sticky Fingers',
                'date': '1971-04-23',
                'country': 'GB',
                'status': 'Official',
                'release-group': {'primary-type': 'Album'},
              },
            ],
          },
        ],
      };

      final parsed = MusicBrainzClient.parseRecordingSearchResponse(payload);
      expect(parsed.first.recordingId, 'rec-orig');
      expect(parsed.first.selectedReleaseId, 'rel-original');
      expect(parsed.first.metadata.album, 'Sticky Fingers');
      expect(parsed.first.metadata.year, '1971');

      // Re-ranking also repairs stale cached candidates even in default `ask` mode.
      final cache = _InMemoryCache();
      final remote = _FakeRemoteSource();
      const query = MetadataQuery(
        title: 'Brown Sugar',
        artist: 'The Rolling Stones',
      );
      await cache.put(
        query.cacheKey,
        [
          parsed[1].copyWith(selectedReleaseId: 'rel-va'),
          parsed[0].copyWith(selectedReleaseId: 'rel-reissue'),
        ],
      );
      final service = MetadataLookupService(
        remoteSource: remote,
        cacheRepository: cache,
      );
      final res = await service.lookup(
        query,
        releaseSelectionMode: MetadataReleaseSelectionMode.ask,
      );
      expect(res.fromCache, isTrue);
      expect(res.candidates.first.recordingId, 'rec-orig');
      expect(res.candidates.first.selectedReleaseId, 'rel-original');
    });
  });
}
