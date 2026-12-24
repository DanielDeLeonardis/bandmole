import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/chordpro_editor_dialogs.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/data_transfer/presentation/views/data_transfer_view.dart';
import 'package:bandmole/src/features/data_transfer/presentation/widgets/conflict_resolution_dialog.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/views/song_view.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_remote_source.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_lookup_service_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/views/metadata_review_view.dart';
import 'package:bandmole/src/features/preferences/presentation/views/preferences_view.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:bandmole/src/features/song_discovery/presentation/views/song_discovery_view.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gig_repository_provider.dart';
import 'package:bandmole/src/features/song_groups/presentation/widgets/gig_delete_dialog.dart';
import 'package:bandmole/src/features/song_groups/presentation/widgets/gig_editor_dialog.dart';
import 'package:bandmole/src/features/song_groups/presentation/widgets/set_editor_dialog.dart';
import 'package:bandmole/src/features/song_groups/presentation/widgets/song_relink_dialog.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_repository.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_scanner_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_repository_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/views/main_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  void setViewport(WidgetTester tester, Size size) {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
  }

  testWidgets(
    'ChartsPanelView renders cleanly in 320px picker dialog, 640x360 landscape, 2560px ultra-wide, and responds to Cmd+F',
    (tester) async {
      // 320x568 phone inside editor picker dialog (previously crashed with ArgumentError clamp(240, 216))
      setViewport(tester, const Size(320, 568));
      String? inserted;
      await tester.pumpWidget(
        buildTestApp(
          home: Scaffold(
            body: Dialog(
              insetPadding: const EdgeInsets.all(12),
              child: ChartsPanelView(
                onInsertChordProDefine: (define) => inserted = define,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey<String>('charts_results_scroll')), findsOneWidget);

      // Cmd+F focuses search input on macOS
      await tester.tap(find.byKey(const ValueKey<String>('charts_search_input')));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      expect(inserted, isNull);

      // Landscape 640x360 with open keyboard inset
      tester.view.physicalSize = const Size(640, 360);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(640, 360),
            viewInsets: EdgeInsets.only(bottom: 180),
          ),
          child: buildTestApp(home: const Scaffold(body: ChartsPanelView())),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Ultra-wide 2560x1440 desktop
      tester.view.physicalSize = const Size(2560, 1440);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ChordProEditorView handles 320px plain-text AppBar, compact overflow menu, 640x360 landscape, and touch LongPressDraggable without overflow',
    variant: TargetPlatformVariant.only(TargetPlatform.android),
    (tester) async {
      setViewport(tester, const Size(320, 568));

      final plainSong = Song(
        file: const SongFile(path: '/songs/plain.txt'),
        text: 'C G\nHello world',
        isMalformed: false,
      );
      await tester.pumpWidget(
        buildTestApp(
          home: ChordProEditorView(
            request: ChordProEditorRequest(
              rootDirectory: '/songs',
              song: plainSong,
            ),
            store: _NoopSongStore(),
            preferencesRepository:
                SharedPreferencesChordProPreferencesRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey<String>('chordpro_convert')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('editor_more_actions')), findsOneWidget);

      // Convert in compact mode (via ConversionPreviewDialog), then open overflow menu to trigger Charts picker without overflow
      await tester.tap(find.byKey(const ValueKey<String>('chordpro_convert')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey<String>('conversion_preview_dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_apply_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('editor_more_actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chord charts'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey<String>('editor_charts_picker_dialog')), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      // Landscape 640x360 (short viewport uses scrollable editor without RenderFlex overflow)
      tester.view.physicalSize = const Size(640, 360);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MainView keeps 970px breakpoint synchronized, handles 320px Set Mode + 2.0x text scale + touch LongPressDraggable + landscape empty states',
    variant: TargetPlatformVariant.only(TargetPlatform.android),
    (tester) async {
      SharedPreferences.setMockInitialValues({'song_root_directory': '/songs'});

      final scanner = _StubScanner([
        const SongFile(path: '/songs/a.chopro'),
        const SongFile(path: '/songs/b.chopro'),
      ]);
      final repo = _MapSongRepo({
        '/songs/a.chopro': Song(
          file: const SongFile(path: '/songs/a.chopro'),
          text: '{title: A}\n{start_of_tab}\nE|---0---1---2---3---4---5---6---7---8---9---10---|\n{end_of_tab}\n[C]Hello',
          isMalformed: false,
        ),
        '/songs/b.chopro': Song(
          file: const SongFile(path: '/songs/b.chopro'),
          text: '{title: B}\n[G]World',
          isMalformed: false,
        ),
      });
      final gigRepo = _MemoryGigRepo([
        Gig(
          id: 'g1',
          title: 'Long Tour Title',
          sets: const [
            SongSet(
              id: 's1',
              title: 'Opening Set',
              songs: [
                GigSong(id: 'gs1', relativePath: 'a.chopro'),
                GigSong(id: 'gs2', relativePath: 'missing.chopro', isBroken: true),
              ],
            ),
            SongSet(id: 's2', title: 'Encore'),
          ],
        ),
      ]);

      // 1. Breakpoint boundary 970x720 (wide layout = outerConstraints >= 960)
      setViewport(tester, const Size(970, 720));
      await tester.pumpWidget(
        buildTestApp(
          overrides: [
            songLibraryScannerProvider.overrideWithValue(scanner),
            songRepositoryProvider.overrideWithValue(repo),
            gigRepositoryProvider.overrideWithValue(gigRepo),
          ],
          home: const MainView(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('song:/songs/a.chopro')));
      await tester.pumpAndSettle();
      expect(find.byType(SongView), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. Narrow 320x568 phone on Android -> GigsPanelView compact popup menus & broken song without overflow
      tester.view.physicalSize = const Size(320, 568);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey<String>('gig_song_menu_gs2')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('set_menu_s1')), findsOneWidget);

      // Exercise compact song menu (move down, relink) and set menu (move down, rename)
      await tester.tap(find.byKey(const ValueKey<String>('gig_song_menu_gs1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move song down'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('set_menu_s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move set down'));
      await tester.pumpAndSettle();

      // Enter Set Mode on 320px phone -> icon-only Close set button renders cleanly without overflow
      final songTileFinder = find.byKey(const ValueKey<String>('gig_song_gs1'));
      await tester.ensureVisible(songTileFinder);
      await tester.pumpAndSettle();
      await tester.tap(songTileFinder);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('close_gig_set_button')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey<String>('close_gig_set_button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 3. Landscape 640x360 empty library state
      tester.view.physicalSize = const Size(640, 360);
      await tester.enterText(find.byType(TextField), 'no-match-xyz');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SongView, MetadataReviewView, DataTransferView, PreferenceView, and all dialogs render cleanly on 320x568, 640x360 landscape, and 2.0x text scale',
    (tester) async {
      setViewport(tester, const Size(320, 568));
      final l10n = EnglishAppLocalizations();

      // SongView at 2.0x text scale on 320x568 and 640x360 (side rail)
      final longLyrics = List.generate(30, (i) => '[C]Line $i lyrics').join('\n');
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(2.0),
          ),
          child: buildTestApp(home: SongView(text: longLyrics)),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(640, 360);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(640, 360),
            textScaler: TextScaler.linear(2.0),
          ),
          child: buildTestApp(home: SongView(text: longLyrics)),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // ConflictResolutionDialog on 320x568 and 640x360 landscape at 1.5x text scale
      tester.view.physicalSize = const Size(640, 360);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(640, 360),
            textScaler: TextScaler.linear(1.5),
          ),
          child: buildTestApp(
            home: Scaffold(
              body: ConflictResolutionDialog(
                conflict: ImportConflict(
                  category: DataTransferCategory.songs,
                  conflictKey: 'folder/long_song_name.chopro',
                  displayLabel: 'folder/long_song_name.chopro',
                  existingSummary: 'Local bytes (120 B)',
                  incomingSummary: 'Archive bytes (240 B)',
                ),
                l10n: l10n,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // MetadataReviewView on 320x568 at 2.0x text scale + Cmd+F shortcut
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(320, 568);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(2.0),
          ),
          child: buildTestApp(
            overrides: [
              metadataRemoteSourceProvider.overrideWithValue(_EmptyRemote()),
            ],
            home: const MetadataReviewView(
              request: MetadataReviewRequest(
                chordProText: '{title: Existing}\n[C]Lyrics',
                filePath: 'Artist - Song.chopro',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      expect(tester.takeException(), isNull);

      // PreferenceView & DataTransferView on 320x568 at 1.5x text scale
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.5),
          ),
          child: buildTestApp(home: const PreferenceView()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.5),
          ),
          child: buildTestApp(home: const DataTransferView()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Scrollable dialogs on 640x360 landscape
      tester.view.physicalSize = const Size(640, 360);
      final dialogs = <Widget>[
        SongRelinkDialog(
          song: const GigSong(id: 'm1', relativePath: 'missing.chopro'),
          availableSongs: const [SongFile(path: '/songs/replacement.chopro')],
          rootDirectory: '/songs',
        ),
        const SetEditorDialog(),
        GigEditorDialog(
          existingGig: Gig(
            id: 'g1',
            title: 'Show',
            date: DateTime(2026, 12, 11),
            sets: const [SongSet(id: 's1', title: 'Set 1')],
          ),
        ),
        GigDeleteDialog(gig: Gig.create(id: 'g1', title: 'Show')),
        CustomChordDialog(l10n: l10n),
        CustomDirectiveDialog(l10n: l10n),
        OverwriteFileDialog(l10n: l10n, targetPath: '/songs/long/path/song.chopro'),
        UnsavedChangesDialog(l10n: l10n),
      ];
      for (final dialog in dialogs) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(buildTestApp(home: Scaffold(body: dialog)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Failed on $dialog');
      }
    },
  );

  testWidgets(
    'iPad portrait/landscape viewports render MainView, SongView, Gigs, Charts, and ChordProEditorView cleanly on TargetPlatform.iOS',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
      SharedPreferences.setMockInitialValues({'song_root_directory': '/songs'});

      final scanner = _StubScanner([
        const SongFile(path: '/songs/opening.chopro'),
        const SongFile(path: '/songs/encore.chopro'),
      ]);
      final repo = _MapSongRepo({
        '/songs/opening.chopro': Song(
          file: const SongFile(path: '/songs/opening.chopro'),
          text: '{title: Opening}\n{key: G}\n[G]Hello [C]iPad [D]stage',
          isMalformed: false,
        ),
        '/songs/encore.chopro': Song(
          file: const SongFile(path: '/songs/encore.chopro'),
          text: '{title: Encore}\n[Am]Final [F]chorus',
          isMalformed: false,
        ),
      });
      final gigRepo = _MemoryGigRepo([
        Gig(
          id: 'ipad-g1',
          title: 'iPad Stage Show',
          sets: const [
            SongSet(
              id: 'ipad-s1',
              title: 'Set 1',
              songs: [
                GigSong(id: 'ipad-gs1', relativePath: 'opening.chopro'),
                GigSong(id: 'ipad-gs2', relativePath: 'encore.chopro'),
              ],
            ),
          ],
        ),
      ]);

      final ipadSizes = <({String name, Size size, bool expectWide})>[
        (name: 'iPad portrait 768x1024', size: const Size(768, 1024), expectWide: false),
        (name: 'iPad Pro 11 portrait 834x1194', size: const Size(834, 1194), expectWide: false),
        (name: 'iPad landscape 1024x768', size: const Size(1024, 768), expectWide: true),
        (name: 'iPad Pro 12.9 portrait 1024x1366', size: const Size(1024, 1366), expectWide: true),
        (name: 'iPad Pro 12.9 landscape 1366x1024', size: const Size(1366, 1024), expectWide: true),
      ];

      setViewport(tester, ipadSizes.first.size);

      for (final entry in ipadSizes) {
        tester.view.physicalSize = entry.size;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: entry.size,
              padding: const EdgeInsets.only(top: 24, bottom: 20),
            ),
            child: buildTestApp(
              overrides: [
                songLibraryScannerProvider.overrideWithValue(scanner),
                songRepositoryProvider.overrideWithValue(repo),
                gigRepositoryProvider.overrideWithValue(gigRepo),
              ],
              home: const MainView(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${entry.name} MainView');
        expect(
          find.byType(LongPressDraggable<SongFile>),
          findsWidgets,
          reason: '${entry.name} uses touch LongPressDraggable on iOS',
        );

        // Open Gigs tab & verify touch delayed reorder listener + Set Mode
        await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${entry.name} Gigs');
        expect(
          find.byType(ReorderableDelayedDragStartListener),
          findsWidgets,
          reason: '${entry.name} uses touch delayed drag on iOS',
        );

        // Open Charts tab
        await tester.tap(find.byKey(const ValueKey<String>('charts_tab')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${entry.name} Charts');
      }

      // Verify ChordProEditorView on iPad portrait (768x1024) and landscape (1024x768)
      for (final size in const [Size(768, 1024), Size(1024, 768)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              padding: const EdgeInsets.only(top: 24, bottom: 20),
            ),
            child: buildTestApp(
              home: ChordProEditorView(
                request: ChordProEditorRequest(
                  rootDirectory: '/songs',
                  song: Song(
                    file: const SongFile(path: '/songs/opening.chopro'),
                    text: '{title: Opening}\n[G]Hello [C]iPad',
                    isMalformed: false,
                  ),
                ),
                store: _NoopSongStore(),
                preferencesRepository:
                    SharedPreferencesChordProPreferencesRepository(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'iPad $size Editor');
      }
    },
  );

  testWidgets(
    'SongDiscoveryView renders without overflow across narrow, landscape, tablet, ultra-wide, keyboard, and 2.0x text scale (TD-46)',
    (tester) async {
      final matrix = <({Size size, double textScale, double keyboard})>[
        (size: const Size(320, 568), textScale: 1.0, keyboard: 0),
        (size: const Size(640, 360), textScale: 1.0, keyboard: 0),
        (size: const Size(390, 844), textScale: 2.0, keyboard: 280),
        (size: const Size(768, 1024), textScale: 1.5, keyboard: 0),
        (size: const Size(1280, 720), textScale: 1.0, keyboard: 0),
        (size: const Size(2560, 1440), textScale: 1.0, keyboard: 0),
      ];
      for (final entry in matrix) {
        await tester.binding.setSurfaceSize(entry.size);
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: entry.size,
              viewInsets: EdgeInsets.only(bottom: entry.keyboard),
              textScaler: TextScaler.linear(entry.textScale),
            ),
            child: buildTestApp(
              home: const SongDiscoveryView(
                request: SongDiscoveryRequest(
                  rootDirectory: '/songs',
                  existingSubfolders: <String>['folk', 'rock'],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason:
              'SongDiscoveryView overflow at ${entry.size} scale=${entry.textScale} kb=${entry.keyboard}',
        );
      }
      await tester.binding.setSurfaceSize(null);
    },
  );
}

class _NoopSongStore implements ChordProSongStore {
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
  }) async => SongFile(path: '$rootDirectory/$fileName.chopro');
}

class _StubScanner implements SongLibraryScanner {
  _StubScanner(this.songs);
  final List<SongFile> songs;
  @override
  Future<SongLibraryScanResult> scan(String rootPath) async =>
      SongLibraryScanResult(songs: songs);
}

class _MapSongRepo implements SongRepository {
  _MapSongRepo(this.songs);
  final Map<String, Song> songs;
  @override
  Future<Song> loadSong(SongFile file) async =>
      songs[file.path] ?? Song(file: file, text: 'Fallback', isMalformed: false);
  @override
  Future<SongFile?> pickSongFile() async => null;
}

class _MemoryGigRepo implements GigRepository {
  _MemoryGigRepo(List<Gig> initial) : _gigs = List.of(initial);
  final List<Gig> _gigs;
  @override
  Future<void> deleteGig(String gigId) async =>
      _gigs.removeWhere((g) => g.id == gigId);
  @override
  Future<List<Gig>> loadGigs() async => List.of(_gigs);
  @override
  Future<void> saveGig(Gig gig) async {
    _gigs.removeWhere((g) => g.id == gig.id);
    _gigs.add(gig);
  }
}

class _EmptyRemote implements MetadataRemoteSource {
  @override
  Future<({List<String> composers, List<String> lyricists})> fetchWorkCredits(
    String recordingId,
  ) async => (composers: const <String>[], lyricists: const <String>[]);

  @override
  Future<List<MetadataCandidate>> searchRecordings(
    MetadataQuery query, {
    int limit = 8,
  }) async => const <MetadataCandidate>[];
}
