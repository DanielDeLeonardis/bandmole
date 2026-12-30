import 'dart:async';
import 'dart:io';

import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/main.dart';
import 'package:bandmole/src/navigation/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:bandmole/src/core/domain/app_settings_repository.dart';
import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_preferences_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_song_store_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart';
import 'package:bandmole/src/features/data_transfer/data/web_data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/data_transfer/presentation/views/data_transfer_view.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/views/song_view.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_remote_source.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_lookup_service_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/views/metadata_review_view.dart';
import 'package:bandmole/src/features/preferences/presentation/views/preferences_view.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_repository.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_directory_picker_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_scanner_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_loader_controller.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_repository_provider.dart';
import 'package:bandmole/src/features/song_discovery/presentation/views/song_discovery_view.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gig_repository_provider.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gigs_controller.dart';
import 'package:bandmole/src/features/song_loader/presentation/views/main_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('MainView selects and persists the songs root directory', (
    WidgetTester tester,
  ) async {
    final library = (await tester.runAsync(() async {
      final directory = await Directory.systemTemp.createTemp(
        'bandmole_library_picker_test',
      );
      await File('${directory.path}${Platform.pathSeparator}song.txt')
          .writeAsString('A song');
      return directory;
    }))!;
    addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));

    await tester.pumpWidget(
      ProviderScope(
        child: buildLocalizedMaterialApp(
          home: MainView(directoryPicker: () async => library.path),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Choose song library folder'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('song.txt'), findsOneWidget);
    final rootLabel = find.byKey(
      const ValueKey<String>('songs_panel_root_label'),
    );
    expect(rootLabel, findsOneWidget);
    expect(find.text('1 song'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('close_gig_set_button')),
      findsNothing,
    );
    // Dedicated top toolbar sits above the Songs panel.
    expect(
      tester.getRect(find.byKey(const ValueKey<String>('main_top_toolbar'))).bottom,
      lessThanOrEqualTo(tester.getRect(rootLabel).top),
    );
    expect(
      tester.getRect(find.byTooltip('Preferences')).center.dy,
      closeTo(
        tester.getRect(find.byTooltip('Choose song library folder')).center.dy,
        1,
      ),
    );
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('song_root_directory'), library.path);
  });

  testWidgets(
    'MainView filters song names with configurable case sensitivity',
    (WidgetTester tester) async {
      final library = (await tester.runAsync(() async {
        final directory = await Directory.systemTemp.createTemp(
          'bandmole_library_search_test',
        );
        final folder = Directory(
          '${directory.path}${Platform.pathSeparator}girl',
        );
        await folder.create();
        await File('${folder.path}${Platform.pathSeparator}anthem.txt')
            .writeAsString('Lyrics');
        await File('${directory.path}${Platform.pathSeparator}GirlSong.txt')
            .writeAsString('Lyrics');
        await File('${directory.path}${Platform.pathSeparator}GIRL POWER.cho')
            .writeAsString('Lyrics');
        await File('${directory.path}${Platform.pathSeparator}instrumental.txt')
            .writeAsString('girl appears only in contents');
        return directory;
      }))!;
      addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MainView(directoryPicker: () async => library.path),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Choose song library folder'));
      await tester.pumpAndSettle();

      final searchField = find.byType(TextField);
      await tester.enterText(searchField, 'girl');
      await tester.pump();
      expect(find.text('aA'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('folder-title:girl')),
        findsOneWidget,
      );
      expect(find.text('anthem.txt'), findsNothing);
      await tester.tap(find.byKey(const ValueKey<String>('folder-title:girl')));
      await tester.pumpAndSettle();
      expect(find.text('anthem.txt'), findsOneWidget);
      expect(find.text('GirlSong.txt'), findsOneWidget);
      expect(find.text('GIRL POWER.cho'), findsOneWidget);
      expect(find.text('instrumental.txt'), findsNothing);

      await tester.tap(find.byTooltip('Case-sensitive search off'));
      await tester.pump();
      expect(find.text('anthem.txt'), findsOneWidget);
      expect(find.text('GirlSong.txt'), findsNothing);
      expect(find.text('GIRL POWER.cho'), findsNothing);

      await tester.enterText(searchField, 'GIRL');
      await tester.pump();
      expect(find.text('GIRL POWER.cho'), findsOneWidget);
      expect(find.text('anthem.txt'), findsNothing);

      await tester.tap(find.byTooltip('Case-sensitive search on'));
      await tester.pump();
      expect(find.text('anthem.txt'), findsOneWidget);
      expect(find.text('GirlSong.txt'), findsOneWidget);
      expect(find.text('GIRL POWER.cho'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('folder-title:girl')));
      await tester.pumpAndSettle();
      expect(find.text('anthem.txt'), findsNothing);

      await tester.enterText(searchField, 'anthem');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('folder-title:girl')),
        findsOneWidget,
      );
      expect(find.text('anthem.txt'), findsOneWidget);
    },
  );

  testWidgets('MainView expands and collapses persisted song folders', (
    WidgetTester tester,
  ) async {
    final library = await _createSongLibrary(tester, {
      'Rehearsal/closing-song.txt': 'A song',
    });
    addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));
    const folderPath = 'Rehearsal';
    const folderKey = ValueKey<String>('folder-title:$folderPath');

    await tester.pumpWidget(
      ProviderScope(child: buildLocalizedMaterialApp(home: const MainView())),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(folderKey), findsOneWidget);
    expect(find.text('closing-song.txt'), findsNothing);
    await tester.tap(find.byKey(folderKey));
    await tester.pumpAndSettle();
    expect(find.text('closing-song.txt'), findsOneWidget);

    var preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getStringList('expanded_song_folders'),
      contains(folderPath),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      ProviderScope(child: buildLocalizedMaterialApp(home: const MainView())),
    );
    await tester.pumpAndSettle();
    expect(find.text('closing-song.txt'), findsOneWidget);

    await tester.tap(find.byKey(folderKey));
    await tester.pumpAndSettle();
    expect(find.text('closing-song.txt'), findsNothing);

    preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getStringList('expanded_song_folders'),
      isNot(contains(folderPath)),
    );
  });

  testWidgets('MyApp shows a selected song in the Song panel', (
    WidgetTester tester,
  ) async {
    final library = await _createSongLibrary(tester, {'song.txt': 'A song'});
    addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));
    final selectedFile = SongFile(
      path: '${library.path}${Platform.pathSeparator}song.txt',
    );
    final loadedSong = Song(
      file: selectedFile,
      text: 'Sample song lyrics',
      isMalformed: false,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          songRepositoryProvider.overrideWithValue(
            _FakeSongRepository(
              selectedFile: selectedFile,
              songToLoad: loadedSong,
            ),
          ),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('song.txt'));
    await tester.pumpAndSettle();

    expect(find.byType(MainView), findsOneWidget);
    expect(find.byType(SongView), findsOneWidget);
    expect(find.text('Songs'), findsOneWidget);
    expect(find.text('Song'), findsOneWidget);
    expect(find.text('Sample song lyrics'), findsOneWidget);

    final transposeDownButton = find.widgetWithIcon(
      FilledButton,
      Icons.remove_circle_outline,
    );
    final transposeResetButton = find.widgetWithIcon(
      FilledButton,
      Icons.restart_alt,
    );
    final transposeUpButton = find.widgetWithIcon(
      FilledButton,
      Icons.add_circle_outline,
    );

    expect(
      tester.widget<FilledButton>(transposeDownButton).onPressed,
      isNull,
    );
    expect(
      tester.widget<FilledButton>(transposeResetButton).onPressed,
      isNull,
    );
    expect(tester.widget<FilledButton>(transposeUpButton).onPressed, isNull);

    await tester.tap(find.text('Songs'));
    await tester.pumpAndSettle();
    expect(find.text('song.txt'), findsOneWidget);
    await tester.tap(find.text('song.txt'));
    await tester.pumpAndSettle();
    expect(find.text('Sample song lyrics'), findsOneWidget);
  });

  testWidgets('Selecting another song opens its lyrics at the top', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    final firstFile = const SongFile(path: 'first.txt');
    final secondFile = const SongFile(path: 'second.txt');
    final firstText = List.generate(
      40,
      (index) => 'First line $index',
    ).join('\n');
    final secondText = List.generate(
      40,
      (index) => 'Second line $index',
    ).join('\n');
    final repository = _FakeSongRepository(
      selectedFile: firstFile,
      songToLoad: Song(file: firstFile, text: firstText, isMalformed: false),
    );
    final library = await _createSongLibrary(tester, {
      'first.txt': firstText,
      'second.txt': secondText,
    });
    addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [songRepositoryProvider.overrideWithValue(repository)],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('first.txt'));
    await tester.pumpAndSettle();
    final lyricsScrollable = find.descendant(
      of: find.byType(AutoScrollableTextWidget),
      matching: find.byType(Scrollable),
    );
    await tester.drag(lyricsScrollable, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(lyricsScrollable).position.pixels,
      greaterThan(0),
    );

    repository.songToLoad = Song(
      file: secondFile,
      text: secondText,
      isMalformed: false,
    );
    await tester.tap(find.text('second.txt'));
    await tester.pumpAndSettle();

    expect(tester.state<ScrollableState>(lyricsScrollable).position.pixels, 0);
  });

  testWidgets('MainView keeps both panels side by side when wide', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    final library = await _createSongLibrary(tester, {'song.txt': 'A song'});
    addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));
    final selectedFile = SongFile(
      path: '${library.path}${Platform.pathSeparator}song.txt',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          songRepositoryProvider.overrideWithValue(
            _FakeSongRepository(
              selectedFile: selectedFile,
              songToLoad: Song(
                file: selectedFile,
                text: 'Selected song content',
                isMalformed: false,
              ),
            ),
          ),
        ],
        child: buildLocalizedMaterialApp(home: const MainView()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('song.txt'));
    await tester.pumpAndSettle();

    expect(find.byType(TabBar), findsOneWidget);
    expect(find.text('Songs'), findsNothing);
    expect(find.text('song.txt'), findsOneWidget);
    expect(find.text('Selected song content'), findsOneWidget);
    expect(
      tester
          .getRect(find.byKey(const ValueKey<String>('songs_panel_root_label')))
          .center
          .dx,
      lessThan(tester.getRect(find.text('Selected song content')).center.dx),
    );
  });

  testWidgets('MyApp resets transpose state when opening plain text songs', (
    WidgetTester tester,
  ) async {
    final library = await _createSongLibrary(tester, {
      'song.cho': '{title: Transpose Example}\n[Bb]Hello [F]world',
      'song.txt': 'Plain text song',
    });
    addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));
    final chordFile = SongFile(
      path: '${library.path}${Platform.pathSeparator}song.cho',
    );
    final plainTextFile = SongFile(
      path: '${library.path}${Platform.pathSeparator}song.txt',
    );
    final repository = _FakeSongRepository(
      selectedFile: chordFile,
      songToLoad: Song(
        file: chordFile,
        text: '''
{title: Transpose Example}
{start_of_verse}
[Bb]Hello [F]world
''',
        isMalformed: false,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [songRepositoryProvider.overrideWithValue(repository)],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('song.cho'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pumpAndSettle();
    expect(find.text('+1', skipOffstage: false), findsOneWidget);

    await tester.tap(find.text('Songs'));
    await tester.pumpAndSettle();

    repository
      ..selectedFile = plainTextFile
      ..songToLoad = Song(
        file: plainTextFile,
        text: 'Plain text song',
        isMalformed: false,
      );

    await tester.tap(find.text('song.txt'));
    await tester.pumpAndSettle();

    expect(find.text('0', skipOffstage: false), findsOneWidget);

    final transposeDownButton = find.widgetWithIcon(
      FilledButton,
      Icons.remove_circle_outline,
    );
    final transposeResetButton = find.widgetWithIcon(
      FilledButton,
      Icons.restart_alt,
    );
    final transposeUpButton = find.widgetWithIcon(
      FilledButton,
      Icons.add_circle_outline,
    );

    expect(
      tester.widget<FilledButton>(transposeDownButton).onPressed,
      isNull,
    );
    expect(
      tester.widget<FilledButton>(transposeResetButton).onPressed,
      isNull,
    );
    expect(tester.widget<FilledButton>(transposeUpButton).onPressed, isNull);
  });

  testWidgets('MyApp enables transpose controls for ChordPro files', (
    WidgetTester tester,
  ) async {
    final library = await _createSongLibrary(tester, {'song.cho': 'A song'});
    addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));
    final selectedFile = SongFile(
      path: '${library.path}${Platform.pathSeparator}song.cho',
    );
    final loadedSong = Song(
      file: selectedFile,
      text: 'Sample chord song',
      isMalformed: false,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          songRepositoryProvider.overrideWithValue(
            _FakeSongRepository(
              selectedFile: selectedFile,
              songToLoad: loadedSong,
            ),
          ),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('song.cho'));
    await tester.pumpAndSettle();

    final transposeDownButton = find.widgetWithIcon(
      FilledButton,
      Icons.remove_circle_outline,
    );
    final transposeResetButton = find.widgetWithIcon(
      FilledButton,
      Icons.restart_alt,
    );
    final transposeUpButton = find.widgetWithIcon(
      FilledButton,
      Icons.add_circle_outline,
    );

    expect(
      tester.widget<FilledButton>(transposeDownButton).onPressed,
      isNotNull,
    );
    expect(
      tester.widget<FilledButton>(transposeResetButton).onPressed,
      isNull,
    );
    expect(
      tester.widget<FilledButton>(transposeUpButton).onPressed,
      isNotNull,
    );
  });

  testWidgets('MyApp navigates to PreferencesView from the main screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Preferences'));
    await tester.pumpAndSettle();

    expect(find.byType(PreferenceView), findsOneWidget);
    expect(find.text('Preferences'), findsOneWidget);
  });

  testWidgets('MainView remains unchanged when root selection is cancelled', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: buildLocalizedMaterialApp(
          home: MainView(directoryPicker: () async => null),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Choose song library folder'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Choose a folder containing your ChordPro or text music files.',
      ),
      findsOneWidget,
    );
    expect(find.text('Open song'), findsNothing);
  });

  testWidgets(
    'MainView navigates gig songs and closes the set on narrow layouts',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(420, 800));

      final library = (await tester.runAsync(() async {
        final directory = await Directory.systemTemp.createTemp(
          'bandmole_main_view_gig_test',
        );
        await File('${directory.path}${Platform.pathSeparator}song.txt')
            .writeAsString('A song');
        return directory;
      }))!;
      addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));

      final repository = _MemoryGigRepository([
        Gig(
          id: 'gig-1',
          title: 'Show',
          sets: const [
            SongSet(
              id: 'set-1',
              title: 'Set 1',
              songs: [GigSong(id: 'song-1', relativePath: 'song.txt')],
            ),
          ],
        ),
      ]);
      final selectedFile = SongFile(
        path: '${library.path}${Platform.pathSeparator}song.txt',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            gigRepositoryProvider.overrideWithValue(repository),
            songRepositoryProvider.overrideWithValue(
              _FakeSongRepository(
                selectedFile: selectedFile,
                songToLoad: Song(
                  file: selectedFile,
                  text: 'Selected song content',
                  isMalformed: false,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            home: MainView(directoryPicker: () async => library.path),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byTooltip('Choose song library folder'));
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.text('song.txt'));
      await tester.pump(const Duration(milliseconds: 500));

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MainView)),
        listen: false,
      );
      await container
          .read(gigsControllerProvider.notifier)
          .loadGigs(
            rootDirectory: library.path,
            availableRelativePaths: {'song.txt'},
          );
      await tester.pump(const Duration(milliseconds: 500));

      container.read(gigsControllerProvider.notifier).selectGig('gig-1');
      await tester.pump(const Duration(milliseconds: 500));

      container.read(gigsControllerProvider.notifier).selectSong(0, 0);
      await tester.pump(const Duration(milliseconds: 500));

      expect(
        find.byKey(const ValueKey<String>('song_view_active')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('gig_prev_song_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('gig_next_song_button')),
        findsOneWidget,
      );

      final closeGigSetButton = find.byKey(
        const ValueKey<String>('close_gig_set_button'),
      );
      await tester.tap(closeGigSetButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
    },
  );

  testWidgets('MainView keeps a gig song active until Close set is pressed', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(420, 800));

    final library = (await tester.runAsync(() async {
      final directory = await Directory.systemTemp.createTemp(
        'bandmole_main_view_tab_switch_test',
      );
      await File('${directory.path}${Platform.pathSeparator}first.txt')
          .writeAsString('First song');
      await File('${directory.path}${Platform.pathSeparator}second.txt')
          .writeAsString('Second song');
      return directory;
    }))!;
    addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));

    final repository = _MemoryGigRepository([
      Gig(
        id: 'gig-1',
        title: 'Show',
        sets: const [
          SongSet(
            id: 'set-1',
            title: 'Set 1',
            songs: [GigSong(id: 'song-1', relativePath: 'first.txt')],
          ),
        ],
      ),
    ]);
    final firstFile = SongFile(
      path: '${library.path}${Platform.pathSeparator}first.txt',
    );

    final repositoryUnderTest = _FakeSongRepository(
      selectedFile: firstFile,
      songToLoad: Song(
        file: firstFile,
        text: 'First song content',
        isMalformed: false,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gigRepositoryProvider.overrideWithValue(repository),
          songRepositoryProvider.overrideWithValue(repositoryUnderTest),
        ],
        child: buildLocalizedMaterialApp(
          home: MainView(directoryPicker: () async => library.path),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byTooltip('Choose song library folder'));
    await tester.pump(const Duration(milliseconds: 500));

    final container = ProviderScope.containerOf(
      tester.element(find.byType(MainView)),
      listen: false,
    );
    await container
        .read(gigsControllerProvider.notifier)
        .loadGigs(
          rootDirectory: library.path,
          availableRelativePaths: {'first.txt', 'second.txt'},
        );
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
    await tester.pump(const Duration(milliseconds: 500));

    container.read(gigsControllerProvider.notifier).selectSong(0, 0);
    await container
        .read(songLoaderControllerProvider.notifier)
        .pickAndLoadSong(firstFile);
    await tester.pumpAndSettle();

    expect(container.read(gigsControllerProvider).isSetOpen, isTrue);
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
    expect(find.byType(SongView), findsOneWidget);
    expect(
      tester.widget<SongView>(find.byType(SongView)).gigInfo,
      'Show \u2022 Set 1 \u2022 1/1',
    );
    final closeSetFinder = find.byKey(
      const ValueKey<String>('close_gig_set_button'),
    );
    expect(closeSetFinder, findsOneWidget);
    final tabGuard = find.byKey(const ValueKey<String>('panel_tabs_guard'));
    expect(tester.widget<AbsorbPointer>(tabGuard).absorbing, isTrue);
    expect(
      tester.widget<TabBarView>(find.byType(TabBarView)).physics,
      isA<NeverScrollableScrollPhysics>(),
    );

    await tester.tap(find.text('Songs'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
    expect(container.read(gigsControllerProvider).isSetOpen, isTrue);

    await tester.tap(closeSetFinder);
    await tester.pump(const Duration(milliseconds: 500));
    expect(container.read(gigsControllerProvider).isSetOpen, isFalse);
    expect(container.read(gigsControllerProvider).activeSong, isNull);
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
    expect(tester.widget<AbsorbPointer>(tabGuard).absorbing, isFalse);
    expect(closeSetFinder, findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 2);
  });
  testWidgets('MainView locks desktop panels while a gig song is active', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    final library = await _createSongLibrary(tester, {'song.txt': 'A song'});
    addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));
    final selectedFile = SongFile(
      path: '${library.path}${Platform.pathSeparator}song.txt',
    );
    final repository = _MemoryGigRepository([
      Gig(
        id: 'gig-1',
        title: 'Show',
        sets: const [
          SongSet(
            id: 'set-1',
            title: 'Set 1',
            songs: [GigSong(id: 'song-1', relativePath: 'song.txt')],
          ),
        ],
      ),
    ]);
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            gigRepositoryProvider.overrideWithValue(repository),
            songRepositoryProvider.overrideWithValue(
              _FakeSongRepository(
                selectedFile: selectedFile,
                songToLoad: Song(
                  file: selectedFile,
                  text: 'Selected song content',
                  isMalformed: false,
                ),
              ),
            ),
          ],
          child: buildLocalizedMaterialApp(home: const MainView()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MainView)),
        listen: false,
      );
      await container
          .read(gigsControllerProvider.notifier)
          .loadGigs(
            rootDirectory: library.path,
            availableRelativePaths: {'song.txt'},
          );
      await tester.pump();
      container.read(gigsControllerProvider.notifier).selectSong(0, 0);
      await container
          .read(songLoaderControllerProvider.notifier)
          .pickAndLoadSong(selectedFile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(container.read(gigsControllerProvider).isSetOpen, isTrue);
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
      final tabGuard = find.byKey(const ValueKey<String>('panel_tabs_guard'));
      expect(tester.widget<AbsorbPointer>(tabGuard).absorbing, isTrue);
      final libraryGuard = find.byKey(
        const ValueKey<String>('song_library_guard'),
      );
      expect(tester.widget<AbsorbPointer>(libraryGuard).absorbing, isTrue);
      expect(find.byType(SongView), findsOneWidget);
      expect(
        tester.widget<SongView>(find.byType(SongView)).gigInfo,
        'Show \u2022 Set 1 \u2022 1/1',
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('gigs_tab')),
        warnIfMissed: false,
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
      expect(container.read(gigsControllerProvider).isSetOpen, isTrue);

      await tester.tap(
        find.byKey(const ValueKey<String>('close_gig_set_button')),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(container.read(gigsControllerProvider).isSetOpen, isFalse);
      expect(tester.widget<AbsorbPointer>(libraryGuard).absorbing, isFalse);
      expect(tester.widget<AbsorbPointer>(tabGuard).absorbing, isFalse);

      await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('MyApp creates and edits ChordPro songs from MainView and applies scroll_speed', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    final library = await _createSongLibrary(tester, {
      'existing.chopro': '{title: Existing}\n{scroll_speed: 11}\n[C]Hello',
    });
    addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          songRepositoryProvider.overrideWithValue(_SyncDiskSongRepository()),
          chordProSongStoreProvider.overrideWithValue(
            _SyncDiskChordProSongStore(),
          ),
          gigRepositoryProvider.overrideWithValue(_MemoryGigRepository()),
          chordProPreferencesRepositoryProvider.overrideWithValue(
            SharedPreferencesChordProPreferencesRepository(),
          ),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Open existing ChordPro song and verify scroll_speed directive applies
    await tester.tap(find.text('existing.chopro'));
    await tester.pumpAndSettle();
    expect(find.text('11', skipOffstage: false), findsOneWidget);

    // Edit existing song from MainView
    await tester.tap(find.byKey(const ValueKey<String>('edit_chordpro_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('chordpro_source')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // Create a new ChordPro song via MainView -> GoRouter -> ChordProEditorView
    await tester.tap(find.byKey(const ValueKey<String>('new_chordpro_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('chordpro_filename')),
      'Fresh Song',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('chordpro_source')),
      '{title: Fresh Song}\n{scroll_speed: 9}\n[G]Created',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.text('Fresh Song.chopro'), findsOneWidget);
    expect(find.text('9', skipOffstage: false), findsOneWidget);
  });

  testWidgets('MainView exposes the Charts panel tab in wide and narrow layouts', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          chordChartFavoritesRepositoryProvider.overrideWithValue(
            SharedPreferencesChordChartFavoritesRepository(),
          ),
        ],
        home: const MainView(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Music Theory Studio'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('charts_tab')));
    await tester.pumpAndSettle();
    expect(find.byType(ChartsPanelView), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(420, 800));
    await tester.pumpAndSettle();
    expect(find.text('Music Theory Studio'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey<String>('charts_tab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('charts_tab')));
    await tester.pumpAndSettle();
    expect(find.byType(ChartsPanelView), findsOneWidget);
  });

  testWidgets(
    'MainView refreshes songs, gigs, broken links, and active song when dataTransferImportRevisionProvider bumps',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1200, 800));

      final library = await _createSongLibrary(tester, {
        'active.chopro': '{title: Active}\nOriginal lyrics',
      });
      addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));

      final gigRepo = _MemoryGigRepository([
        Gig(
          id: 'gig-refresh',
          title: 'Import Gig',
          sets: const [
            SongSet(
              id: 'set-refresh',
              title: 'Set 1',
              songs: [
                GigSong(
                  id: 'gs-1',
                  relativePath: 'imported.chopro',
                  isBroken: true,
                ),
              ],
            ),
          ],
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            gigRepositoryProvider.overrideWithValue(gigRepo),
            songRepositoryProvider.overrideWithValue(_SyncDiskSongRepository()),
          ],
          child: buildLocalizedMaterialApp(home: const MainView()),
        ),
      );
      await tester.pumpAndSettle();

      // Open active.chopro so _selectedSongPath is set.
      await tester.tap(find.text('active.chopro'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Original lyrics'), findsOneWidget);

      // Simulate Release 6 import writing a new song + overwriting active.chopro.
      await tester.runAsync(() async {
        File('${library.path}${Platform.pathSeparator}imported.chopro')
            .writeAsStringSync('{title: Imported}\nBrand new song');
        File('${library.path}${Platform.pathSeparator}active.chopro')
            .writeAsStringSync('{title: Active}\nUpdated from backup');
      });

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MainView)),
        listen: false,
      );
      container.read(dataTransferImportRevisionProvider.notifier).bump();
      await tester.pumpAndSettle();

      expect(find.text('imported.chopro'), findsOneWidget);
      expect(find.textContaining('Updated from backup'), findsOneWidget);
      final refreshedGig = container.read(gigsControllerProvider).gigs.single;
      expect(refreshedGig.sets.single.songs.single.isBroken, isFalse);
    },
  );

  testWidgets(
    'MainView refresh button rescans added/removed files, reloads edited active song, and clears deleted active song',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1280, 820));

      final library = await _createSongLibrary(tester, {
        'alpha.chopro': '{title: Alpha}\n[G]First version',
      });
      addTearDown(
        () => tester.runAsync(() => library.delete(recursive: true)),
      );

      final gigRepo = _MemoryGigRepository([
        Gig(
          id: 'g-refresh',
          title: 'Refresh Gig',
          sets: const [
            SongSet(
              id: 's-1',
              title: 'Set 1',
              songs: [
                GigSong(id: 'gs-1', relativePath: 'sub/added.chopro'),
              ],
            ),
          ],
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            gigRepositoryProvider.overrideWithValue(gigRepo),
            songRepositoryProvider.overrideWithValue(_SyncDiskSongRepository()),
          ],
          child: buildLocalizedMaterialApp(home: const MainView()),
        ),
      );
      await tester.pumpAndSettle();

      final refreshButton = find.byKey(
        const ValueKey<String>('songs_panel_refresh_button'),
      );
      expect(refreshButton, findsOneWidget);

      // Select alpha.chopro so it becomes the active song.
      await tester.tap(find.text('alpha.chopro'));
      await tester.pumpAndSettle();
      expect(find.textContaining('First version'), findsOneWidget);

      // Add a new subfolder + song and edit alpha.chopro externally on disk.
      await tester.runAsync(() async {
        final subDir = Directory('${library.path}${Platform.pathSeparator}sub')
          ..createSync(recursive: true);
        File('${subDir.path}${Platform.pathSeparator}added.chopro')
            .writeAsStringSync('{title: Added}\n[C]New folder song');
        File('${library.path}${Platform.pathSeparator}alpha.chopro')
            .writeAsStringSync('{title: Alpha}\n[G]Edited on disk');
      });

      await tester.tap(refreshButton);
      await tester.pumpAndSettle();

      expect(find.text('sub'), findsOneWidget);
      expect(find.text('2 songs'), findsOneWidget);
      expect(find.textContaining('Edited on disk'), findsOneWidget);
      expect(
        find.text('Song library refreshed (2 songs).'),
        findsOneWidget,
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(MainView)),
        listen: false,
      );
      expect(
        container.read(gigsControllerProvider).gigs.single.sets.single.songs.single.isBroken,
        isFalse,
      );

      // Delete the active song externally on disk and tap Refresh again.
      await tester.runAsync(() async {
        File('${library.path}${Platform.pathSeparator}alpha.chopro').deleteSync();
      });

      await tester.tap(refreshButton);
      await tester.pumpAndSettle();

      expect(find.text('alpha.chopro'), findsNothing);
      expect(find.text('1 song'), findsOneWidget);
      expect(
        find.text('Song library refreshed (1 song).'),
        findsOneWidget,
      );
      expect(find.text('Select a song to view it here.'), findsOneWidget);
    },
  );

  testWidgets(
    'MainView refresh button shows progress spinner while scanning and handles warnings and unavailable root',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1280, 820));

      SharedPreferences.setMockInitialValues({
        'song_root_directory': '/mock_root',
      });

      var scanCompleter = Completer<SongLibraryScanResult>();
      var scanCall = 0;
      final scanner = _CallbackSongLibraryScanner((root) {
        scanCall++;
        if (scanCall == 1) {
          return Future<SongLibraryScanResult>.value(
            const SongLibraryScanResult(
              songs: [SongFile(path: '/mock_root/a.chopro')],
            ),
          );
        }
        return scanCompleter.future;
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            songLibraryScannerProvider.overrideWithValue(scanner),
          ],
          child: buildLocalizedMaterialApp(home: const MainView()),
        ),
      );
      await tester.pumpAndSettle();

      final refreshButton = find.byKey(
        const ValueKey<String>('songs_panel_refresh_button'),
      );
      expect(refreshButton, findsOneWidget);

      // 1. Trigger refresh while scan is pending -> spinner appears & button disables.
      await tester.tap(refreshButton);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<IconButton>(refreshButton).onPressed,
        isNull,
      );

      // Complete with scan warnings -> preserves warning SnackBar rather than refreshed SnackBar.
      scanCompleter.complete(
        const SongLibraryScanResult(
          songs: [SongFile(path: '/mock_root/a.chopro')],
          warnings: ['unreadable/file.chopro'],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Some library paths could not be read (1).'),
        findsOneWidget,
      );
      expect(find.textContaining('Song library refreshed'), findsNothing);

      // 2. Refresh when root becomes unavailable -> surfaces unavailable state cleanly.
      scanCompleter = Completer<SongLibraryScanResult>();
      await tester.tap(refreshButton);
      await tester.pump();
      scanCompleter.complete(
        const SongLibraryScanResult(
          songs: [],
          rootUnavailable: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('The song library is unavailable. Choose it again.'),
        findsOneWidget,
      );
      expect(find.textContaining('Song library refreshed'), findsNothing);

      // 3. Unmounting while a manual refresh is still pending resolves cleanly.
      scanCompleter = Completer<SongLibraryScanResult>();
      await tester.tap(refreshButton);
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      scanCompleter.complete(const SongLibraryScanResult(songs: []));
      await tester.pump();
    },
  );

  testWidgets(
    'MainView handles SongDiscoveryOutcome in nested subfolder and opens editor when requested',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1280, 820));

      final library = await _createSongLibrary(tester, {
        'existing.chopro': '{title: Existing}\n[G]Old',
      });
      addTearDown(
        () => tester.runAsync(() => library.delete(recursive: true)),
      );

      final importedPath =
          '${library.path}${Platform.pathSeparator}folk${Platform.pathSeparator}new_ballad.chopro';
      var editorOpened = false;

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const MainView(),
          ),
          GoRoute(
            path: '/discover',
            name: AppRoutes.discover,
            builder: (context, _) => Scaffold(
              body: ElevatedButton(
                key: const ValueKey<String>('fake_discover_return'),
                onPressed: () {
                  final f = File(importedPath)..parent.createSync(recursive: true);
                  f.writeAsStringSync('{title: New Ballad}\n[Am]Folk tune');
                  context.pop(
                    SongDiscoveryOutcome(
                      importedFile: SongFile(path: importedPath),
                      action: SongDiscoveryFollowUp.openEditor,
                    ),
                  );
                },
                child: const Text('Return Imported'),
              ),
            ),
          ),
          GoRoute(
            path: '/editor',
            name: AppRoutes.editor,
            builder: (context, _) {
              editorOpened = true;
              return const Scaffold(body: Text('Fake Editor'));
            },
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            songRepositoryProvider.overrideWithValue(_SyncDiskSongRepository()),
          ],
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('toolbar_discover_songs_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('fake_discover_return')),
      );
      await tester.pumpAndSettle();

      expect(editorOpened, isTrue);
      expect(find.text('Fake Editor'), findsOneWidget);
    },
  );

  testWidgets(
    'Top toolbar toggles Light/Dark mode and provides narrow overflow menu',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1200, 800));

      await tester.pumpWidget(const ProviderScope(child: MyApp()));
      await tester.pumpAndSettle();

      // Starts in dark mode with switch-to-light tooltip on top toolbar.
      final themeToggle = find.byKey(
        const ValueKey<String>('toolbar_theme_toggle_button'),
      );
      expect(themeToggle, findsOneWidget);
      expect(find.byTooltip('Switch to light mode'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('close_gig_set_button')),
        findsNothing,
      );

      await tester.tap(themeToggle);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Switch to dark mode'), findsOneWidget);

      await tester.tap(themeToggle);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Switch to light mode'), findsOneWidget);

      // Narrow width collapses song/app actions into the toolbar overflow menu.
      await tester.binding.setSurfaceSize(const Size(420, 800));
      await tester.pumpAndSettle();
      final overflowMenu = find.byKey(
        const ValueKey<String>('main_toolbar_overflow_menu'),
      );
      expect(overflowMenu, findsOneWidget);
      await tester.tap(overflowMenu);
      await tester.pumpAndSettle();
      expect(find.text('Preferences'), findsOneWidget);
      expect(find.text('Backup & Restore'), findsOneWidget);

      await tester.tap(find.text('Preferences'));
      await tester.pumpAndSettle();
      expect(find.byType(PreferenceView), findsOneWidget);
    },
  );

  testWidgets(
    'MainView shows unavailable library guidance when persisted folder is missing and recovers on re-selection',
    (WidgetTester tester) async {
      final missingPath =
          '${Directory.systemTemp.path}${Platform.pathSeparator}bandmole_deleted_root_${DateTime.now().microsecondsSinceEpoch}';
      final validLibrary = (await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp(
          'bandmole_recovered_library_test',
        );
        await File('${dir.path}${Platform.pathSeparator}recovered.chopro')
            .writeAsString('{title: Recovered}\n[C]Hello');
        return dir;
      }))!;
      addTearDown(
        () => tester.runAsync(() => validLibrary.delete(recursive: true)),
      );

      SharedPreferences.setMockInitialValues({
        'song_root_directory': missingPath,
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MainView(directoryPicker: () async => validLibrary.path),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Unavailable persisted folder is remembered and surfaced clearly.
      expect(
        find.text('The song library is unavailable. Choose it again.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.folder_off_outlined), findsWidgets);
      final recoverButton = find.byKey(
        const ValueKey<String>('empty_choose_folder_button'),
      );
      expect(recoverButton, findsOneWidget);

      // Re-selecting a valid folder recovers immediately and lists songs.
      await tester.tap(recoverButton);
      await tester.pumpAndSettle();

      expect(find.text('recovered.chopro'), findsOneWidget);
      expect(
        find.text('The song library is unavailable. Choose it again.'),
        findsNothing,
      );
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString('song_root_directory'), validLibrary.path);
    },
  );

  testWidgets(
    'MainView handles folder picker exceptions gracefully with a SnackBar',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MainView(
              directoryPicker: () async {
                throw StateError('WindowsException HRESULT(0x80070002)');
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('toolbar_choose_folder_button')),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(
            'The song library is unavailable. Choose it again.',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'MainView handles scan warnings, PlatformException, search clear, root "/" label, wide song selection, and gig Next/Prev navigation',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;

      SharedPreferences.setMockInitialValues({'song_root_directory': '/'});
      final scanner = _ControllableScanner(
        result: const SongLibraryScanResult(
          songs: [
            SongFile(path: '/'), // empty relative path segment guard
            SongFile(path: '/first.chopro'),
            SongFile(path: '/second.chopro'),
          ],
          warnings: ['Unreadable folder'],
        ),
      );
      final gigRepo = _MemoryGigRepository([
        Gig(
          id: 'g-nav',
          title: 'Nav Gig',
          sets: const [
            SongSet(
              id: 's-nav',
              title: 'Set 1',
              songs: [
                GigSong(id: 'gs-1', relativePath: 'first.chopro'),
                GigSong(id: 'gs-2', relativePath: 'second.chopro'),
                GigSong(
                  id: 'gs-3',
                  relativePath: 'missing_encore.chopro',
                  isBroken: true,
                ),
              ],
            ),
          ],
        ),
      ]);
      final songsByPath = <String, Song>{
        '/first.chopro': Song(
          file: const SongFile(path: '/first.chopro'),
          text: '{title: First}\n[C]First song lyrics',
          isMalformed: false,
        ),
        '/second.chopro': Song(
          file: const SongFile(path: '/second.chopro'),
          text: '{title: Second}\n[G]Second song lyrics',
          isMalformed: false,
        ),
        '/missing_encore.chopro': Song(
          file: const SongFile(path: '/missing_encore.chopro'),
          text: 'Fallback lyrics',
          isMalformed: false,
        ),
      };

      await tester.pumpWidget(
        buildTestApp(
          overrides: [
            songLibraryScannerProvider.overrideWithValue(scanner),
            gigRepositoryProvider.overrideWithValue(gigRepo),
            songRepositoryProvider.overrideWithValue(
              _MapSongRepository(songsByPath),
            ),
          ],
          home: const MainView(),
        ),
      );
      await tester.pumpAndSettle();

      // Scan warning snackbar shown and root "/" displayed cleanly.
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        tester.widget<Text>(
          find.byKey(const ValueKey<String>('songs_panel_root_label')),
        ).data,
        '/',
      );

      // Search & tap clear button.
      await tester.enterText(find.byType(TextField), 'first');
      await tester.pump();
      expect(find.text('second.chopro'), findsNothing);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      expect(find.text('second.chopro'), findsOneWidget);

      // Switch to Gigs tab, then tap first.chopro in Songs -> switches wide tab back to Song (0).
      await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('song:/first.chopro')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SongView>(find.byType(SongView)).text,
        contains('First song lyrics'),
      );

      // Open Gigs tab, select gig song to enter set mode, then step Next -> Next (broken fallback) -> Previous!
      await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('gig_song_gs-1')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SongView>(find.byType(SongView)).text,
        contains('First song lyrics'),
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('gig_next_song_button')),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<SongView>(find.byType(SongView)).text,
        contains('Second song lyrics'),
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('gig_next_song_button')),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<SongView>(find.byType(SongView)).text,
        contains('Fallback lyrics'),
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('gig_prev_song_button')),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<SongView>(find.byType(SongView)).text,
        contains('Second song lyrics'),
      );

      // PlatformException from scanner sets root unavailable and surfaces SnackBar.
      scanner.errorToThrow = PlatformException(code: 'UNAVAILABLE');
      await tester.tap(
        find.byKey(const ValueKey<String>('close_gig_set_button')),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MainView)),
        listen: false,
      );
      container.read(dataTransferImportRevisionProvider.notifier).bump();
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(
            'The song library is unavailable. Choose it again.',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'MainView narrow overflow menu executes folder, new, edit, metadata (cancelled), and backup actions, and survives unmount during async load',
    (WidgetTester tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(420, 800));

      final library = await _createSongLibrary(tester, {
        'tune.chopro': '{title: Tune}\n[C]Hello',
      });
      addTearDown(() => tester.runAsync(() => library.delete(recursive: true)));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            songRepositoryProvider.overrideWithValue(_SyncDiskSongRepository()),
            dataTransferFileGatewayProvider.overrideWithValue(
              WebDataTransferFileGateway(store: WebSongLibraryStore()),
            ),
            metadataRemoteSourceProvider.overrideWithValue(
              const _EmptyMetadataRemoteSource(),
            ),
            chordChartFavoritesRepositoryProvider.overrideWithValue(
              SharedPreferencesChordChartFavoritesRepository(),
            ),
            chordProPreferencesRepositoryProvider.overrideWithValue(
              SharedPreferencesChordProPreferencesRepository(),
            ),
          ],
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open song so Edit and Metadata menu items are enabled.
      await tester.tap(find.text('tune.chopro'));
      await tester.pumpAndSettle();

      Future<void> pickMenu(String label) async {
        await tester.tap(
          find.byKey(const ValueKey<String>('main_toolbar_overflow_menu')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      // 1. New song via overflow menu -> close back.
      await pickMenu('New ChordPro song');
      expect(find.byType(ChordProEditorView), findsOneWidget);
      await tester.tap(find.byTooltip('Close editor'));
      await tester.pumpAndSettle();

      // 2. Edit song via overflow menu -> close back.
      await pickMenu('Edit ChordPro song');
      expect(find.byType(ChordProEditorView), findsOneWidget);
      await tester.tap(find.byTooltip('Close editor'));
      await tester.pumpAndSettle();

      // 3. Import metadata via overflow menu -> cancel returns null safely.
      await pickMenu('Import metadata');
      expect(find.byType(MetadataReviewView), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('metadata_cancel_button')),
      );
      await tester.pumpAndSettle();

      // 4. Backup & Restore via overflow menu -> navigate back.
      await pickMenu('Backup & Restore');
      expect(find.byType(DataTransferView), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // 5. Folder action via narrow overflow menu (with injectable picker).
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      var folderPicked = false;
      await tester.pumpWidget(
        buildTestApp(
          home: MainView(
            directoryPicker: () async {
              folderPicked = true;
              return library.path;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await pickMenu('Choose song library folder');
      expect(folderPicked, isTrue);

      // 6. Unmount while _loadPersistedState and _pickLibraryRoot are pending -> no post-dispose crash.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      final settingsCompleter = Completer<String?>();
      await tester.pumpWidget(
        buildTestApp(
          overrides: [
            appSettingsRepositoryProvider.overrideWithValue(
              _SlowSettingsRepo(settingsCompleter),
            ),
          ],
          home: const MainView(),
        ),
      );
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      settingsCompleter.complete(library.path);
      await tester.pumpAndSettle();

      final persistCompleter = Completer<void>();
      final slowPersistSettings = _SlowPersistSettingsRepo(persistCompleter);
      await tester.pumpWidget(
        buildTestApp(
          overrides: [
            appSettingsRepositoryProvider.overrideWithValue(
              slowPersistSettings,
            ),
          ],
          home: MainView(directoryPicker: () async => library.path),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('main_toolbar_overflow_menu')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose song library folder').last);
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      persistCompleter.complete();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'MainView delegates folder selection to songLibraryDirectoryPickerProvider and preserves SAF URIs',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;

      String? receivedTitle;
      String? receivedInitial;
      final scanner = _ControllableScanner(
        result: const SongLibraryScanResult(
          songs: [
            SongFile(
              path: 'content://tree/saf/doc1',
              displayPath: 'opener.chopro',
            ),
          ],
        ),
      );
      final gigRepo = _MemoryGigRepository([
        Gig(
          id: 'g-saf',
          title: 'SAF Gig',
          sets: const [
            SongSet(
              id: 's-saf',
              title: 'Set 1',
              songs: [
                GigSong(
                  id: 'gs-missing',
                  relativePath: 'Set1/missing.chopro',
                  isBroken: true,
                ),
              ],
            ),
          ],
        ),
      ]);
      SongFile? loadedFile;
      final capturingRepo = _FakeSongRepository(
        songToLoad: Song(
          file: const SongFile(path: 'Set1/missing.chopro'),
          text: 'Loaded fallback',
          isMalformed: false,
        ),
      );

      await tester.pumpWidget(
        buildTestApp(
          overrides: [
            songLibraryDirectoryPickerProvider.overrideWithValue(({
              required String title,
              String? initialDirectory,
            }) async {
              receivedTitle = title;
              receivedInitial = initialDirectory;
              return 'content://tree/saf';
            }),
            songLibraryScannerProvider.overrideWithValue(scanner),
            gigRepositoryProvider.overrideWithValue(gigRepo),
            songRepositoryProvider.overrideWithValue(
              _CapturingSongRepository(
                delegate: capturingRepo,
                onLoad: (file) => loadedFile = file,
              ),
            ),
          ],
          home: const MainView(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('toolbar_choose_folder_button')),
      );
      await tester.pumpAndSettle();

      expect(receivedTitle, 'Select song library folder');
      expect(receivedInitial, isNull);
      expect(find.text('opener.chopro'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('gig_song_gs-missing')));
      await tester.pumpAndSettle();

      // AND-07: Never append '/' or '\' onto an opaque Android SAF content:// tree URI.
      expect(loadedFile?.path, 'Set1/missing.chopro');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}

class _CapturingSongRepository implements SongRepository {
  _CapturingSongRepository({required this.delegate, required this.onLoad});
  final SongRepository delegate;
  final void Function(SongFile file) onLoad;

  @override
  Future<Song> loadSong(SongFile file) {
    onLoad(file);
    return delegate.loadSong(file);
  }

  @override
  Future<SongFile?> pickSongFile() => delegate.pickSongFile();
}

class _EmptyMetadataRemoteSource implements MetadataRemoteSource {
  const _EmptyMetadataRemoteSource();

  @override
  Future<List<MetadataCandidate>> searchRecordings(
    MetadataQuery query, {
    int limit = 8,
  }) async => const <MetadataCandidate>[];

  @override
  Future<({List<String> composers, List<String> lyricists})> fetchWorkCredits(
    String recordingId,
  ) async => (composers: const <String>[], lyricists: const <String>[]);
}

class _ControllableScanner implements SongLibraryScanner {
  _ControllableScanner({required this.result});

  SongLibraryScanResult result;
  Object? errorToThrow;

  @override
  Future<SongLibraryScanResult> scan(String rootPath) async {
    if (errorToThrow != null) throw errorToThrow!;
    return result;
  }
}

class _CallbackSongLibraryScanner implements SongLibraryScanner {
  _CallbackSongLibraryScanner(this.onScan);

  final Future<SongLibraryScanResult> Function(String rootPath) onScan;

  @override
  Future<SongLibraryScanResult> scan(String rootPath) => onScan(rootPath);
}

class _MapSongRepository implements SongRepository {
  _MapSongRepository(this.songsByPath);
  final Map<String, Song> songsByPath;

  @override
  Future<Song> loadSong(SongFile file) async {
    return songsByPath[file.path] ??
        Song(file: file, text: 'Unknown', isMalformed: false);
  }

  @override
  Future<SongFile?> pickSongFile() async => null;
}

class _SlowSettingsRepo implements AppSettingsRepository {
  _SlowSettingsRepo(this.stringCompleter);
  final Completer<String?> stringCompleter;

  @override
  Future<bool?> getBool(String key) async => null;
  @override
  Future<double?> getDouble(String key) async => null;
  @override
  Future<int?> getInt(String key) async => null;
  @override
  Future<String?> getString(String key) => stringCompleter.future;
  @override
  Future<List<String>?> getStringList(String key) async => null;
  @override
  Future<void> remove(String key) async {}
  @override
  Future<void> setBool(String key, bool value) async {}
  @override
  Future<void> setDouble(String key, double value) async {}
  @override
  Future<void> setInt(String key, int value) async {}
  @override
  Future<void> setString(String key, String value) async {}
  @override
  Future<void> setStringList(String key, List<String> value) async {}
}

class _SlowPersistSettingsRepo implements AppSettingsRepository {
  _SlowPersistSettingsRepo(this.setStringCompleter);
  final Completer<void> setStringCompleter;

  @override
  Future<bool?> getBool(String key) async => null;
  @override
  Future<double?> getDouble(String key) async => null;
  @override
  Future<int?> getInt(String key) async => null;
  @override
  Future<String?> getString(String key) async => null;
  @override
  Future<List<String>?> getStringList(String key) async => null;
  @override
  Future<void> remove(String key) async {}
  @override
  Future<void> setBool(String key, bool value) async {}
  @override
  Future<void> setDouble(String key, double value) async {}
  @override
  Future<void> setInt(String key, int value) async {}
  @override
  Future<void> setString(String key, String value) => setStringCompleter.future;
  @override
  Future<void> setStringList(String key, List<String> value) async {}
}

class _SyncDiskChordProSongStore implements ChordProSongStore {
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
    final normalizedName = fileName.endsWith('.chopro')
        ? fileName
        : '$fileName.chopro';
    final targetPath =
        '$rootDirectory${Platform.pathSeparator}$normalizedName';
    File(targetPath).writeAsStringSync(text);
    return SongFile(path: targetPath);
  }
}

class _SyncDiskSongRepository implements SongRepository {
  @override
  Future<Song> loadSong(SongFile file) async {
    final text = File(file.path).readAsStringSync();
    return Song(file: file, text: text, isMalformed: false);
  }

  @override
  Future<SongFile?> pickSongFile() async => null;
}

Future<Directory> _createSongLibrary(
  WidgetTester tester,
  Map<String, String> songs,
) async {
  final library = (await tester.runAsync(() async {
    final directory = await Directory.systemTemp.createTemp(
      'bandmole_navigation_test',
    );
    for (final entry in songs.entries) {
      final file = File(
        '${directory.path}${Platform.pathSeparator}${entry.key}',
      );
      await file.parent.create(recursive: true);
      await file.writeAsString(entry.value);
    }
    return directory;
  }))!;

  final preferences = await SharedPreferences.getInstance();
  await preferences.setString('song_root_directory', library.path);
  return library;
}

class _FakeSongRepository implements SongRepository {
  _FakeSongRepository({this.selectedFile, this.songToLoad});

  SongFile? selectedFile;
  Song? songToLoad;

  @override
  Future<Song> loadSong(SongFile file) async {
    return songToLoad!;
  }

  @override
  Future<SongFile?> pickSongFile() async {
    return selectedFile;
  }
}

class _MemoryGigRepository implements GigRepository {
  _MemoryGigRepository([List<Gig> gigs = const []]) : gigs = List.of(gigs);

  final List<Gig> gigs;

  @override
  Future<List<Gig>> loadGigs() async => List.of(gigs);

  @override
  Future<void> saveGig(Gig gig) async {
    gigs.removeWhere((candidate) => candidate.id == gig.id);
    gigs.add(gig);
  }

  @override
  Future<void> deleteGig(String gigId) async {
    gigs.removeWhere((gig) => gig.id == gigId);
  }
}
