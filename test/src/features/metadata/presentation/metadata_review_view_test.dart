import 'dart:async';

import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_song_store_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_cache_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_service.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_remote_source.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_cache_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_lookup_service_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/views/metadata_review_view.dart';
import 'package:bandmole/src/features/preferences/presentation/views/preferences_view.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_repository.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_scanner_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_repository_provider.dart';
import 'package:bandmole/src/navigation/app_router.dart';
import 'package:bandmole/src/navigation/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../helpers/test_app.dart';

class _StubRemoteSource implements MetadataRemoteSource {
  _StubRemoteSource({
    this.candidates = const <MetadataCandidate>[],
    this.creditsById = const <String, ({List<String> composers, List<String> lyricists})>{},
    this.error,
  });

  List<MetadataCandidate> candidates;
  final Map<String, ({List<String> composers, List<String> lyricists})> creditsById;
  Object? error;
  int searchCalls = 0;

  @override
  Future<List<MetadataCandidate>> searchRecordings(
    MetadataQuery query, {
    int limit = 8,
  }) async {
    searchCalls++;
    if (error != null) throw error!;
    return candidates;
  }

  @override
  Future<({List<String> composers, List<String> lyricists})> fetchWorkCredits(
    String recordingId,
  ) async {
    return creditsById[recordingId] ??
        (composers: const <String>[], lyricists: const <String>[]);
  }
}

class _MemoryCache implements MetadataCacheRepository {
  final Map<String, CachedMetadataEntry> store = <String, CachedMetadataEntry>{};
  final Map<String, CachedWorkCreditsEntry> credits =
      <String, CachedWorkCreditsEntry>{};

  @override
  Future<void> clear() async {
    store.clear();
    credits.clear();
  }

  @override
  Future<CachedMetadataEntry?> get(String cacheKey) async => store[cacheKey];

  @override
  Future<void> put(
    String cacheKey,
    List<MetadataCandidate> candidates, {
    DateTime? cachedAt,
  }) async {
    store[cacheKey] = CachedMetadataEntry(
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
  }) async {}
}

class _MemoryEditorPrefs implements ChordProPreferencesRepository {
  final List<String> palette = <String>['C', 'G', 'Am'];

  @override
  Future<void> addGlobalCustomDirective(String name) async {}

  @override
  Future<bool> isHintDismissed() async => true;

  @override
  Future<List<String>> loadGlobalCustomDirectives() async => const <String>[];

  @override
  Future<void> removeGlobalCustomDirective(String name) async {}

  @override
  Future<List<String>> loadChordPalette() async => List<String>.from(palette);

  @override
  Future<void> addChordToPalette(String chord) async {
    if (!palette.contains(chord)) palette.add(chord);
  }

  @override
  Future<void> removeChordFromPalette(String chord) async {
    palette.remove(chord);
  }

  @override
  Future<void> setHintDismissed(bool dismissed) async {}
}

class _DummyStore implements ChordProSongStore {
  String? savedText;
  Object? saveError;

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
    if (saveError != null) throw saveError!;
    savedText = text;
    return sourceFile ?? SongFile(path: '$rootDirectory/$fileName.chopro');
  }
}

class _FakeScanner implements SongLibraryScanner {
  _FakeScanner(this.songs);

  final List<SongFile> songs;

  @override
  Future<SongLibraryScanResult> scan(String rootDirectory) async =>
      SongLibraryScanResult(songs: songs);
}

class _FakeSongRepo implements SongRepository {
  _FakeSongRepo(this.songText);

  String songText;

  @override
  Future<Song> loadSong(SongFile file) async =>
      Song(file: file, text: songText, isMalformed: false);

  @override
  Future<SongFile?> pickSongFile() async => null;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('fills missing fields by default, allows release selection and explicit overwrite, and displays attribution', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final remote = _StubRemoteSource(
      candidates: const [
        MetadataCandidate(
          recordingId: 'rec-1',
          score: 97,
          metadata: SongMetadata(
            title: 'Yesterday (Remastered)',
            artist: 'The Beatles',
            album: 'Help!',
            year: '1965',
            duration: '2:05',
          ),
          releases: [
            MetadataReleaseOption(
              id: 'r1',
              title: 'Help!',
              year: '1965',
              country: 'GB',
              status: 'Official',
            ),
            MetadataReleaseOption(
              id: 'r2',
              title: 'Yesterday and Today',
              year: '1966',
              country: 'US',
              status: 'Official',
            ),
          ],
          selectedReleaseId: 'r1',
        ),
      ],
      creditsById: const {
        'rec-1': (
          composers: ['John Lennon', 'Paul McCartney'],
          lyricists: ['Paul McCartney'],
        ),
      },
    );
    final cache = _MemoryCache();
    MetadataReviewOutcome? outcome;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          metadataCacheRepositoryProvider.overrideWithValue(cache),
          metadataLookupServiceProvider.overrideWithValue(
            MetadataLookupService(remoteSource: remote, cacheRepository: cache),
          ),
        ],
        child: buildLocalizedMaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  outcome = await Navigator.of(context).push<MetadataReviewOutcome>(
                    MaterialPageRoute<MetadataReviewOutcome>(
                      builder: (_) => const MetadataReviewView(
                        request: MetadataReviewRequest(
                          chordProText: '{title: Existing Title}\n[G]Yesterday',
                          filePath: 'songs/The Beatles - Yesterday.chopro',
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Filename matching pre-filled artist while keeping existing title.
    final titleQuery = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('metadata_query_title')),
    );
    final artistQuery = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('metadata_query_artist')),
    );
    expect(titleQuery.controller?.text, 'Existing Title');
    expect(artistQuery.controller?.text, 'The Beatles');

    // Run MusicBrainz search.
    await tester.tap(find.byKey(const ValueKey<String>('metadata_search_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('metadata_attribution_banner')), findsOneWidget);
    expect(find.textContaining('MusicBrainz'), findsWidgets);

    // Existing title is unchecked by default; missing artist is checked.
    final titleCheckbox = tester.widget<Checkbox>(
      find.byKey(const ValueKey<String>('metadata_field_checkbox_title')),
    );
    final artistCheckbox = tester.widget<Checkbox>(
      find.byKey(const ValueKey<String>('metadata_field_checkbox_artist')),
    );
    expect(titleCheckbox.value, isFalse);
    expect(artistCheckbox.value, isTrue);

    // Edit artist manually, then switch release dropdown -> manual artist edit is preserved while album/year update!
    await tester.enterText(
      find.byKey(const ValueKey<String>('metadata_field_input_artist')),
      'Beatles (Custom)',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('metadata_release_selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Yesterday and Today').last);
    await tester.pumpAndSettle();

    final albumInput = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('metadata_field_input_album')),
    );
    final artistInput = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('metadata_field_input_artist')),
    );
    expect(albumInput.controller?.text, 'Yesterday and Today');
    expect(artistInput.controller?.text, 'Beatles (Custom)');

    // Apply selected fields (preserving Existing Title and manual Artist edit, adding repeated composers).
    await tester.tap(find.byKey(const ValueKey<String>('metadata_apply_button')));
    await tester.pumpAndSettle();

    expect(outcome, isNotNull);
    expect(outcome!.usedMusicBrainz, isTrue);
    expect(outcome!.updatedChordProText, contains('{title: Existing Title}'));
    expect(outcome!.updatedChordProText, contains('{artist: Beatles (Custom)}'));
    expect(outcome!.updatedChordProText, contains('{album: Yesterday and Today}'));
    expect(outcome!.updatedChordProText, contains('{year: 1966}'));
    expect(outcome!.updatedChordProText, contains('{composer: John Lennon}'));
    expect(outcome!.updatedChordProText, contains('{composer: Paul McCartney}'));
    expect(outcome!.updatedChordProText, contains('{lyricist: Paul McCartney}'));
  });

  testWidgets('supports offline manual editing, no-match preference, and cancel leaving song untouched', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final remote = _StubRemoteSource(
      error: const MetadataOfflineException('offline'),
    );
    final cache = _MemoryCache();
    MetadataReviewOutcome? outcome;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          metadataCacheRepositoryProvider.overrideWithValue(cache),
          metadataLookupServiceProvider.overrideWithValue(
            MetadataLookupService(remoteSource: remote, cacheRepository: cache),
          ),
        ],
        child: buildLocalizedMaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                outcome = await Navigator.of(context).push<MetadataReviewOutcome>(
                  MaterialPageRoute<MetadataReviewOutcome>(
                    builder: (_) => const MetadataReviewView(
                      request: MetadataReviewRequest(
                        chordProText: '[C]Lyrics only',
                        filePath: 'My Artist - My Song.chopro',
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Launch'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Launch'));
    await tester.pumpAndSettle();

    // Offline search surfaces notice without crashing.
    await tester.tap(find.byKey(const ValueKey<String>('metadata_search_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('metadata_offline_banner')), findsOneWidget);

    // Switch to narrow Review tab and enter manual artist, then cancel.
    await tester.tap(find.text('Review Changes'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('metadata_field_input_artist')),
      'Manual Artist',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('metadata_cancel_button')));
    await tester.pumpAndSettle();
    expect(outcome, isNull);
  });

  testWidgets('blocks manual edit when no-match preference is showMessageOnly and supports Preferences UI', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final cache = _MemoryCache();
    await cache.put('k', const []);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          metadataCacheRepositoryProvider.overrideWithValue(cache),
        ],
        child: buildLocalizedMaterialApp(home: const PreferenceView()),
      ),
    );
    await tester.pumpAndSettle();

    // Verify simplified dark mode switch is displayed (not raw enum names).
    expect(
      find.byKey(const ValueKey<String>('pref_dark_mode_switch')),
      findsOneWidget,
    );
    expect(find.text('Dark mode'), findsOneWidget);
    expect(find.text('AppTheme.dark'), findsNothing);

    // Toggle metadata preferences and clear cache.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('pref_metadata_filename_matching')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('pref_metadata_filename_matching')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('pref_metadata_filename_matching')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('pref_metadata_filename_matching')),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('pref_metadata_auto_lookup')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('pref_metadata_auto_lookup')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('pref_metadata_clear_cache')),
      200,
    );

    final releaseDropdown = find.byKey(
      const ValueKey<String>('pref_metadata_release_selection'),
    );
    await tester.ensureVisible(releaseDropdown);
    await tester.pumpAndSettle();
    await tester.tap(releaseDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Automatically pick earliest release').last);
    await tester.pumpAndSettle();

    final noMatchDropdown = find.byKey(
      const ValueKey<String>('pref_metadata_no_match_behavior'),
    );
    await tester.ensureVisible(noMatchDropdown);
    await tester.pumpAndSettle();
    await tester.tap(noMatchDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show no-match message only').last);
    await tester.pumpAndSettle();

    final clearCacheButton = find.byKey(
      const ValueKey<String>('pref_metadata_clear_cache'),
    );
    await tester.ensureVisible(clearCacheButton);
    await tester.pumpAndSettle();
    await tester.tap(clearCacheButton);
    await tester.pumpAndSettle();
    expect(cache.store, isEmpty);
    expect(find.text('Metadata lookup cache cleared.'), findsOneWidget);

    // Now open MetadataReviewView with no-match remote and verify auto-lookup + disabled manual edit.
    final remote = _StubRemoteSource(candidates: const []);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          metadataCacheRepositoryProvider.overrideWithValue(cache),
          metadataLookupServiceProvider.overrideWithValue(
            MetadataLookupService(remoteSource: remote, cacheRepository: cache),
          ),
        ],
        child: buildLocalizedMaterialApp(
          home: const MetadataReviewView(
            request: MetadataReviewRequest(
              chordProText: '[G]Unknown song',
              filePath: 'Unknown - Track.chopro',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(remote.searchCalls, 1);
    expect(find.byKey(const ValueKey<String>('metadata_no_match_banner')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('metadata_manual_disabled_view')), findsOneWidget);
  });

  testWidgets('supports overwrite toggle, candidate switching, refresh, fill-from-filename, and error banner', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final remote = _StubRemoteSource(
      candidates: const [
        MetadataCandidate(
          recordingId: 'rec-a',
          score: 90,
          metadata: SongMetadata(
            title: 'Song A',
            artist: 'Artist A',
            album: 'Album A',
            year: '1990',
          ),
        ),
        MetadataCandidate(
          recordingId: 'rec-b',
          score: 82,
          metadata: SongMetadata(
            title: 'Song B',
            artist: 'Artist B',
            album: 'Album B',
            year: '1992',
          ),
        ),
      ],
      creditsById: const {
        'rec-b': (
          composers: ['Composer B'],
          lyricists: ['Lyricist B'],
        ),
      },
    );
    final cache = _MemoryCache();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          metadataCacheRepositoryProvider.overrideWithValue(cache),
          metadataLookupServiceProvider.overrideWithValue(
            MetadataLookupService(remoteSource: remote, cacheRepository: cache),
          ),
        ],
        child: buildLocalizedMaterialApp(
          home: const MetadataReviewView(
            request: MetadataReviewRequest(
              chordProText: '{title: Existing}\n[C]Lyrics',
              filePath: 'Artist B - Song B.chopro',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Clear title query and restore via Fill from filename.
    await tester.enterText(
      find.byKey(const ValueKey<String>('metadata_query_title')),
      '',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('metadata_fill_filename_button')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('metadata_query_title')),
          )
          .controller
          ?.text,
      'Existing',
    );

    // Search and switch to second candidate (enriches credits).
    await tester.tap(find.byKey(const ValueKey<String>('metadata_search_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('metadata_candidate_1')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('metadata_field_input_composer')),
          )
          .controller
          ?.text,
      'Composer B',
    );

    // Toggle overwrite-all on, then reset to missing-fields-only.
    await tester.tap(
      find.byKey(const ValueKey<String>('metadata_overwrite_all_toggle')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Checkbox>(
            find.byKey(const ValueKey<String>('metadata_field_checkbox_title')),
          )
          .value,
      isTrue,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('metadata_select_missing_only')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Checkbox>(
            find.byKey(const ValueKey<String>('metadata_field_checkbox_title')),
          )
          .value,
      isFalse,
    );

    // Force refresh with remote error surfaces error banner.
    remote.error = const MetadataRemoteException('Service busy', statusCode: 503);
    await tester.tap(find.byKey(const ValueKey<String>('metadata_refresh_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('metadata_error_banner')), findsOneWidget);
  });

  testWidgets('ChordProEditorView imports metadata via review and /metadata route guards payload', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final remote = _StubRemoteSource(
      candidates: const [
        MetadataCandidate(
          recordingId: 'rec-e',
          score: 94,
          metadata: SongMetadata(
            title: 'Grace',
            artist: 'Jeff Buckley',
            year: '1994',
          ),
        ),
      ],
    );
    final cache = _MemoryCache();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          metadataCacheRepositoryProvider.overrideWithValue(cache),
          metadataLookupServiceProvider.overrideWithValue(
            MetadataLookupService(remoteSource: remote, cacheRepository: cache),
          ),
        ],
        child: buildLocalizedMaterialApp(
          home: ChordProEditorView(
            request: ChordProEditorRequest(
              rootDirectory: '/songs',
              song: Song(
                file: const SongFile(path: '/songs/Jeff Buckley - Grace.chopro'),
                text: '[Em]There is the moon',
                isMalformed: false,
              ),
            ),
            store: _DummyStore(),
            preferencesRepository: _MemoryEditorPrefs(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('editor_open_metadata')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('metadata_search_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('metadata_apply_button')));
    await tester.pumpAndSettle();

    final sourceField = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('chordpro_source')),
    );
    expect(sourceField.controller?.text, contains('{title: Grace}'));
    expect(sourceField.controller?.text, contains('{artist: Jeff Buckley}'));
    expect(sourceField.controller?.text, contains('{year: 1994}'));

    // Verify GoRouter /metadata guard redirects when extra is missing and renders with payload.
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    router.go('/metadata');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/');

    router.pushNamed(
      AppRoutes.metadata,
      extra: const MetadataReviewRequest(chordProText: '{title: Route Test}'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MetadataReviewView), findsOneWidget);
  });

  testWidgets('MainView imports metadata, writes back through ChordProSongStore, and handles save errors', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const songFile = SongFile(path: '/songs/The Beatles - Blackbird.chopro');
    SharedPreferences.setMockInitialValues({'song_root_directory': '/songs'});

    final store = _DummyStore();
    final repo = _FakeSongRepo('{title: Blackbird}\n[G]Blackbird singing');
    final cache = _MemoryCache();
    final remote = _StubRemoteSource(
      candidates: const [
        MetadataCandidate(
          recordingId: 'rec-mb',
          score: 96,
          metadata: SongMetadata(
            title: 'Blackbird',
            artist: 'The Beatles',
            year: '1968',
          ),
        ),
      ],
    );

    final container = ProviderContainer(
      overrides: [
        songLibraryScannerProvider.overrideWithValue(_FakeScanner(const [songFile])),
        songRepositoryProvider.overrideWithValue(repo),
        chordProSongStoreProvider.overrideWithValue(store),
        metadataCacheRepositoryProvider.overrideWithValue(cache),
        metadataLookupServiceProvider.overrideWithValue(
          MetadataLookupService(remoteSource: remote, cacheRepository: cache),
        ),
      ],
    );
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    // Open song, then launch Metadata Import from MainView.
    await tester.tap(find.byKey(const ValueKey<String>('song:/songs/The Beatles - Blackbird.chopro')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('main_open_metadata')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('metadata_search_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('metadata_apply_button')));
    await tester.pumpAndSettle();

    expect(store.savedText, contains('{artist: The Beatles}'));
    expect(store.savedText, contains('{year: 1968}'));

    // Verify save failure surfaces a snackbar cleanly without crashing.
    store.saveError = StateError('disk full');
    await tester.tap(find.byKey(const ValueKey<String>('main_open_metadata')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('metadata_search_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('metadata_apply_button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Unable to save song'), findsOneWidget);
  });

  testWidgets('MetadataReviewView handles empty search, no-fields snackbar, keyboard submits, loading bar, checkbox toggle, and Ctrl+F/Esc', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final lookupCompleter = Completer<List<MetadataCandidate>>();
    final remote = _CompleterMetadataRemote(lookupCompleter);
    final cache = _MemoryCache();

    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          metadataCacheRepositoryProvider.overrideWithValue(cache),
          metadataLookupServiceProvider.overrideWithValue(
            MetadataLookupService(remoteSource: remote, cacheRepository: cache),
          ),
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const MetadataReviewView(
                      request: MetadataReviewRequest(
                        chordProText: '[C]Lyrics only',
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Open Review'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Review'));
    await tester.pumpAndSettle();

    // Tap Search with empty fields -> stays idle cleanly.
    await tester.tap(
      find.byKey(const ValueKey<String>('metadata_search_button')),
    );
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);

    // Apply button is disabled when 0 fields are selected.
    final applyBtn = find.byKey(
      const ValueKey<String>('metadata_apply_button'),
    );
    expect(tester.widget<FilledButton>(applyBtn).onPressed, isNull);

    // Enter query and submit via keyboard action on title -> shows LinearProgressIndicator while in flight.
    await tester.enterText(
      find.byKey(const ValueKey<String>('metadata_query_title')),
      'My Song',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    lookupCompleter.complete(const [
      MetadataCandidate(
        recordingId: 'rec-1',
        score: 95,
        metadata: SongMetadata(title: 'My Song', artist: 'Band X'),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);

    // Submit via artist and release fields as well.
    await tester.enterText(
      find.byKey(const ValueKey<String>('metadata_query_artist')),
      'Band X',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('metadata_query_release')),
      'Album Y',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    // Toggle a field checkbox.
    final titleCheckbox = find.byKey(
      const ValueKey<String>('metadata_field_checkbox_title'),
    );
    await tester.tap(titleCheckbox);
    await tester.pumpAndSettle();

    // Keyboard shortcuts: Ctrl+F focuses title, Escape dismisses screen cleanly.
    await tester.tap(
      find.byKey(const ValueKey<String>('metadata_query_artist')),
    );
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Open Review'), findsOneWidget);
  });
}

class _CompleterMetadataRemote implements MetadataRemoteSource {
  _CompleterMetadataRemote(this.completer);
  final Completer<List<MetadataCandidate>> completer;

  @override
  Future<List<MetadataCandidate>> searchRecordings(
    MetadataQuery query, {
    int limit = 8,
  }) => completer.future;

  @override
  Future<({List<String> composers, List<String> lyricists})> fetchWorkCredits(
    String recordingId,
  ) async => (composers: const <String>[], lyricists: const <String>[]);
}
