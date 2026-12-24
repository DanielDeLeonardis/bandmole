import 'dart:convert';
import 'dart:io';

import 'package:bandmole/main.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/metadata/data/rate_limiter.dart';
import 'package:bandmole/src/features/song_discovery/data/discovery_http_client.dart';
import 'package:bandmole/src/features/song_discovery/presentation/providers/discovery_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/integration_test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Online ChordPro discovery searches mocked sources, previews, cleans portability issues, imports into subfolder, and opens in MainView',
    skip: Platform.isAndroid || Platform.isIOS,
    (tester) async {
      final tempDir = await Directory.systemTemp.createTemp(
        'bandmole_discovery_it_',
      );
      addTearDown(() => deleteDirectoryWithRetry(tempDir));
      final sep = Platform.pathSeparator;
      final songsDir = Directory('${tempDir.path}${sep}songs')
        ..createSync(recursive: true);

      SharedPreferences.setMockInitialValues({});
      final unifiedDb = createIsolatedBandMoleDb(tempDir);
      addTearDown(() => unifiedDb.close());
      final settingsRepo = SqliteAppSettingsRepository(
        openDatabase: () => unifiedDb.database,
      );
      await settingsRepo.setString('song_root_directory', songsDir.path);

      final mockClient = MockClient((request) async {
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
                  'id': 9001,
                  'title': 'Scarborough Fair',
                  'artist': 'Traditional',
                  'chordpro': 1,
                },
              ],
              'count': 2,
            }),
            200,
          );
        }
        if (url.contains('api.github.com/repos/')) {
          return http.Response(jsonEncode({'tree': <Object?>[]}), 200);
        }
        if (url.contains('get_pro.php?ID=9001')) {
          return http.Response.bytes(
            utf8.encode(
              '{title: Scarborough Fair}\n{artist: Traditional}\n[Am]Are you going to [G]Scarborough\u2019s Fair',
            ),
            200,
          );
        }
        return http.Response('not found', 404);
      });

      final discoveryHttp = DiscoveryHttpClient(
        client: mockClient,
        omitUserAgentHeader: false,
        rateLimiter: RequestRateLimiter(
          minInterval: Duration.zero,
          sleep: (_) async {},
        ),
        retrySleep: (_) async {},
      );

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bandMoleDatabaseProvider.overrideWithValue(unifiedDb),
            discoveryHttpClientProvider.overrideWithValue(discoveryHttp),
          ],
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open Find Songs Online from MainView top toolbar
      final discoverBtn = find.byKey(
        const ValueKey<String>('toolbar_discover_songs_button'),
      );
      await waitForFinder(tester, discoverBtn);
      await tester.tap(discoverBtn);
      await tester.pumpAndSettle();

      // Search & select candidate
      await tester.enterText(
        find.byKey(const ValueKey<String>('discover_keyword_input')),
        'Scarborough',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_search_button')),
      );
      await waitForFinder(
        tester,
        find.byKey(const ValueKey<String>('discover_candidate_0')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_candidate_0')),
      );
      await waitForFinder(
        tester,
        find.byKey(const ValueKey<String>('discover_hygiene_card')),
      );

      // Import into newly created subfolder "folk"
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_folder_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('+ Create new subfolder...').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('discover_new_subfolder_input')),
        'folk',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_import_button')),
      );
      await waitForFinder(
        tester,
        find.byKey(const ValueKey<String>('discover_open_song_button')),
      );

      final importedFile = File(
        '${songsDir.path}${sep}folk${sep}Scarborough Fair - Traditional.chopro',
      );
      expect(importedFile.existsSync(), isTrue);
      expect(importedFile.readAsStringSync(), contains("Scarborough's Fair"));

      // Click Open Song -> returns to MainView, refreshes song list & opens SongView
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_open_song_button')),
      );
      await tester.pumpAndSettle();
      await waitForFinder(
        tester,
        find.byKey(const ValueKey<String>('song_view_active')),
      );
      expect(find.textContaining('Scarborough'), findsWidgets);

      // Clean up UI before DB close
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}
