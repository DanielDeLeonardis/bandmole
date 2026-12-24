import 'dart:async';
import 'dart:convert';

import 'package:bandmole/src/features/chordpro_editor/data/web_chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_song_store_provider.dart';
import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/metadata/data/rate_limiter.dart';
import 'package:bandmole/src/features/preferences/presentation/views/preferences_view.dart';
import 'package:bandmole/src/features/song_discovery/data/discovery_http_client.dart';
import 'package:bandmole/src/features/song_discovery/data/sqlite_discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_cache_repository.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_discovery/presentation/providers/discovery_cache_provider.dart';
import 'package:bandmole/src/features/song_discovery/presentation/providers/discovery_providers.dart';
import 'package:bandmole/src/features/song_discovery/presentation/views/song_discovery_view.dart';
import 'package:bandmole/src/features/song_loader/data/song_file_picker.dart';
import 'package:bandmole/src/features/song_loader/data/song_repository_impl.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_file_reader.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_scanner_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_repository_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/web_song_library_store_provider.dart';
import 'package:bandmole/src/navigation/app_router.dart';
import 'package:bandmole/src/navigation/app_routes.dart';
import 'package:bandmole/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../helpers/test_app.dart';

void main() {
  String? copiedClipboard;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    copiedClipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedClipboard = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
  });

  DiscoveryHttpClient buildMockHttpClient({bool failNetwork = false}) {
    final mock = MockClient((request) async {
      if (failNetwork) {
        throw http.ClientException('XMLHttpRequest error');
      }
      final url = request.url.toString();
      if (url.contains('ozbcoz.com/Songs/songs_ajax.php')) {
        return http.Response(
          jsonEncode({
            'songs': [
              {
                'id': 1594,
                'title': 'Blackbird',
                'artist': 'The Beatles',
                'chordpro': 1,
              },
            ],
            'count': 1,
          }),
          200,
        );
      }
      if (url.contains('api.github.com/repos/')) {
        return http.Response(
          jsonEncode({
            'tree': [
              {'path': 'folk/Traditional - Greensleeves.cho', 'type': 'blob'},
            ],
          }),
          200,
        );
      }
      if (url.contains('direct_tune.pro')) {
        return http.Response.bytes(
          utf8.encode('[G]Direct [C]lyrics without title directive'),
          200,
        );
      }
      if (url.contains('get_pro.php') ||
          url.endsWith('.pro') ||
          url.endsWith('.cho')) {
        return http.Response.bytes(
          utf8.encode(
            '{title: Blackbird}\n{artist: The Beatles}\n[G]Blackbird singing\u2019 in the dead of night\r',
          ),
          200,
        );
      }
      return http.Response('not found', 404);
    });
    return DiscoveryHttpClient(
      client: mock,
      omitUserAgentHeader: true,
      rateLimiter: RequestRateLimiter(
        minInterval: Duration.zero,
        sleep: (_) async {},
      ),
      retrySleep: (_) async {},
    );
  }

  testWidgets(
    'SongDiscoveryView searches, previews formatted & raw, cleans portability issues, imports to new subfolder, handles overwrite, and imports direct URL',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final webStore = WebSongLibraryStore();
      webStore.mountDirectory(rootId: 'web://songs', files: const {});
      final songStore = WebChordProSongStore(store: webStore);

      final cache = SharedPreferencesDiscoveryCacheRepository();
      final httpClient = buildMockHttpClient();

      SongDiscoveryOutcome? returnedOutcome;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            discoveryHttpClientProvider.overrideWithValue(httpClient),
            discoveryCacheRepositoryProvider.overrideWithValue(cache),
            chordProSongStoreProvider.overrideWithValue(songStore),
          ],
          child: buildLocalizedMaterialApp(
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  returnedOutcome = await Navigator.of(context)
                      .push<SongDiscoveryOutcome>(
                        MaterialPageRoute<SongDiscoveryOutcome>(
                          builder: (_) => const SongDiscoveryView(
                            request: SongDiscoveryRequest(
                              rootDirectory: 'web://songs',
                              existingSubfolders: ['acoustic'],
                            ),
                          ),
                        ),
                      );
                },
                child: const Text('Launch Discover'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Launch Discover'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_empty_prompt')),
        findsOneWidget,
      );

      // Exercise instrument & source dropdowns + refresh button + Ctrl+F
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_instrument_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guitar').last);
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('discover_source_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('OzBCoz').last);
      await tester.pumpAndSettle();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      // Search for "Blackbird"
      await tester.enterText(
        find.byKey(const ValueKey<String>('discover_keyword_input')),
        'Blackbird',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_refresh_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_candidate_0')),
        findsOneWidget,
      );

      // Select candidate -> loads formatted preview + hygiene card
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_candidate_0')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_hygiene_card')),
        findsOneWidget,
      );
      // Toggle clean checkbox off & back on
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_clean_checkbox')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_clean_checkbox')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_attribution_text')),
        findsOneWidget,
      );

      // Copy source URL & toggle Raw Source preview
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_copy_url_button')),
      );
      await tester.pump();
      expect(copiedClipboard, contains('ozbcoz.com'));

      await tester.tap(
        find.byKey(const ValueKey<String>('discover_preview_raw')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_raw_preview_text')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_preview_formatted')),
      );
      await tester.pumpAndSettle();

      // Create new subfolder & import
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_folder_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('+ Create new subfolder...').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('discover_new_subfolder_input')),
        'rock/classic',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_import_success')),
        findsOneWidget,
      );

      expect(
        webStore.containsFile(
          'web://songs',
          'rock/classic/Blackbird - The Beatles.chopro',
        ),
        isTrue,
      );
      final savedFile = webStore.songFileFor(
        'web://songs',
        'rock/classic/Blackbird - The Beatles.chopro',
      );
      final savedBytes = webStore.readBytes(savedFile.path);
      expect(utf8.decode(savedBytes!), contains("singing'"));

      // Re-importing same file opens overwrite dialog -> test Cancel, Rename, then Overwrite
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_overwrite_dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_overwrite_cancel')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_overwrite_rename')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_overwrite_confirm')),
      );
      await tester.pumpAndSettle();

      // Invalid filename surfaces discover_import_error
      await tester.enterText(
        find.byKey(const ValueKey<String>('discover_filename_input')),
        '   ',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_import_error')),
        findsOneWidget,
      );

      // Import invalid direct URL shows discover_preview_error
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_url_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('discover_import_url_input')),
        'ftp://bad.example/file.pro',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_url_confirm')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_preview_error')),
        findsOneWidget,
      );

      // Import direct URL flow
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_url_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('discover_import_url_input')),
        'https://example.org/songs/direct_tune.pro',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_url_confirm')),
      );
      await tester.pumpAndSettle();
      expect(find.text('direct tune'), findsWidgets);

      // Re-import & click Open Song to return outcome
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_open_song_button')),
      );
      await tester.pumpAndSettle();
      expect(returnedOutcome?.action, SongDiscoveryFollowUp.openSong);
      expect(
        returnedOutcome?.importedFile.displayPath,
        'rock/classic/direct tune.chopro',
      );
    },
  );

  testWidgets(
    'SongDiscoveryView handles narrow viewports (320px, 640x360), no-library notice, CORS/offline banners, and DiscoveryPreferencesCard CRUD',
    (tester) async {
      final cache = SharedPreferencesDiscoveryCacheRepository();
      final failingClient = buildMockHttpClient(failNetwork: true);

      // Narrow 320px layout with no library + failing CORS request
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            discoveryHttpClientProvider.overrideWithValue(failingClient),
            discoveryCacheRepositoryProvider.overrideWithValue(cache),
          ],
          child: buildLocalizedMaterialApp(
            home: const SongDiscoveryView(
              request: SongDiscoveryRequest(rootDirectory: null),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('discover_search_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_cors_banner')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Landscape 640x360 narrow preview + Back to results
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(640, 360));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            discoveryHttpClientProvider.overrideWithValue(buildMockHttpClient()),
            discoveryCacheRepositoryProvider.overrideWithValue(cache),
          ],
          child: buildLocalizedMaterialApp(
            home: const SongDiscoveryView(
              request: SongDiscoveryRequest(rootDirectory: null),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_search_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_candidate_0')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_no_library_notice')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_back_to_results')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // PreferenceView Online Discovery card: add, toggle, delete custom source, clear cache
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            discoveryCacheRepositoryProvider.overrideWithValue(cache),
          ],
          child: buildLocalizedMaterialApp(home: const PreferenceView()),
        ),
      );
      await tester.pumpAndSettle();

      final prefScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('pref_discovery_add_button')),
        200,
        scrollable: prefScroll,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_add_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('pref_discovery_name_input')),
        'Folk Archive',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('pref_discovery_url_input')),
        'https://github.com/myband/folk-archive',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_kind_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('GitHub Repository').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_add_confirm')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Folk Archive'), findsOneWidget);

      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pumpAndSettle();
      expect(find.text('Folk Archive'), findsNothing);

      final clearBtn = find.byKey(
        const ValueKey<String>('pref_discovery_clear_cache'),
      );
      await tester.ensureVisible(clearBtn);
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();

      // Verify /discover route resolves & MainView toolbar + overflow open SongDiscoveryView
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      final webStore = WebSongLibraryStore();
      webStore.mountDirectory(
        rootId: 'web://songs',
        files: {
          'rock/existing.chopro': Uint8List.fromList(
            utf8.encode('{title: Existing}\n[G]Hello'),
          ),
        },
      );
      SharedPreferences.setMockInitialValues({
        'song_root_directory': 'web://songs',
      });
      await cache.putCatalog('ozbcoz:ajax:catalog', const [
        DiscoveryCandidate(
          id: 'cached_1',
          title: 'Cached Folk Song',
          artist: 'Trad',
          instrument: 'guitar',
          sourceType: DiscoverySourceType.ozbcoz,
          sourceName: 'OzBCoz',
          downloadUrl: 'https://ozbcoz.com/Songs/cp/files/cached.pro',
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            discoveryHttpClientProvider.overrideWithValue(buildMockHttpClient()),
            discoveryCacheRepositoryProvider.overrideWithValue(cache),
            chordProSongStoreProvider.overrideWithValue(
              WebChordProSongStore(store: webStore),
            ),
            webSongLibraryStoreProvider.overrideWithValue(webStore),
            songLibraryScannerProvider.overrideWithValue(
              WebSongLibraryScanner(store: webStore),
            ),
            songRepositoryProvider.overrideWithValue(
              SongRepositoryImpl(
                picker: _NoopFilePicker(),
                fileReader: WebSongFileReader(store: webStore),
              ),
            ),
          ],
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Wide toolbar Find Songs Online button opens /discover
      await tester.tap(
        find.byKey(const ValueKey<String>('toolbar_discover_songs_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Find ChordPro Songs Online'), findsOneWidget);

      // Search & open candidate & import & click Open in Editor
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_search_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_candidate_0')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_open_editor_button')),
      );
      await tester.pumpAndSettle();

      // Close editor via Esc & test narrow overflow menu Find Songs Online
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(480, 800));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('main_toolbar_overflow_menu')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find songs online'));
      await tester.pumpAndSettle();
      expect(find.text('Find ChordPro Songs Online'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final router = container.read(appRouterProvider);
      expect(router.namedLocation(AppRoutes.discover), '/discover');
    },
  );

  testWidgets(
    'SongDiscoveryView & DiscoveryPreferencesCard cover offline cache banner, narrow error back button, search/import errors, dialog cancel/submit, and Cmd+F',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(480, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // Seed stale cached catalog + failing HTTP client -> offline cache banner
      final cache = SharedPreferencesDiscoveryCacheRepository(
        now: () => DateTime.utc(2020, 1, 1),
      );
      await cache.putCatalog('ozbcoz:ajax:catalog', const [
        DiscoveryCandidate(
          id: 'stale_1',
          title: 'Stale Cached Song',
          artist: 'Old Band',
          instrument: 'guitar',
          sourceType: DiscoverySourceType.ozbcoz,
          sourceName: 'OzBCoz',
          downloadUrl: 'https://ozbcoz.com/Songs/cp/files/stale.pro',
        ),
      ]);
      final currentCache = SharedPreferencesDiscoveryCacheRepository(
        now: () => DateTime.utc(2026, 12, 24),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            discoveryHttpClientProvider.overrideWithValue(
              buildMockHttpClient(failNetwork: true),
            ),
            discoveryCacheRepositoryProvider.overrideWithValue(currentCache),
          ],
          child: buildLocalizedMaterialApp(
            home: const SongDiscoveryView(
              request: SongDiscoveryRequest(
                rootDirectory: 'web://songs',
                existingSubfolders: ['acoustic'],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Cmd+F + keyword & artist onSubmitted
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('discover_artist_input')),
        'Old Band',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_offline_banner')),
        findsOneWidget,
      );

      // Tap stale candidate -> network fails -> narrow preview error + Back to results
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_candidate_0')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_preview_error')),
        findsOneWidget,
      );
      await tester.tap(find.text('Back to results'));
      await tester.pumpAndSettle();

      // Open Import URL dialog: test Cancel, then test onSubmitted
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_url_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_url_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('discover_import_url_input')),
        'https://example.org/fail.pro',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_preview_error')),
        findsOneWidget,
      );
      await tester.tap(find.text('Back to results'));
      await tester.pumpAndSettle();

      // Wide layout: keyword onSubmitted returning 0 results + existing folder import error
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            discoveryHttpClientProvider.overrideWithValue(buildMockHttpClient()),
            discoveryCacheRepositoryProvider.overrideWithValue(currentCache),
            chordProSongStoreProvider.overrideWithValue(_ThrowingSongStore()),
          ],
          child: buildLocalizedMaterialApp(
            home: const SongDiscoveryView(
              request: SongDiscoveryRequest(
                rootDirectory: 'web://songs',
                existingSubfolders: ['acoustic'],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('discover_keyword_input')),
        'zzzz_no_match',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_no_results')),
        findsOneWidget,
      );

      // Search Blackbird, pick existing subfolder 'acoustic', hit generic store error
      await tester.enterText(
        find.byKey(const ValueKey<String>('discover_keyword_input')),
        'Blackbird',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_candidate_0')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_folder_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('acoustic').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('discover_import_error')),
        findsOneWidget,
      );

      // DiscoveryPreferencesCard add dialog: inline validation (TD-41) + Cancel
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            discoveryCacheRepositoryProvider.overrideWithValue(currentCache),
          ],
          child: buildLocalizedMaterialApp(home: const PreferenceView()),
        ),
      );
      await tester.pumpAndSettle();
      final prefScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('pref_discovery_add_button')),
        200,
        scrollable: prefScroll,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_add_button')),
      );
      await tester.pumpAndSettle();

      // Empty name -> validation error
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_add_confirm')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('pref_discovery_dialog_error')),
        findsOneWidget,
      );
      // Name present, empty URL -> validation error
      await tester.enterText(
        find.byKey(const ValueKey<String>('pref_discovery_name_input')),
        'Test Book',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_add_confirm')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('pref_discovery_dialog_error')),
        findsOneWidget,
      );
      // Invalid JSON catalog URL -> validation error
      await tester.enterText(
        find.byKey(const ValueKey<String>('pref_discovery_url_input')),
        'not-a-valid-url',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_add_confirm')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('pref_discovery_dialog_error')),
        findsOneWidget,
      );
      // Switch to GitHub Repo with invalid repo spec -> validation error
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_kind_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('GitHub Repository').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_add_confirm')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('pref_discovery_dialog_error')),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'TD-39/TD-40/TD-41/TD-45: stale async preview guard, live filter re-search, session subfolder retention, and localized error codes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final slowCompleter = Completer<http.Response>();
      final mockClient = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('ozbcoz.com/Songs/songs_ajax.php')) {
          return http.Response(
            jsonEncode({
              'songs': [
                {
                  'id': 1,
                  'title': 'Alpha Slow Song',
                  'artist': 'Artist One',
                  'chordpro': 1,
                },
                {
                  'id': 2,
                  'title': 'Beta Fast Song',
                  'artist': 'Artist Two',
                  'chordpro': 1,
                },
              ],
            }),
            200,
          );
        }
        if (url.contains('api.github.com/repos/')) {
          return http.Response(jsonEncode({'tree': <Object?>[]}), 200);
        }
        if (url.contains('ID=1')) {
          return slowCompleter.future;
        }
        if (url.contains('ID=2')) {
          return http.Response.bytes(
            utf8.encode('{title: Beta Fast Song}\n[G]Fast wins'),
            200,
          );
        }
        if (url.contains('rate-limited')) {
          return http.Response('slow', 429);
        }
        if (url.contains('missing-song')) {
          return http.Response('nope', 404);
        }
        if (url.contains('cors-blocked')) {
          throw http.ClientException('XMLHttpRequest CORS failure');
        }
        if (url.contains('server-error')) {
          return http.Response('boom', 500);
        }
        if (url.contains('huge-song')) {
          return http.Response('x' * (1024 * 1024 + 5), 200);
        }
        return http.Response('nope', 404);
      });

      final webStore = WebSongLibraryStore();
      webStore.mountDirectory(rootId: 'web://songs', files: const {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            discoveryHttpClientProvider.overrideWithValue(
              DiscoveryHttpClient(
                client: mockClient,
                omitUserAgentHeader: true,
                rateLimiter: RequestRateLimiter(
                  minInterval: Duration.zero,
                  sleep: (_) async {},
                ),
                retrySleep: (_) async {},
              ),
            ),
            chordProSongStoreProvider.overrideWithValue(
              WebChordProSongStore(store: webStore),
            ),
          ],
          child: buildLocalizedMaterialApp(
            home: const SongDiscoveryView(
              request: SongDiscoveryRequest(rootDirectory: 'web://songs'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Search & click Alpha (slow) then Beta (fast)
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_search_button')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('discover_candidate_0')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_candidate_1')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Fast wins'), findsOneWidget);

      // Now resolve slow Alpha late -> must NOT overwrite Beta preview!
      slowCompleter.complete(
        http.Response.bytes(
          utf8.encode('{title: Alpha Slow Song}\n[C]Stale alpha lyrics'),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Fast wins'), findsOneWidget);
      expect(find.textContaining('Stale alpha lyrics'), findsNothing);

      // TD-41: changing Instrument & Source dropdowns auto re-filter without pressing Search
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_instrument_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ukulele').last);
      await tester.pumpAndSettle();
      expect(find.text('Ukulele'), findsWidgets);

      await tester.tap(
        find.byKey(const ValueKey<String>('discover_source_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('OzBCoz').last);
      await tester.pumpAndSettle();

      // TD-45: direct URL errors map to localized error messages across all DiscoveryErrorCodes
      for (final badUrl in [
        'https://example.org/rate-limited.pro',
        'https://example.org/missing-song.pro',
        'https://example.org/cors-blocked.pro',
        'https://example.org/server-error.pro',
        'https://example.org/huge-song.pro',
        'ftp://bad-scheme',
      ]) {
        await tester.tap(
          find.byKey(const ValueKey<String>('discover_import_url_button')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey<String>('discover_import_url_input')),
          badUrl,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('discover_import_url_confirm')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('discover_preview_error')),
          findsOneWidget,
          reason: 'Expected localized preview error for $badUrl',
        );
      }

      // TD-41: DiscoveryPreferencesCard error handling & dataTransferImportRevisionProvider reload
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      final flakyRepo = _FlakyDiscoveryCacheRepository();
      final container = ProviderContainer(
        overrides: [
          discoveryCacheRepositoryProvider.overrideWithValue(flakyRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: buildLocalizedMaterialApp(home: const PreferenceView()),
        ),
      );
      await tester.pumpAndSettle();
      final prefScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('pref_discovery_clear_cache')),
        200,
        scrollable: prefScroll,
      );
      // Initial load threw -> error text visible
      expect(
        find.byKey(const ValueKey<String>('pref_discovery_error')),
        findsOneWidget,
      );

      // Clear cache throws -> error text remains visible
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_clear_cache')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('pref_discovery_error')),
        findsOneWidget,
      );

      // Allow loads, fail writes -> test save/toggle/delete error paths + revision bump reload
      flakyRepo.failLoad = false;
      flakyRepo.sources.add(
        const CustomDiscoverySourceConfig(
          id: 'flaky_1',
          name: 'Flaky Source',
          url: 'https://example.org/flaky.json',
          kind: CustomSourceKind.jsonCatalog,
        ),
      );
      container.read(dataTransferImportRevisionProvider.notifier).bump();
      await tester.pumpAndSettle();
      expect(find.text('Flaky Source'), findsOneWidget);

      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('pref_discovery_error')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_delete_flaky_1')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('pref_discovery_error')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_add_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('pref_discovery_name_input')),
        'Will Fail Save',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('pref_discovery_url_input')),
        'https://example.org/ok.json',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('pref_discovery_add_confirm')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('pref_discovery_error')),
        findsOneWidget,
      );
    },
  );
}

class _FlakyDiscoveryCacheRepository implements DiscoveryCacheRepository {
  bool failLoad = true;
  final List<CustomDiscoverySourceConfig> sources =
      <CustomDiscoverySourceConfig>[];

  @override
  Future<void> clearCache() async => throw StateError('clear failed');

  @override
  Future<void> deleteCustomSource(String id) async =>
      throw StateError('delete failed');

  @override
  Future<DiscoveryCachedCatalog?> getCatalog(String cacheKey) async => null;

  @override
  Future<List<CustomDiscoverySourceConfig>> loadCustomSources() async {
    if (failLoad) throw StateError('load failed');
    return List<CustomDiscoverySourceConfig>.unmodifiable(sources);
  }

  @override
  Future<void> putCatalog(
    String cacheKey,
    List<DiscoveryCandidate> candidates, {
    String? etag,
  }) async {}

  @override
  Future<void> saveCustomSource(CustomDiscoverySourceConfig source) async =>
      throw StateError('save failed');
}

class _ThrowingSongStore implements ChordProSongStore {
  @override
  Future<SongFile> save({
    required String rootDirectory,
    required String fileName,
    required String text,
    SongFile? sourceFile,
    String? relativeDirectory,
    bool createSubfolders = false,
    bool overwrite = false,
    bool preservePlainText = false,
  }) async {
    throw StateError('disk error');
  }
}

class _NoopFilePicker implements SongFilePicker {
  @override
  Future<SongFile?> pickSongFile() async => null;
}
