import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/data/io_chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/data/web_chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/data_transfer/data/data_transfer_service.dart';
import 'package:bandmole/src/features/data_transfer/domain/archive_migrator.dart';
import 'package:bandmole/src/features/data_transfer/domain/bandmole_archive_codec.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_discovery/data/custom_catalog_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/data/discovery_http_client.dart';
import 'package:bandmole/src/features/song_discovery/data/github_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/data/ozbcoz_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/data/sqlite_discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/domain/chordpro_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_service.dart';
import 'package:bandmole/src/features/song_groups/data/shared_preferences_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/data/sqlite_gig_repository.dart';
import 'package:bandmole/src/features/metadata/data/rate_limiter.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 7 DiscoveryModels & DiscoveryHttpClient', () {
    test('models round-trip JSON, check equality, and evaluate cache expiry', () {
      expect(DiscoverySourceType.fromId('ozbcoz'), DiscoverySourceType.ozbcoz);
      expect(DiscoverySourceType.fromId('unknown'), DiscoverySourceType.custom);
      expect(CustomSourceKind.fromId('github_repo'), CustomSourceKind.githubRepo);
      expect(CustomSourceKind.fromId('unknown'), CustomSourceKind.jsonCatalog);
      expect(
        const DiscoveryException(DiscoveryErrorCode.notFound).toString(),
        contains('notFound'),
      );
      expect(
        const DiscoveryException(DiscoveryErrorCode.networkError, 'offline').toString(),
        contains('offline'),
      );

      const src = CustomDiscoverySourceConfig(
        id: 's1',
        name: 'Community Book',
        url: 'https://example.org/catalog.json',
        kind: CustomSourceKind.jsonCatalog,
      );
      expect(CustomDiscoverySourceConfig.fromJson(src.toJson()), src);
      expect(src.copyWith(enabled: false).enabled, isFalse);
      expect(src.hashCode, CustomDiscoverySourceConfig.fromJson(src.toJson()).hashCode);

      const cand = DiscoveryCandidate(
        id: 'c1',
        title: 'Amazing Grace',
        artist: 'Traditional',
        instrument: 'guitar',
        sourceType: DiscoverySourceType.ozbcoz,
        sourceName: 'OzBCoz',
        downloadUrl: 'https://ozbcoz.com/Songs/cp/amazing.pro',
        pageUrl: 'https://ozbcoz.com/Songs/cp/index.php?instr=guitar',
        format: '.pro',
        licenseNote: 'Public',
      );
      expect(DiscoveryCandidate.fromJson(cand.toJson()), cand);
      expect(cand.hashCode, DiscoveryCandidate.fromJson(cand.toJson()).hashCode);

      final cached = DiscoveryCachedCatalog(
        cacheKey: 'k',
        candidates: const [cand],
        cachedAt: DateTime.utc(2026, 12, 20),
        etag: '"abc"',
      );
      expect(cached.isExpired(now: DateTime.utc(2026, 12, 20, 12)), isFalse);
      expect(cached.isExpired(now: DateTime.utc(2026, 12, 22)), isTrue);
    });

    test('DiscoveryHttpClient enforces rate limit, User-Agent, ETag 304, Retry-After, size cap, timeout, and Web CORS', () async {
      final sleeps = <Duration>[];
      var calls = 0;
      var retrySleeps = <Duration>[];
      var currentTime = DateTime.utc(2026, 12, 24, 12, 0, 0);

      final mockClient = MockClient((request) async {
        calls++;
        if (request.url.path == '/ok') {
          expect(request.headers['User-Agent'], contains('BandMole/'));
          expect(request.headers['If-None-Match'], '"etag1"');
          return http.Response('hello', 200, headers: {'etag': '"etag2"'});
        }
        if (request.url.path == '/304') {
          return http.Response('', 304, headers: {'etag': '"etag1"'});
        }
        if (request.url.path == '/retry-ok') {
          if (calls == 3) {
            return http.Response('busy', 503, headers: {'retry-after': '10'});
          }
          return http.Response('recovered', 200);
        }
        if (request.url.path == '/always-429') {
          return http.Response('slow down', 429);
        }
        if (request.url.path == '/404') {
          return http.Response('missing', 404);
        }
        if (request.url.path == '/500') {
          return http.Response('err', 500);
        }
        if (request.url.path == '/huge') {
          return http.Response('x' * 50, 200);
        }
        if (request.url.path == '/timeout') {
          throw TimeoutException('slow');
        }
        if (request.url.path == '/cors') {
          throw http.ClientException('XMLHttpRequest error');
        }
        throw StateError('unexpected');
      });

      final client = DiscoveryHttpClient(
        client: mockClient,
        omitUserAgentHeader: false,
        maxResponseBytes: 32,
        rateLimiter: RequestRateLimiter(
          minInterval: const Duration(milliseconds: 1100),
          now: () => currentTime,
          sleep: (d) async {
            sleeps.add(d);
            currentTime = currentTime.add(d);
          },
        ),
        retrySleep: (d) async => retrySleeps.add(d),
      );

      final ok = await client.get(
        Uri.parse('https://example.org/ok'),
        ifNoneMatch: '"etag1"',
      );
      expect(ok.statusCode, 200);
      expect(ok.etag, '"etag2"');

      final notMod = await client.get(
        Uri.parse('https://example.org/304'),
        ifNoneMatch: '"etag1"',
      );
      expect(notMod.notModified, isTrue);
      expect(sleeps, isNotEmpty);

      final retried = await client.get(Uri.parse('https://example.org/retry-ok'));
      expect(utf8.decode(retried.bytes), 'recovered');
      expect(retrySleeps.single, const Duration(seconds: 5)); // clamped 1..5s

      await expectLater(
        () => client.get(Uri.parse('https://example.org/always-429')),
        throwsA(
          isA<DiscoveryException>().having(
            (e) => e.code,
            'code',
            DiscoveryErrorCode.rateLimited,
          ),
        ),
      );
      await expectLater(
        () => client.get(Uri.parse('https://example.org/404')),
        throwsA(
          isA<DiscoveryException>().having(
            (e) => e.code,
            'code',
            DiscoveryErrorCode.notFound,
          ),
        ),
      );
      await expectLater(
        () => client.get(Uri.parse('https://example.org/500')),
        throwsA(
          isA<DiscoveryException>().having(
            (e) => e.code,
            'code',
            DiscoveryErrorCode.networkError,
          ),
        ),
      );
      await expectLater(
        () => client.get(Uri.parse('https://example.org/huge')),
        throwsA(
          isA<DiscoveryException>().having(
            (e) => e.code,
            'code',
            DiscoveryErrorCode.fileTooLarge,
          ),
        ),
      );
      await expectLater(
        () => client.get(Uri.parse('https://example.org/timeout')),
        throwsA(
          isA<DiscoveryException>().having(
            (e) => e.code,
            'code',
            DiscoveryErrorCode.networkError,
          ),
        ),
      );

      final webClient = DiscoveryHttpClient(
        client: mockClient,
        omitUserAgentHeader: true,
        rateLimiter: RequestRateLimiter(
          minInterval: Duration.zero,
          sleep: (_) async {},
        ),
      );
      await expectLater(
        () => webClient.get(Uri.parse('https://example.org/cors')),
        throwsA(
          isA<DiscoveryException>().having(
            (e) => e.code,
            'code',
            DiscoveryErrorCode.corsBlocked,
          ),
        ),
      );
    });
  });

  group('Phase 7 Pluggable Discovery Adapters & SQLite v5 Cache', () {
    test('OzBCoz, GitHub, and Custom Catalog adapters parse, cache, handle 304, and fall back offline', () async {
      var offline = false;
      var return304 = false;
      final mockClient = MockClient((request) async {
        if (offline) {
          throw http.ClientException('offline');
        }
        if (return304) {
          return http.Response('', 304, headers: {'etag': '"v1"'});
        }
        final url = request.url.toString();
        if (url.contains('ozbcoz.com/Songs/songs_ajax.php')) {
          return http.Response(
            jsonEncode({
              'songs': [
                {
                  'id': 1594,
                  'title': 'Abracadabra',
                  'artist': 'Steve Miller Band',
                  'chordpro': 1,
                },
                {
                  'id': 2001,
                  'title': 'Blackbird &amp; Friends',
                  'artist': 'The Beatles',
                  'chordpro': 1,
                },
                {
                  'id': 2002,
                  'title': 'No ChordPro PDF Only',
                  'artist': 'Someone',
                  'chordpro': 0,
                },
              ],
              'count': 3,
            }),
            200,
            headers: {'etag': '"oz1"'},
          );
        }
        if (url.contains('api.github.com/repos/')) {
          return http.Response(
            jsonEncode({
              'tree': [
                {'path': 'ukulele/Traditional - Amazing Grace.cho', 'type': 'blob'},
                {'path': 'guitar/Campfire_Song.pro', 'type': 'blob'},
                {'path': 'README.md', 'type': 'blob'},
                {'path': 'ukulele', 'type': 'tree'},
              ],
            }),
            200,
            headers: {'etag': '"gh1"'},
          );
        }
        if (url.contains('example.org/catalog.json')) {
          return http.Response(
            jsonEncode({
              'name': 'Indie Folk Book',
              'license': 'CC-BY-4.0',
              'songs': [
                {
                  'title': 'River Road',
                  'artist': 'Jane Doe',
                  'instrument': 'guitar',
                  'url': 'songs/river_road.pro',
                  'format': 'pro',
                },
                {'title': 'Bad', 'url': 'ftp://nope'},
              ],
            }),
            200,
            headers: {'etag': '"cu1"'},
          );
        }
        if (url.endsWith('.pro') || url.endsWith('.cho')) {
          return http.Response.bytes(
            utf8.encode(
              '{title: Amazing Grace}\n{artist: Traditional}\n[G]Amazing [C]grace\u2019s sound\r',
            ),
            200,
          );
        }
        return http.Response('not found', 404);
      });

      final httpClient = DiscoveryHttpClient(
        client: mockClient,
        omitUserAgentHeader: false,
        rateLimiter: RequestRateLimiter(
          minInterval: Duration.zero,
          sleep: (_) async {},
        ),
        retrySleep: (_) async {},
      );
      final cache = SharedPreferencesDiscoveryCacheRepository();
      await cache.saveCustomSource(
        const CustomDiscoverySourceConfig(
          id: 'c_json',
          name: 'Indie Folk',
          url: 'https://example.org/catalog.json',
          kind: CustomSourceKind.jsonCatalog,
        ),
      );
      await cache.saveCustomSource(
        const CustomDiscoverySourceConfig(
          id: 'c_gh',
          name: 'User Repo',
          url: 'https://github.com/myband/songbook/tree/main',
          kind: CustomSourceKind.githubRepo,
        ),
      );

      expect(GitHubRepoSpec.tryParse('owner/repo@dev')?.branch, 'dev');
      expect(GitHubRepoSpec.tryParse('not valid'), isNull);

      final oz = OzBCozDiscoverySource(
        httpClient: httpClient,
        cacheRepository: cache,
      );
      final gh = GitHubChordProDiscoverySource(
        httpClient: httpClient,
        cacheRepository: cache,
      );
      final custom = CustomCatalogAndUrlSource(
        httpClient: httpClient,
        cacheRepository: cache,
      );

      final ozRes = await oz.fetchCatalog(instrument: 'guitar');
      expect(ozRes.candidates, hasLength(2));
      expect(ozRes.candidates.first.title, 'Abracadabra');
      expect(ozRes.candidates.first.artist, 'Steve Miller Band');
      expect(
        ozRes.candidates.first.downloadUrl,
        'https://ozbcoz.com/Songs/cp/get_pro.php?ID=1594&instr=guitar',
      );
      expect(ozRes.candidates[1].title, 'Blackbird & Friends');

      // Switching instrument rewrites get_pro.php?instr=soprano from cache locally
      final ozUke = await oz.fetchCatalog(instrument: 'ukulele');
      expect(ozUke.candidates, hasLength(2));
      expect(
        ozUke.candidates.first.downloadUrl,
        'https://ozbcoz.com/Songs/cp/get_pro.php?ID=1594&instr=soprano',
      );
      // Unsupported instrument (bass) returns empty cleanly
      expect((await oz.fetchCatalog(instrument: 'bass')).candidates, isEmpty);

      // HTML index fallback (including get_pro.php anchors & .pro links)
      final htmlParsed = OzBCozDiscoverySource.parseIndexHtml(
        html: '''
          <html><body>
            <table>
              <tr><td><a href="get_pro.php?ID=1594&amp;instr=guitar">Abracadabra</a></td><td>Steve Miller Band</td></tr>
              <tr><td><a href="files/waltz.cho">Waltz &#39;99 - Folk Trio</a></td><td><a href="files/other.pro">Other Song</a></td></tr>
              <tr><td><a href="javascript:void(0)">Ignore</a></td><td>No</td></tr>
            </table>
            <a href="https://ozbcoz.com/Songs/cp/files/loose.chordpro">Loose Tune - Solo</a>
          </body></html>
        ''',
        pageUri: Uri.parse('https://ozbcoz.com/Songs/cp/index.php?instr=guitar'),
        instrument: 'guitar',
      );
      expect(htmlParsed, hasLength(4));
      expect(
        htmlParsed.first.downloadUrl,
        'https://ozbcoz.com/Songs/cp/get_pro.php?ID=1594&instr=guitar',
      );

      final ghRes = await gh.fetchCatalog();
      expect(ghRes.candidates.length, greaterThanOrEqualTo(2));
      expect(
        ghRes.candidates.any(
          (c) => c.title == 'Amazing Grace' && c.instrument == 'ukulele',
        ),
        isTrue,
      );

      final cuRes = await custom.fetchCatalog();
      expect(cuRes.candidates, hasLength(1));
      expect(cuRes.candidates.single.sourceName, 'Indie Folk Book');
      expect(
        cuRes.candidates.single.downloadUrl,
        'https://example.org/songs/river_road.pro',
      );

      // Force refresh with 304 Not Modified preserves cached candidates
      return304 = true;
      expect((await oz.fetchCatalog(instrument: 'guitar', forceRefresh: true)).candidates, hasLength(2));
      expect((await gh.fetchCatalog(forceRefresh: true)).candidates, isNotEmpty);
      expect((await custom.fetchCatalog(forceRefresh: true)).candidates, hasLength(1));

      // Offline fallback serves stale cache with usedOfflineCache = true
      return304 = false;
      offline = true;
      final ozOffline = await oz.fetchCatalog(instrument: 'guitar', forceRefresh: true);
      expect(ozOffline.usedOfflineCache, isTrue);
      expect(ozOffline.candidates, hasLength(2));

      final ghOffline = await gh.fetchCatalog(forceRefresh: true);
      expect(ghOffline.usedOfflineCache, isTrue);

      final cuOffline = await custom.fetchCatalog(forceRefresh: true);
      expect(cuOffline.usedOfflineCache, isTrue);

      // Malformed JSON resilience
      expect(
        () => OzBCozDiscoverySource.parseAjaxCatalogJson(
          jsonText: '{bad',
          instrument: 'guitar',
        ),
        throwsA(isA<DiscoveryException>()),
      );
      expect(
        () => OzBCozDiscoverySource.parseAjaxCatalogJson(
          jsonText: '{}',
          instrument: 'guitar',
        ),
        throwsA(isA<DiscoveryException>()),
      );
      expect(
        () => GitHubChordProDiscoverySource.parseTreeJson(
          jsonText: '{bad',
          repo: const GitHubRepoSpec(owner: 'a', repo: 'b'),
        ),
        throwsA(isA<DiscoveryException>()),
      );
      expect(
        () => GitHubChordProDiscoverySource.parseTreeJson(
          jsonText: '{}',
          repo: const GitHubRepoSpec(owner: 'a', repo: 'b'),
        ),
        throwsA(isA<DiscoveryException>()),
      );
      expect(
        () => CustomCatalogAndUrlSource.parseCatalogJson(
          jsonText: '{bad',
          catalogUri: Uri.parse('https://example.org/c.json'),
          fallbackSourceName: 'x',
        ),
        throwsA(isA<DiscoveryException>()),
      );
      expect(
        () => CustomCatalogAndUrlSource.parseCatalogJson(
          jsonText: '{}',
          catalogUri: Uri.parse('https://example.org/c.json'),
          fallbackSourceName: 'x',
        ),
        throwsA(isA<DiscoveryException>()),
      );

      // DiscoveryService search, preview with Phase 1 cleanup, subfolder import, overwrite guard
      offline = false;
      final tempDir = await Directory.systemTemp.createTemp('bandmole_p7_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final service = DiscoveryService(
        sources: [oz, gh, custom],
        songStore: const IoChordProSongStore(),
        directUrlFetcher: custom.fetchDirectUrl,
      );

      final searchRes = await service.search(
        const DiscoverySearchQuery(keyword: 'amazing', instrument: 'ukulele'),
      );
      expect(searchRes.candidates, isNotEmpty);

      final preview = await service.loadPreview(searchRes.candidates.first);
      expect(preview.hasPortabilityIssues, isTrue);
      expect(preview.cleanedText, contains("'s sound"));
      expect(preview.cleanedText.contains('\r'), isFalse);

      final direct = await service.loadDirectUrlPreview(
        'https://example.org/direct/my_tune.pro',
      );
      expect(direct.candidate.title, 'Amazing Grace');
      expect(direct.candidate.artist, 'Traditional');

      // Direct OzBCoz get_pro.php URL extracts {t:} and {artist:} metadata
      final ozDirectService = DiscoveryService(
        sources: const <ChordProDiscoverySource>[],
        songStore: IoChordProSongStore(),
        directUrlFetcher: (_) async {
          const body =
              '{t: Abracadabra }\n{artist: Steve Miller Band}\n[Am]I heat up';
          return (text: body, bytes: Uint8List.fromList(utf8.encode(body)));
        },
      );
      final ozDirect = await ozDirectService.loadDirectUrlPreview(
        'https://ozbcoz.com/Songs/cp/get_pro.php?ID=1594&instr=guitar',
      );
      expect(ozDirect.candidate.title, 'Abracadabra');
      expect(ozDirect.candidate.artist, 'Steve Miller Band');
      expect(
        DiscoveryService.suggestFileName(ozDirect.candidate),
        'Abracadabra - Steve Miller Band',
      );

      await expectLater(
        () => service.loadDirectUrlPreview('file:///etc/passwd'),
        throwsA(
          isA<DiscoveryException>().having(
            (e) => e.code,
            'code',
            DiscoveryErrorCode.invalidUrl,
          ),
        ),
      );

      // Path traversal blocked
      expect(
        () => DiscoveryService.normalizeSubfolder('../outside'),
        throwsA(isA<ChordProSaveException>()),
      );
      expect(
        () => DiscoveryService.normalizeSubfolder('C:\\temp'),
        throwsA(isA<ChordProSaveException>()),
      );

      // Import into newly created subfolder
      final saved = await service.importSong(
        rootDirectory: tempDir.path,
        subfolder: 'folk/traditional',
        fileName: 'Amazing Grace',
        preview: preview,
        applyPortabilityCleanup: true,
      );
      expect(saved.displayPath, 'folk/traditional/Amazing Grace.chopro');
      expect(File(saved.path).readAsStringSync(), contains("'s sound"));

      // Second import without overwrite throws fileAlreadyExists
      await expectLater(
        () => service.importSong(
          rootDirectory: tempDir.path,
          subfolder: 'folk/traditional',
          fileName: 'Amazing Grace',
          preview: preview,
          overwrite: false,
        ),
        throwsA(
          isA<ChordProSaveException>().having(
            (e) => e.code,
            'code',
            ChordProSaveErrorCode.fileAlreadyExists,
          ),
        ),
      );

      // Overwrite succeeds
      await service.importSong(
        rootDirectory: tempDir.path,
        subfolder: 'folk/traditional',
        fileName: 'Amazing Grace',
        preview: preview,
        applyPortabilityCleanup: false,
        overwrite: true,
      );
      expect(File(saved.path).readAsStringSync(), contains('\u2019'));

      // WebChordProSongStore subfolder import works identically
      final webStore = WebSongLibraryStore();
      webStore.mountDirectory(rootId: 'web://songs', files: const {});
      final webSongStore = WebChordProSongStore(store: webStore);
      final webSaved = await webSongStore.save(
        rootDirectory: 'web://songs',
        fileName: 'River Road',
        text: '{title: River Road}',
        relativeDirectory: 'indie/folk',
        createSubfolders: true,
      );
      expect(webSaved.displayPath, 'indie/folk/River Road.chopro');
    });

    test('BandMoleDatabase upgrades v4 -> v5 cleanly and SqliteDiscoveryCacheRepository persists catalogs and custom sources', () async {
      final tempDir = await Directory.systemTemp.createTemp('bandmole_v5_db_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final dbPath = '${tempDir.path}${Platform.pathSeparator}bandmole.db';

      // Create v4 DB first
      final v4 = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 4,
          onCreate: (db, _) async {
            await db.execute(
              'CREATE TABLE app_settings (key TEXT PRIMARY KEY NOT NULL, value TEXT NOT NULL, updated_at INTEGER NOT NULL)',
            );
            await db.insert('app_settings', {
              'key': 'themeData',
              'value': 'dark',
              'updated_at': 1,
            });
          },
        ),
      );
      await v4.close();

      // Reopen via BandMoleDatabase (schema v5)
      final unified = BandMoleDatabase(
        databaseFactory: databaseFactoryFfi,
        databasePath: () async => dbPath,
      );
      addTearDown(unified.close);
      final db = await unified.database;
      expect(await db.getVersion(), BandMoleDatabase.schemaVersion);

      final repo = SqliteDiscoveryCacheRepository.shared(
        openDatabase: () => unified.database,
      );
      const cand = DiscoveryCandidate(
        id: 'sql1',
        title: 'Danny Boy',
        artist: 'Traditional',
        instrument: 'guitar',
        sourceType: DiscoverySourceType.ozbcoz,
        sourceName: 'OzBCoz',
        downloadUrl: 'https://ozbcoz.com/danny.pro',
      );
      await repo.putCatalog('ozbcoz:guitar', const [cand], etag: '"e1"');
      final loaded = await repo.getCatalog('ozbcoz:guitar');
      expect(loaded?.candidates, const [cand]);
      expect(loaded?.etag, '"e1"');

      const src = CustomDiscoverySourceConfig(
        id: 'custom_1',
        name: 'My Folk Catalog',
        url: 'https://example.org/folk.json',
        kind: CustomSourceKind.jsonCatalog,
      );
      await repo.saveCustomSource(src);
      expect(await repo.loadCustomSources(), const [src]);

      await repo.deleteCustomSource('custom_1');
      expect(await repo.loadCustomSources(), isEmpty);

      await repo.clearCache();
      expect(await repo.getCatalog('ozbcoz:guitar'), isNull);

      // Corrupt JSON in SQLite & SharedPreferences caches degrades gracefully
      await db.insert('discovery_catalog_cache', {
        'cache_key': 'corrupt',
        'candidates_json': '{not-json',
        'cached_at': 1,
      });
      expect(await repo.getCatalog('corrupt'), isNull);

      SharedPreferences.setMockInitialValues({
        SharedPreferencesDiscoveryCacheRepository.catalogCacheKey: '{bad',
        SharedPreferencesDiscoveryCacheRepository.customSourcesKey: '{bad',
      });
      final spRepo = SharedPreferencesDiscoveryCacheRepository();
      expect(await spRepo.getCatalog('any'), isNull);
      expect(await spRepo.loadCustomSources(), isEmpty);
      SharedPreferences.setMockInitialValues({
        SharedPreferencesDiscoveryCacheRepository.catalogCacheKey: jsonEncode({
          'badEntry': {'candidates': 'not-a-list'},
        }),
        SharedPreferencesDiscoveryCacheRepository.customSourcesKey: '{}',
      });
      expect(await spRepo.getCatalog('badEntry'), isNull);
      expect(await spRepo.loadCustomSources(), isEmpty);
      await spRepo.clearCache();
    });

    test('DiscoveryService, GitHub, OzBCoz, and CustomCatalog cover edge cases, filters, and error warnings', () async {
      // GitHub instrument inference across all instruments & empty spec
      expect(GitHubRepoSpec.tryParse(''), isNull);
      final inferred = GitHubChordProDiscoverySource.parseTreeJson(
        jsonText: jsonEncode({
          'tree': [
            {'path': 'baritone/a.cho', 'type': 'blob'},
            {'path': 'mandolin/b.pro', 'type': 'blob'},
            {'path': 'banjo/c.crd', 'type': 'blob'},
            {'path': 'bass/d.chopro', 'type': 'blob'},
            {'path': 'misc/e.chordpro', 'type': 'blob'},
            'not-a-map',
          ],
        }),
        repo: const GitHubRepoSpec(owner: 'x', repo: 'y'),
      );
      expect(inferred.map((c) => c.instrument), [
        'baritone',
        'mandolin',
        'banjo',
        'bass',
        'any',
      ]);

      // CustomCatalog empty sources, invalid URL, and fetchSongContent
      final spCache = SharedPreferencesDiscoveryCacheRepository();
      final mockHttp = DiscoveryHttpClient(
        client: MockClient((req) async {
          if (req.url.path == '/song.cho') {
            return http.Response('{title: Song}', 200);
          }
          throw http.ClientException('XMLHttpRequest error');
        }),
        omitUserAgentHeader: true,
        rateLimiter: RequestRateLimiter(
          minInterval: Duration.zero,
          sleep: (_) async {},
        ),
      );
      final customSrc = CustomCatalogAndUrlSource(
        httpClient: mockHttp,
        cacheRepository: spCache,
      );
      expect((await customSrc.fetchCatalog()).candidates, isEmpty);

      await spCache.saveCustomSource(
        const CustomDiscoverySourceConfig(
          id: 'bad_url',
          name: 'Broken',
          url: 'not-a-url',
          kind: CustomSourceKind.jsonCatalog,
        ),
      );
      await spCache.saveCustomSource(
        const CustomDiscoverySourceConfig(
          id: 'cors_src',
          name: 'CorsSite',
          url: 'https://blocked.example/cat.json',
          kind: CustomSourceKind.jsonCatalog,
        ),
      );
      final customRes = await customSrc.fetchCatalog();
      expect(customRes.corsBlocked, isTrue);
      expect(customRes.warning, contains('Broken'));

      final songBody = await customSrc.fetchSongContent(
        const DiscoveryCandidate(
          id: 'x',
          title: 'Song',
          artist: '',
          instrument: 'any',
          sourceType: DiscoverySourceType.custom,
          sourceName: 'Test',
          downloadUrl: 'https://example.org/song.cho',
        ),
      );
      expect(songBody.text, '{title: Song}');

      // DiscoveryService filters, sorting, normalizeSubfolder, suggestFileName, invalid filename
      const c1 = DiscoveryCandidate(
        id: '1',
        title: 'Zebra Blues',
        artist: 'Bob',
        instrument: 'guitar',
        sourceType: DiscoverySourceType.ozbcoz,
        sourceName: 'OzBCoz',
        downloadUrl: 'https://a/1.pro',
      );
      const c2 = DiscoveryCandidate(
        id: '2',
        title: 'Blue Skies',
        artist: 'Alice',
        instrument: 'ukulele',
        sourceType: DiscoverySourceType.github,
        sourceName: 'GitHub',
        downloadUrl: 'https://a/2.cho',
      );
      final filtered = DiscoveryService.filterCandidates(
        const [c1, c2],
        const DiscoverySearchQuery(
          keyword: 'blue',
          artist: 'alice',
          instrument: 'ukulele',
          sourceFilter: DiscoverySourceType.github,
        ),
      );
      expect(filtered, const [c2]);
      expect(
        DiscoveryService.filterCandidates(
          const [c1, c2],
          const DiscoverySearchQuery(keyword: 'blue'),
        ).first,
        c2,
      );

      expect(DiscoveryService.normalizeSubfolder(''), '');
      expect(DiscoveryService.normalizeSubfolder(' / '), '');
      expect(
        DiscoveryService.suggestFileName(
          const DiscoveryCandidate(
            id: 'e',
            title: '   ',
            artist: '',
            instrument: 'any',
            sourceType: DiscoverySourceType.custom,
            sourceName: 'X',
            downloadUrl: 'https://a/b',
          ),
        ),
        'imported_song',
      );
      expect(
        DiscoveryService.suggestFileName(
          DiscoveryCandidate(
            id: 'l',
            title: 'A' * 120,
            artist: '',
            instrument: 'any',
            sourceType: DiscoverySourceType.custom,
            sourceName: 'X',
            downloadUrl: 'https://a/b',
          ),
        ).length,
        80,
      );

      final webStore = WebSongLibraryStore();
      webStore.mountDirectory(rootId: 'web://r', files: const {});
      final svc = DiscoveryService(
        sources: [customSrc],
        songStore: WebChordProSongStore(store: webStore),
        directUrlFetcher: customSrc.fetchDirectUrl,
      );
      final preview = await svc.loadPreview(
        const DiscoveryCandidate(
          id: 'direct_fallback',
          title: 'Song',
          artist: '',
          instrument: 'any',
          sourceType: DiscoverySourceType.ozbcoz,
          sourceName: 'Other',
          downloadUrl: 'https://example.org/song.cho',
        ),
      );
      await expectLater(
        () => svc.importSong(
          rootDirectory: 'web://r',
          subfolder: '',
          fileName: '   ',
          preview: preview,
        ),
        throwsA(isA<ChordProSaveException>()),
      );
      await expectLater(
        () => svc.importSong(
          rootDirectory: 'web://r',
          subfolder: '',
          fileName: 'bad/name',
          preview: preview,
        ),
        throwsA(isA<ChordProSaveException>()),
      );

      // Sources throwing DiscoveryException(corsBlocked) & generic errors degrade into warnings
      final mixedSvc = DiscoveryService(
        sources: [_CorsThrowingSource(), _GenericThrowingSource()],
        songStore: WebChordProSongStore(store: webStore),
        directUrlFetcher: customSrc.fetchDirectUrl,
      );
      final mixedRes = await mixedSvc.search(const DiscoverySearchQuery());
      expect(mixedRes.corsBlocked, isTrue);
      expect(mixedRes.warnings, hasLength(2));
    });

    test('TD-42/TD-43/TD-46: streaming size cap, OzBCoz search supplement & numeric entities, WebChordProSongStore path traversal', () async {
      // Streaming chunked overflow & Content-Length pre-check (TD-43)
      final streamingClient = _ChunkedFakeHttpClient();
      final discHttp = DiscoveryHttpClient(
        client: streamingClient,
        maxResponseBytes: 16,
        omitUserAgentHeader: false,
        rateLimiter: RequestRateLimiter(
          minInterval: Duration.zero,
          sleep: (_) async {},
        ),
      );
      await expectLater(
        () => discHttp.get(Uri.parse('https://example.org/declared-huge')),
        throwsA(
          isA<DiscoveryException>().having(
            (e) => e.code,
            'code',
            DiscoveryErrorCode.fileTooLarge,
          ),
        ),
      );
      await expectLater(
        () => discHttp.get(Uri.parse('https://example.org/stream-huge')),
        throwsA(
          isA<DiscoveryException>().having(
            (e) => e.code,
            'code',
            DiscoveryErrorCode.fileTooLarge,
          ),
        ),
      );
      await expectLater(
        () => discHttp.get(Uri.parse('https://example.org/stream-err')),
        throwsA(
          isA<DiscoveryException>().having(
            (e) => e.code,
            'code',
            DiscoveryErrorCode.networkError,
          ),
        ),
      );

      // OzBCoz search supplement for secondary categories + HTML numeric/named entities (TD-42)
      var searchCalls = 0;
      final ozMock = MockClient((request) async {
        final q = request.url.queryParameters;
        if (q.containsKey('search')) {
          searchCalls++;
          return http.Response(
            jsonEncode({
              'songs': [
                {
                  'id': 7777,
                  'title': 'Silent Night &#8217;26 &#x2014; Special &rsquo;Mix&hellip;',
                  'artist': 'Christmas &ndash; Choir',
                  'chordpro': 1,
                },
              ],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'songs': [
              {
                'id': 1594,
                'title': 'Abracadabra',
                'artist': 'Steve Miller Band',
                'chordpro': 1,
              },
            ],
          }),
          200,
        );
      });
      final ozCache = SharedPreferencesDiscoveryCacheRepository();
      final oz = OzBCozDiscoverySource(
        httpClient: DiscoveryHttpClient(
          client: ozMock,
          omitUserAgentHeader: false,
          rateLimiter: RequestRateLimiter(
            minInterval: Duration.zero,
            sleep: (_) async {},
          ),
        ),
        cacheRepository: ozCache,
      );
      // Searching for a song NOT in cat=99 triggers songs_ajax.php?search=...
      final xmas = await oz.fetchCatalog(
        instrument: 'guitar',
        keyword: 'Silent Night',
      );
      expect(searchCalls, 1);
      final silent = xmas.candidates.firstWhere((c) => c.id.endsWith(':7777'));
      expect(silent.title, 'Silent Night \u201926 \u2014 Special \u2019Mix\u2026');
      expect(silent.artist, 'Christmas \u2013 Choir');

      // Repeated search uses cached supplement without hitting network again
      await oz.fetchCatalog(instrument: 'ukulele', keyword: 'Silent Night');
      expect(searchCalls, 1);

      // Bare JSON array + invalid numeric entity &#0; + search supplement failure fallback
      final bare = OzBCozDiscoverySource.parseAjaxCatalogJson(
        jsonText: jsonEncode([
          {'id': 888, 'title': 'Bare &#0; Tune', 'artist': 'Folk', 'chordpro': 1},
        ]),
        instrument: 'guitar',
      );
      expect(bare.single.title, 'Bare &#0; Tune');
      final failingSearchOz = OzBCozDiscoverySource(
        httpClient: DiscoveryHttpClient(
          client: MockClient((req) async {
            if (req.url.queryParameters.containsKey('search')) {
              return http.Response('err', 500);
            }
            return http.Response(
              jsonEncode({
                'songs': [
                  {'id': 1, 'title': 'Existing', 'artist': 'A', 'chordpro': 1},
                ],
              }),
              200,
            );
          }),
          omitUserAgentHeader: false,
          rateLimiter: RequestRateLimiter(
            minInterval: Duration.zero,
            sleep: (_) async {},
          ),
        ),
        cacheRepository: SharedPreferencesDiscoveryCacheRepository(),
      );
      final fallbackSearchRes = await failingSearchOz.fetchCatalog(
        instrument: 'guitar',
        keyword: 'MissingSong',
      );
      expect(fallbackSearchRes.candidates, hasLength(1));

      // WebChordProSongStore rejects traversal relativeDirectory (TD-46)
      final webStore = WebSongLibraryStore();
      webStore.mountDirectory(rootId: 'web://lib', files: const {});
      final webSongStore = WebChordProSongStore(store: webStore);
      await expectLater(
        () => webSongStore.save(
          rootDirectory: 'web://lib',
          fileName: 'Test',
          text: '{title: Test}',
          relativeDirectory: '../escape',
          createSubfolders: true,
        ),
        throwsA(
          isA<ChordProSaveException>().having(
            (e) => e.code,
            'code',
            ChordProSaveErrorCode.outsideLibrary,
          ),
        ),
      );
    });

    test('TD-44: Backup & Restore v5 exports, validates, resolves conflicts, and rolls back customDiscoverySources', () async {
      final codec = BandMoleArchiveCodec();
      const src1 = CustomDiscoverySourceConfig(
        id: 'disc_1',
        name: 'Community Book',
        url: 'https://example.org/songs.json',
        kind: CustomSourceKind.jsonCatalog,
      );
      const src2 = CustomDiscoverySourceConfig(
        id: 'disc_2',
        name: 'Folk Repo',
        url: 'myband/folk-charts@main',
        kind: CustomSourceKind.githubRepo,
        enabled: false,
      );

      final bundle = DataTransferBundle(
        manifest: DataTransferManifest(
          createdAt: DateTime.utc(2026, 12, 24),
          entityTypes: const [DataTransferCategory.customDiscoverySources],
        ),
        customDiscoverySources: const [src1, src2],
      );
      final zipBytes = codec.encode(bundle);
      final decoded = codec.decode(zipBytes);
      expect(decoded.manifest.schemaVersion, 5);
      expect(decoded.customDiscoverySources, [src1, src2]);

      // v4 -> v5 migration adds empty customDiscoverySources cleanly
      final migrated = ArchiveMigrator().migrateToCurrent(
        schemaVersion: 4,
        payload: const <String, Object?>{'schemaVersion': 4},
      );
      expect(migrated['schemaVersion'], 5);
      expect(migrated['customDiscoverySources'], isEmpty);

      // Strict validation rejects bad kind, bad JSON URL, bad GitHub repo, missing file
      Uint8List buildArchiveWithDiscoveryJson(String jsonBody) {
        final archive = Archive();
        final manifestBytes = utf8.encode(
          jsonEncode({
            'format': 'bandmole-backup',
            'schemaVersion': 5,
            'createdAt': '2026-12-24T00:00:00Z',
            'entityTypes': ['customDiscoverySources'],
          }),
        );
        archive.addFile(
          ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
        );
        final payloadBytes = utf8.encode(jsonBody);
        archive.addFile(
          ArchiveFile(
            'data/discovery_sources.json',
            payloadBytes.length,
            payloadBytes,
          ),
        );
        return Uint8List.fromList(ZipEncoder().encode(archive));
      }

      for (final badJson in [
        '{}',
        '["not-an-obj"]',
        '[{"id":"a","name":"A","url":"https://a.com/x.json","kind":"bad_kind"}]',
        '[{"id":"a","name":"A","url":"ftp://bad","kind":"json_catalog"}]',
        '[{"id":"a","name":"A","url":"not-a-repo","kind":"github_repo"}]',
      ]) {
        expect(
          () => codec.decode(buildArchiveWithDiscoveryJson(badJson)),
          throwsA(isA<ArchiveValidationException>()),
        );
      }

      // Full SQLite v5 transaction export -> conflict -> overwrite & fallback rollback
      final tempDir = await Directory.systemTemp.createTemp('bandmole_td44_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final unifiedDb = BandMoleDatabase(
        databaseFactory: databaseFactoryFfi,
        databasePath: () async =>
            '${tempDir.path}${Platform.pathSeparator}bandmole.db',
      );
      addTearDown(unifiedDb.close);

      final sqliteDiscoveryRepo = SqliteDiscoveryCacheRepository.shared(
        openDatabase: () => unifiedDb.database,
      );
      await sqliteDiscoveryRepo.saveCustomSource(src1);

      final sqliteService = DataTransferService(
        gigRepository: SqliteGigRepository.shared(
          openDatabase: () => unifiedDb.database,
        ),
        favoritesRepository: SqliteChordChartFavoritesRepository.shared(
          openDatabase: () => unifiedDb.database,
        ),
        chordProPreferencesRepository:
            SqliteChordProPreferencesRepository.shared(
              openDatabase: () => unifiedDb.database,
              settingsRepository: SqliteAppSettingsRepository(
                openDatabase: () => unifiedDb.database,
              ),
            ),
        discoveryCacheRepository: sqliteDiscoveryRepo,
        appSettingsRepository: SqliteAppSettingsRepository(
          openDatabase: () => unifiedDb.database,
        ),
        fileGateway: _NoopTransferGateway(),
        unifiedDatabase: unifiedDb,
      );

      final snap = await sqliteService.loadExportSnapshot();
      expect(snap.customDiscoverySources, [src1]);
      final exported = sqliteService.encodeSelectedBundle(snap, snap.selectAll());
      final inspected = sqliteService.inspectArchiveBytes(exported);
      expect(inspected.customDiscoverySources, [src1]);

      // Identical source is skipped silently; modified source prompts and overwrites
      final identicalSummary = await sqliteService.executeImport(
        bundle: inspected,
        selection: inspected.selectAll(),
        resolveConflict: (_) async => fail('Should skip identical source'),
      );
      expect(identicalSummary.skippedCount, 1);

      final updatedSrc1 = src1.copyWith(url: 'https://example.org/v2.json');
      final modifiedBundle = DataTransferBundle(
        manifest: inspected.manifest,
        customDiscoverySources: [updatedSrc1, src2],
      );
      var prompted = 0;
      final overwriteSummary = await sqliteService.executeImport(
        bundle: modifiedBundle,
        selection: modifiedBundle.selectAll(),
        resolveConflict: (conflict) async {
          prompted++;
          expect(conflict.category, DataTransferCategory.customDiscoverySources);
          return ConflictDecision.overwrite;
        },
      );
      expect(prompted, 1);
      expect(overwriteSummary.overwrittenCount, 1);
      expect(overwriteSummary.importedCount, 1);
      final stored = await sqliteDiscoveryRepo.loadCustomSources();
      expect(stored, containsAll([updatedSrc1, src2]));

      // Fallback SharedPreferences rollback restores previous discovery sources on error
      final fallbackDiscoveryRepo = SharedPreferencesDiscoveryCacheRepository();
      await fallbackDiscoveryRepo.saveCustomSource(src1);
      final fallbackSettings = SharedPreferencesAppSettingsRepository();
      final fallbackService = DataTransferService(
        gigRepository: SharedPreferencesGigRepository(fallbackSettings),
        favoritesRepository: SharedPreferencesChordChartFavoritesRepository(),
        chordProPreferencesRepository:
            SharedPreferencesChordProPreferencesRepository(),
        discoveryCacheRepository: fallbackDiscoveryRepo,
        appSettingsRepository: fallbackSettings,
        fileGateway: _NoopTransferGateway(),
      );
      await expectLater(
        () => fallbackService.executeImport(
          bundle: modifiedBundle,
          selection: modifiedBundle.selectAll(),
          resolveConflict: (_) async => ConflictDecision.overwrite,
          onBeforeCommit: () async => throw StateError('abort'),
        ),
        throwsA(isA<StateError>()),
      );
      expect(await fallbackDiscoveryRepo.loadCustomSources(), [src1]);
    });
  });
}

class _ChunkedFakeHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    if (path == '/declared-huge') {
      return http.StreamedResponse(
        const Stream<List<int>>.empty(),
        200,
        contentLength: 999999,
      );
    }
    if (path == '/stream-huge') {
      return http.StreamedResponse(
        Stream<List<int>>.fromIterable([
          List<int>.filled(10, 65),
          List<int>.filled(10, 66),
        ]),
        200,
      );
    }
    if (path == '/stream-err') {
      return http.StreamedResponse(
        Stream<List<int>>.error(http.ClientException('broken pipe')),
        200,
      );
    }
    return http.StreamedResponse(const Stream<List<int>>.empty(), 404);
  }
}

class _NoopTransferGateway implements DataTransferFileGateway {
  @override
  Future<({String fileName, Uint8List bytes})?> pickArchiveBytes() async =>
      null;
  @override
  Future<List<ExportableSongEntry>> readLibrarySongs(
    String rootDirectory,
  ) async => const <ExportableSongEntry>[];
  @override
  Future<Uint8List?> readLocalSongBytes({
    required String rootDirectory,
    required String relativePath,
  }) async => null;
  @override
  Future<String?> saveArchiveBytes({
    required String suggestedFileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) async => null;
  @override
  Future<StagedSongImport> stageSongWrites({
    required String rootDirectory,
    required List<ExportableSongEntry> songsToWrite,
  }) async => _NoopStagedImport();
}

class _NoopStagedImport implements StagedSongImport {
  @override
  Future<void> commit() async {}
  @override
  Future<void> rollback() async {}
}

class _CorsThrowingSource implements ChordProDiscoverySource {
  @override
  DiscoverySourceType get sourceType => DiscoverySourceType.ozbcoz;
  @override
  String get displayName => 'CorsMock';
  @override
  Future<DiscoveryAdapterCatalogResult> fetchCatalog({
    String? instrument,
    String? keyword,
    bool forceRefresh = false,
  }) async => throw const DiscoveryException(DiscoveryErrorCode.corsBlocked);
  @override
  Future<({String text, Uint8List bytes})> fetchSongContent(
    DiscoveryCandidate candidate,
  ) async => throw UnimplementedError();
}

class _GenericThrowingSource implements ChordProDiscoverySource {
  @override
  DiscoverySourceType get sourceType => DiscoverySourceType.github;
  @override
  String get displayName => 'ErrMock';
  @override
  Future<DiscoveryAdapterCatalogResult> fetchCatalog({
    String? instrument,
    String? keyword,
    bool forceRefresh = false,
  }) async => throw StateError('boom');
  @override
  Future<({String text, Uint8List bytes})> fetchSongContent(
    DiscoveryCandidate candidate,
  ) async => throw UnimplementedError();
}
