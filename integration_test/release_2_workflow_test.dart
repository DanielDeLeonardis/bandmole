import 'dart:io';

import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/views/song_view.dart';
import 'package:bandmole/src/features/song_groups/data/sqlite_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/presentation/views/gigs_panel_view.dart';
import 'package:bandmole/src/features/song_loader/presentation/views/main_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/integration_test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Release 2 creates, orders, navigates set mode, relinks broken songs, and restores from unified SQLite',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1280, 900));

      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'bandmole_release_2_integration',
      );
      addTearDown(() => deleteDirectoryWithRetry(temporaryDirectory));
      final sep = Platform.pathSeparator;
      final library = Directory('${temporaryDirectory.path}${sep}songs')
        ..createSync(recursive: true);
      for (final name in ['opening.txt', 'encore.txt', 'replacement.chopro']) {
        await File('${library.path}$sep$name')
            .writeAsString('Lyrics for $name');
      }

      var unifiedDb = createIsolatedBandMoleDb(temporaryDirectory);
      addTearDown(() => unifiedDb.close());
      await unifiedDb.database;
      var gigRepo = SqliteGigRepository.shared(
        openDatabase: () => unifiedDb.database,
      );

      Future<void> pumpApp(BandMoleDatabase db) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [bandMoleDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: MainView(directoryPicker: () async => library.path),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpApp(unifiedDb);
      await waitForFinder(
        tester,
        find.byKey(const ValueKey<String>('toolbar_choose_folder_button')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('toolbar_choose_folder_button')),
      );
      await tester.pumpAndSettle();
      await waitForFinder(tester, find.text('opening.txt'));
      await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('create_gig_button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Release Two');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      await _waitForGig(gigRepo, tester, (gig) => gig.title == 'Release Two');
      await tester.pumpAndSettle();
      expect(find.text('Release Two'), findsOneWidget);
      expect(find.byType(GigsPanelView), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('add_set_button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Encore');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      var gig = await _waitForGig(
        gigRepo,
        tester,
        (gig) => gig.sets.any((set) => set.title == 'Encore'),
      );
      await tester.pumpAndSettle();

      // On narrow viewports (< 960 px), Songs is a separate tab from Gigs.
      final songsTabFinder = find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Songs'),
      );
      final isNarrowLayout = songsTabFinder.evaluate().isNotEmpty;
      if (isNarrowLayout) {
        await tester.tap(songsTabFinder);
        await tester.pumpAndSettle();
      }

      for (final name in ['opening.txt', 'encore.txt']) {
        final songPath = '${library.path}$sep$name';
        final addButton = find.byKey(ValueKey<String>('add_song_btn_$songPath'));
        await waitForFinder(tester, addButton);
        await tester.tap(addButton);
        await tester.pumpAndSettle();
        gig = await _waitForGig(
          gigRepo,
          tester,
          (gig) => gig.allSongs.any((song) => song.displayName == name),
        );
      }

      if (isNarrowLayout) {
        await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
        await tester.pumpAndSettle();
      }

      final encoreSet = gig.sets.singleWhere((set) => set.title == 'Encore');
      final encoreSongs = encoreSet.songs;
      expect(encoreSongs.map((song) => song.displayName), [
        'opening.txt',
        'encore.txt',
      ]);

      final secondSongRow = find.byKey(
        ValueKey<String>('gig_song_${encoreSongs[1].id}'),
      );
      final gigsScrollable = find
          .descendant(
            of: find.byType(GigsPanelView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        secondSongRow,
        300,
        scrollable: gigsScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: secondSongRow,
          matching: find.byIcon(Icons.arrow_upward),
        ),
      );
      await tester.pumpAndSettle();

      gig = await _waitForGig(
        gigRepo,
        tester,
        (gig) =>
            gig.sets
                .singleWhere((set) => set.title == 'Encore')
                .songs
                .first
                .displayName ==
            'encore.txt',
      );

      final encoreSetCard = find.byKey(
        ValueKey<String>('set_card_${encoreSet.id}'),
      );
      await tester.scrollUntilVisible(
        encoreSetCard,
        300,
        scrollable: gigsScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: encoreSetCard,
              matching: find.byIcon(Icons.arrow_upward),
            )
            .first,
      );
      await tester.pumpAndSettle();
      gig = await _waitForGig(
        gigRepo,
        tester,
        (gig) => gig.sets.first.title == 'Encore',
      );
      await tester.pumpAndSettle();

      // Select first song in Encore -> enters Set Mode, locks panels, navigates Next/Prev, closes set.
      final firstEncoreSong = gig.sets.first.songs.first;
      final firstEncoreRow = find.byKey(
        ValueKey<String>('gig_song_${firstEncoreSong.id}'),
      );
      await tester.scrollUntilVisible(
        firstEncoreRow,
        -300,
        scrollable: gigsScrollable,
      );
      await tester.ensureVisible(firstEncoreRow);
      await tester.pumpAndSettle();
      await tester.tap(firstEncoreRow);
      await tester.pumpAndSettle();
      await waitForFinder(tester, find.byType(SongView));

      expect(
        tester
            .widget<AbsorbPointer>(
              find.byKey(const ValueKey<String>('panel_tabs_guard')),
            )
            .absorbing,
        isTrue,
      );
      expect(
        find.byKey(const ValueKey<String>('close_gig_set_button')),
        findsOneWidget,
      );
      expect(
        tester.widget<SongView>(find.byType(SongView)).text,
        contains('Lyrics for encore.txt'),
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('gig_next_song_button')),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<SongView>(find.byType(SongView)).text,
        contains('Lyrics for opening.txt'),
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('gig_prev_song_button')),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<SongView>(find.byType(SongView)).text,
        contains('Lyrics for encore.txt'),
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('close_gig_set_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('close_gig_set_button')),
        findsNothing,
      );
      expect(
        tester
            .widget<AbsorbPointer>(
              find.byKey(const ValueKey<String>('panel_tabs_guard')),
            )
            .absorbing,
        isFalse,
      );

      // Delete opening.txt from disk before restart so broken-link detection & manual relink run.
      await File('${library.path}${sep}opening.txt').delete();

      await tester.pumpWidget(const SizedBox.shrink());
      await unifiedDb.close();
      unifiedDb = createIsolatedBandMoleDb(temporaryDirectory);
      await unifiedDb.database;
      gigRepo = SqliteGigRepository.shared(
        openDatabase: () => unifiedDb.database,
      );
      await pumpApp(unifiedDb);
      await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
      await tester.pumpAndSettle();

      await waitForFinder(tester, find.text('Release Two'));
      expect(find.text('Set 1: Encore'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(GigsPanelView),
          matching: find.text('encore.txt'),
        ),
        findsOneWidget,
      );
      await waitForFinder(tester, find.byTooltip('Re-link Song'));

      // Relink missing opening.txt -> replacement.chopro.
      await tester.tap(find.byTooltip('Re-link Song'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('replacement.chopro').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      await _waitForGig(
        gigRepo,
        tester,
        (g) => g.allSongs.any((s) => s.relativePath == 'replacement.chopro'),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Re-link Song'), findsNothing);
    },
  );

  testWidgets('Release 2 gig and set creation supports keyboard-only use', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(800, 900));
    final temporaryDirectory = await Directory.systemTemp.createTemp(
      'bandmole_release_2_keyboard',
    );
    addTearDown(() => deleteDirectoryWithRetry(temporaryDirectory));
    final unifiedDb = createIsolatedBandMoleDb(temporaryDirectory);
    addTearDown(unifiedDb.close);
    final gigRepo = SqliteGigRepository.shared(
      openDatabase: () => unifiedDb.database,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [bandMoleDatabaseProvider.overrideWithValue(unifiedDb)],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MainView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _tabUntilGigsSelected(tester);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TabBar>(find.byType(TabBar)).controller!.index,
      isNot(0),
    );

    final createGigButton = find.byKey(
      const ValueKey<String>('create_gig_button'),
    );
    await _tabUntilFocused(tester, createGigButton);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Keyboard Show');
    await _tabUntilFocused(
      tester,
      find.widgetWithText(ElevatedButton, 'Save'),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await _waitForGig(gigRepo, tester, (gig) => gig.title == 'Keyboard Show');
    await tester.pumpAndSettle();

    final addSetButton = find.byKey(const ValueKey<String>('add_set_button'));
    await _tabUntilFocused(tester, addSetButton);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Keyboard Encore');
    await _tabUntilFocused(
      tester,
      find.widgetWithText(ElevatedButton, 'Save'),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await _waitForGig(
      gigRepo,
      tester,
      (gig) => gig.sets.any((set) => set.title == 'Keyboard Encore'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Keyboard Show'), findsOneWidget);
    expect(find.text('Set 2: Keyboard Encore'), findsOneWidget);
    expect((await gigRepo.loadGigs()).single.sets, hasLength(2));
  });
}

Future<Gig> _waitForGig(
  SqliteGigRepository repository,
  WidgetTester tester,
  bool Function(Gig) condition,
) async {
  Gig? matched;
  await waitUntil(
    tester,
    () async {
      final gigs = await repository.loadGigs();
      for (final gig in gigs) {
        if (condition(gig)) {
          matched = gig;
          return true;
        }
      }
      return false;
    },
    reason: 'The requested gig state was not persisted.',
    step: const Duration(milliseconds: 20),
    maxAttempts: 100,
  );
  return matched!;
}

Future<void> _tabUntilGigsSelected(WidgetTester tester) async {
  final tabBarFinder = find.byType(TabBar);
  final tabBar = tester.widget<TabBar>(tabBarFinder);
  final gigsTabFinder = find.byKey(const ValueKey<String>('gigs_tab'));
  final gigsIndex = tabBar.tabs.indexWhere(
    (tab) => tab.key == const ValueKey<String>('gigs_tab'),
  );
  if (gigsIndex < 0) {
    throw TestFailure('The Gigs tab is not present in the current layout.');
  }

  final gigsTabInkWell = find
      .ancestor(of: gigsTabFinder, matching: find.byType(InkWell))
      .first;
  await _tabUntilFocused(tester, gigsTabInkWell);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
  if (tester.widget<TabBar>(tabBarFinder).controller!.index == gigsIndex) {
    return;
  }
  await tester.sendKeyEvent(LogicalKeyboardKey.space);
  await tester.pumpAndSettle();
  if (tester.widget<TabBar>(tabBarFinder).controller!.index == gigsIndex) {
    return;
  }
  throw TestFailure('Tab traversal did not select the Gigs panel.');
}

Future<void> _tabUntilFocused(WidgetTester tester, Finder finder) async {
  final focusHistory = <String>[];
  for (var attempt = 0; attempt < 80; attempt++) {
    final primaryContext = tester.binding.focusManager.primaryFocus?.context;
    if (primaryContext != null) {
      final focusPath = <String>[];
      primaryContext.visitAncestorElements((ancestor) {
        focusPath.add(ancestor.widget.runtimeType.toString());
        return focusPath.length < 4;
      });
      focusHistory.add(focusPath.join('<-'));
    } else {
      focusHistory.add('none');
    }

    final targetMatches = finder.evaluate();
    if (targetMatches.isNotEmpty) {
      final targetElement = targetMatches.first;
      if (primaryContext != null &&
          (identical(primaryContext, targetElement) ||
              _isDescendantOf(primaryContext, targetElement))) {
        return;
      }
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }
  throw TestFailure(
    'Tab traversal did not focus $finder. Recent focus: '
    '${focusHistory.take(12).join(', ')}',
  );
}

bool _isDescendantOf(BuildContext candidate, Element ancestor) {
  var found = false;
  candidate.visitAncestorElements((element) {
    if (identical(element, ancestor)) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}
