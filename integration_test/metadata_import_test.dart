import 'dart:io';

import 'package:bandmole/main.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_remote_source.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_lookup_service_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/integration_test_helpers.dart';

class _IntegrationMusicBrainzSource implements MetadataRemoteSource {
  bool offline = false;
  int calls = 0;

  @override
  Future<List<MetadataCandidate>> searchRecordings(
    MetadataQuery query, {
    int limit = 8,
  }) async {
    calls++;
    if (offline) throw const MetadataOfflineException('Network unavailable');
    return const [
      MetadataCandidate(
        recordingId: 'rec-mb-1',
        score: 99,
        metadata: SongMetadata(
          title: 'Blackbird (2018 Mix)',
          artist: 'The Beatles',
          album: 'The Beatles',
          year: '1968',
          duration: '2:18',
        ),
        releases: [
          MetadataReleaseOption(
            id: 'rel-1968',
            title: 'The Beatles',
            year: '1968',
            country: 'GB',
            status: 'Official',
            primaryType: 'Album',
          ),
          MetadataReleaseOption(
            id: 'rel-2018',
            title: 'The Beatles (50th Anniversary)',
            year: '2018',
            country: 'XW',
            status: 'Official',
            primaryType: 'Album',
          ),
          MetadataReleaseOption(
            id: 'rel-comp',
            title: 'The Beatles Greatest Hits',
            year: '2000',
            country: 'US',
            status: 'Official',
            primaryType: 'Album',
            secondaryTypes: ['Compilation'],
          ),
        ],
        selectedReleaseId: 'rel-1968',
      ),
    ];
  }

  @override
  Future<({List<String> composers, List<String> lyricists})> fetchWorkCredits(
    String recordingId,
  ) async {
    if (offline) throw const MetadataOfflineException('Network unavailable');
    return (
      composers: const ['John Lennon', 'Paul McCartney'],
      lyricists: const ['Paul McCartney', 'John Lennon'],
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Metadata import searches MusicBrainz with review, writes repeated directives, falls back to SQLite cache offline, and cancels safely',
    skip: Platform.isAndroid || Platform.isIOS,
    (tester) async {
      final tempDir = await Directory.systemTemp.createTemp('bandmole_meta_it');
      addTearDown(() => deleteDirectoryWithRetry(tempDir));
      final sep = Platform.pathSeparator;

      final songsDir = Directory('${tempDir.path}${sep}songs')
        ..createSync(recursive: true);
      final songFile = File(
        '${songsDir.path}${sep}The Beatles - Blackbird.chopro',
      );
      const initialContent =
          '{title: Blackbird}\n[G]Blackbird singing in the dead of night\n';
      songFile.writeAsStringSync(initialContent);

      SharedPreferences.setMockInitialValues({});

      final unifiedDb = createIsolatedBandMoleDb(tempDir);
      addTearDown(unifiedDb.close);
      final settings = SqliteAppSettingsRepository(
        openDatabase: () => unifiedDb.database,
      );
      await settings.setString('song_root_directory', songsDir.path);

      final remote = _IntegrationMusicBrainzSource();

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bandMoleDatabaseProvider.overrideWithValue(unifiedDb),
            metadataRemoteSourceProvider.overrideWithValue(remote),
          ],
          child: const MyApp(),
        ),
      );

      final songTile = find.byKey(ValueKey<String>('song:${songFile.path}'));
      await waitForFinder(tester, songTile);
      await tester.pumpAndSettle();

      // Select song in library.
      await tester.tap(songTile);
      await tester.pumpAndSettle();

      // Open Metadata Import from MainView.
      await tester.tap(find.byKey(const ValueKey<String>('main_open_metadata')));
      await tester.pumpAndSettle();

      // Search MusicBrainz, verify attribution & fill-missing-first default.
      await tester.tap(
        find.byKey(const ValueKey<String>('metadata_search_button')),
      );
      await waitForFinder(
        tester,
        find.byKey(const ValueKey<String>('metadata_attribution_banner')),
      );
      await tester.pumpAndSettle();
      expect(remote.calls, 1);

      // Apply selected metadata (existing title preserved, missing fields + repeated composers/lyricists written).
      await tester.tap(
        find.byKey(const ValueKey<String>('metadata_apply_button')),
      );
      // Wait for MainView._openMetadataImport() to finish saving, show the
      // confirmation SnackBar, and finish reloading the updated song before
      // reading the file from disk (avoids Windows ERROR_SHARING_VIOLATION).
      await waitForFinder(
        tester,
        find.byType(SnackBar),
        reason: 'Metadata applied confirmation SnackBar did not appear.',
      );
      await tester.pumpAndSettle();
      await waitUntil(
        tester,
        () async {
          try {
            return (await songFile.readAsString()).contains(
              '{artist: The Beatles}',
            );
          } on FileSystemException {
            return false;
          }
        },
        reason: 'Applied metadata was not written back to the song file.',
      );
      await tester.pumpAndSettle();

      final savedText = await readFileStringWithRetry(songFile);
      expect(savedText, contains('{title: Blackbird}'));
      expect(savedText, isNot(contains('2018 Mix')));
      expect(savedText, contains('{artist: The Beatles}'));
      expect(savedText, contains('{album: The Beatles}'));
      expect(savedText, contains('{year: 1968}'));
      expect(savedText, contains('{duration: 2:18}'));
      expect(savedText, contains('{composer: John Lennon}'));
      expect(savedText, contains('{composer: Paul McCartney}'));
      expect(savedText, contains('{lyricist: Paul McCartney}'));
      expect(savedText, contains('{lyricist: John Lennon}'));

      // Go offline, re-open metadata import, search again -> served from SQLite cache without remote call.
      remote.offline = true;
      await tester.tap(find.byKey(const ValueKey<String>('main_open_metadata')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('metadata_query_release')),
        '',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('metadata_search_button')),
      );
      await waitForFinder(
        tester,
        find.byKey(const ValueKey<String>('metadata_cached_badge')),
      );
      await tester.pumpAndSettle();
      expect(remote.calls, 1);

      // Cancel review -> song file stays untouched.
      await tester.tap(
        find.byKey(const ValueKey<String>('metadata_cancel_button')),
      );
      await tester.pumpAndSettle();
      expect(await readFileStringWithRetry(songFile), savedText);
    },
  );
}
