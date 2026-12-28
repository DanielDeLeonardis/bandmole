import 'dart:convert';
import 'dart:io';

import 'package:bandmole/main.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/song_groups/data/sqlite_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gigs_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/integration_test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'ChordPro editor converts, saves, overwrites, uses keyboard actions, persists directives in unified SQLite, and clears gig broken links',
    skip: Platform.isAndroid || Platform.isIOS,
    (tester) async {
      final tempDir = await Directory.systemTemp.createTemp(
        'bandmole_release_3_it',
      );
      addTearDown(() => deleteDirectoryWithRetry(tempDir));
      final sep = Platform.pathSeparator;
      final root = Directory('${tempDir.path}${sep}songs')
        ..createSync(recursive: true);

      final original = File('${root.path}${sep}song.txt');
      await original.writeAsString('C     G\nHello world');

      SharedPreferences.setMockInitialValues({});

      var unifiedDb = createIsolatedBandMoleDb(tempDir);
      addTearDown(() => unifiedDb.close());
      final settingsRepo = SqliteAppSettingsRepository(
        openDatabase: () => unifiedDb.database,
      );
      await settingsRepo.setString('song_root_directory', root.path);

      final gigRepo = SqliteGigRepository.shared(
        openDatabase: () => unifiedDb.database,
      );
      await gigRepo.saveGig(
        Gig(
          id: 'gig-1',
          title: 'Show',
          sets: const [
            SongSet(
              id: 'set-1',
              title: 'Set 1',
              songs: [
                GigSong(
                  id: 'missing-1',
                  relativePath: 'song.chopro',
                  isBroken: true,
                ),
              ],
            ),
          ],
        ),
      );

      final prefsRepo = SqliteChordProPreferencesRepository.shared(
        openDatabase: () => unifiedDb.database,
        settingsRepository: settingsRepo,
      );

      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [bandMoleDatabaseProvider.overrideWithValue(unifiedDb)],
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();

      await waitForFinder(tester, find.text('song.txt'));

      // Load gigs: song.chopro is initially missing (broken)
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MyApp)),
        listen: false,
      );
      await container
          .read(gigsControllerProvider.notifier)
          .loadGigs(
            rootDirectory: root.path,
            availableRelativePaths: {'song.txt'},
          );
      await tester.pumpAndSettle();
      expect(
        container
            .read(gigsControllerProvider)
            .gigs
            .single
            .sets
            .single
            .songs
            .single
            .isBroken,
        isTrue,
      );

      // Select plain-text song and open editor via MainView
      await tester.tap(find.text('song.txt'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('edit_chordpro_button')),
      );
      await tester.pumpAndSettle();

      // Source is read-only until explicit Convert
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .readOnly,
        isTrue,
      );

      // Dismiss hint and persist
      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Convert to ChordPro'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_apply_button')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('chordpro_source')),
        '{title: Converted}\n{scroll_speed: 8}\n{start_of_verse}\n[C]Hello\n{end_of_verse}\n\n{start_of_chorus}\n[G]World\n{end_of_chorus}',
      );
      await tester.pump();

      // Reorder sections via keyboard-accessible move-down button and assert Chorus precedes Verse!
      await tester.tap(find.byKey(const ValueKey<String>('section_down_0')));
      await tester.pump();
      final reorderedSource = tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('chordpro_source')),
          )
          .controller!
          .text;
      final chorusIndex = reorderedSource.indexOf('{start_of_chorus}');
      final verseIndex = reorderedSource.indexOf('{start_of_verse}');
      expect(chorusIndex, greaterThanOrEqualTo(0));
      expect(verseIndex, greaterThan(chorusIndex));

      // Add a global custom directive persisted in unified SQLite (switch to Directives tab)
      await tester.tap(
        find.byKey(const ValueKey<String>('palette_tab_directives')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('add_custom_directive_chip')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_directive_input')),
        'stage_note',
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_directive_add')),
      );
      await waitUntil(
        tester,
        () async =>
            (await prefsRepo.loadGlobalCustomDirectives()).contains('stage_note'),
        reason: 'Global custom directive stage_note was not persisted.',
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .controller!
            .text,
        contains('{stage_note: }'),
      );
      expect(find.text('stage_note'), findsWidgets);

      // Phase 2: filter directives by "box" -> insert comment_box at end, then test palette collapse toggle.
      final sourceController = tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('chordpro_source')),
          )
          .controller!;
      sourceController.selection = TextSelection.collapsed(
        offset: sourceController.text.length,
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('directive_filter_input')),
        'box',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('directive_chip_comment_box')),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey<String>('chordpro_source')),
            )
            .controller!
            .text,
        contains('{comment_box: }'),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('editor_toggle_palette')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chordpro_directives')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('editor_toggle_palette')),
      );
      await tester.pumpAndSettle();

      // Save via Ctrl+S keyboard shortcut
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await waitForFinder(tester, find.text('Song saved.'));
      await tester.pumpAndSettle();

      final converted = File('${root.path}${sep}song.chopro');
      expect(await original.readAsString(), 'C     G\nHello world');
      expect(await converted.readAsString(), contains('{stage_note: }'));

      // Close editor via Escape shortcut -> gig broken link is automatically cleared
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await waitForFinder(tester, find.text('song.chopro'));
      expect(find.text('8', skipOffstage: false), findsOneWidget);
      expect(
        container
            .read(gigsControllerProvider)
            .gigs
            .single
            .sets
            .single
            .songs
            .single
            .isBroken,
        isFalse,
      );

      // Re-open plain-text song, convert again, and verify explicit overwrite dialog
      await tester.tap(find.text('song.txt'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('edit_chordpro_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Convert to ChordPro'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_apply_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
      await tester.pumpAndSettle();

      expect(find.text('Overwrite existing file?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('chordpro_confirm_overwrite')),
      );
      await waitForFinder(tester, find.text('Song saved.'));
      await tester.pumpAndSettle();
      expect(await converted.readAsString(), '[C]Hello [G]world');

      // Reopen unified SQLite database from disk to verify persistence across restart
      await tester.pumpWidget(const SizedBox.shrink());
      await unifiedDb.close();
      unifiedDb = createIsolatedBandMoleDb(tempDir);
      final reopenedSettings = SqliteAppSettingsRepository(
        openDatabase: () => unifiedDb.database,
      );
      final reopenedPrefs = SqliteChordProPreferencesRepository.shared(
        openDatabase: () => unifiedDb.database,
        settingsRepository: reopenedSettings,
      );
      expect(await reopenedPrefs.loadGlobalCustomDirectives(), ['stage_note']);
      expect(await reopenedPrefs.isHintDismissed(), isTrue);
    },
  );

  testWidgets(
    'Character compatibility banner repairs .txt in place, handles Discard cleanly, and still allows subsequent Convert to ChordPro',
    skip: Platform.isAndroid || Platform.isIOS,
    (tester) async {
      final tempDir = await Directory.systemTemp.createTemp(
        'bandmole_char_hygiene_it',
      );
      addTearDown(() => deleteDirectoryWithRetry(tempDir));
      final sep = Platform.pathSeparator;
      final root = Directory('${tempDir.path}${sep}songs')
        ..createSync(recursive: true);

      final dirtyFile = File('${root.path}${sep}legacy.txt');
      final rawBytes = <int>[
        ...utf8.encode('[Verse]  \rG\t\rIt'),
        0x92,
        ...utf8.encode('s\u200B alive   '),
      ];
      await dirtyFile.writeAsBytes(rawBytes);

      SharedPreferences.setMockInitialValues({});

      final unifiedDb = createIsolatedBandMoleDb(tempDir);
      addTearDown(() => unifiedDb.close());
      final settingsRepo = SqliteAppSettingsRepository(
        openDatabase: () => unifiedDb.database,
      );
      await settingsRepo.setString('song_root_directory', root.path);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [bandMoleDatabaseProvider.overrideWithValue(unifiedDb)],
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open the file with Windows-1252 byte 0x92, classic-Mac CR, and ZWSP.
      await waitForFinder(tester, find.text('legacy.txt'));
      await tester.tap(find.text('legacy.txt'));
      await waitForFinder(
        tester,
        find.byKey(const ValueKey<String>('main_character_compatibility_banner')),
      );

      // Open via Inspect & Fix Characters -> apply fixes -> Discard -> zero errors, file untouched.
      await tester.tap(
        find.byKey(const ValueKey<String>('main_inspect_characters_button')),
      );
      await waitForFinder(
        tester,
        find.byKey(const ValueKey<String>('character_compatibility_dialog')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('char_check_apply_button')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Close editor'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(await dirtyFile.readAsBytes(), rawBytes);

      // Re-open, apply fixes, and Save directly as repaired .txt (no .chopro yet).
      await tester.tap(
        find.byKey(const ValueKey<String>('main_inspect_characters_button')),
      );
      await waitForFinder(
        tester,
        find.byKey(const ValueKey<String>('character_compatibility_dialog')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('char_check_apply_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
      await waitForFinder(tester, find.text('Song saved.'));
      await tester.pumpAndSettle();

      expect(await readFileStringWithRetry(dirtyFile), "[Verse]\nG\nIt's alive");
      final choproFile = File('${root.path}${sep}legacy.chopro');
      expect(await choproFile.exists(), isFalse);

      // Close editor -> MainView reloads clean .txt and compatibility banner is gone.
      await tester.tap(find.byTooltip('Close editor'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('main_character_compatibility_banner')),
        findsNothing,
      );

      // Re-open clean .txt in editor, Convert to ChordPro, and Save separate .chopro.
      await tester.tap(
        find.byKey(const ValueKey<String>('edit_chordpro_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('chordpro_convert')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_apply_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
      await waitForFinder(tester, find.text('Song saved.'));
      await tester.pumpAndSettle();

      expect(await choproFile.exists(), isTrue);
      expect(
        await readFileStringWithRetry(choproFile),
        contains("[G]It's alive"),
      );

      // Phase 8: Change Key requires {key} first, then transposes Bb -> G and saves.
      await tester.tap(
        find.byKey(const ValueKey<String>('editor_change_key')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('editor_change_key_missing_dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(
          const ValueKey<String>('editor_change_key_insert_directive'),
        ),
      );
      await tester.pumpAndSettle();

      final srcController = tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('chordpro_source')),
          )
          .controller!;
      srcController.text =
          '{title: Key Shift}\n{key: Bb}\n[Bb]Hello [Eb]world [F7]now\n';
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('editor_change_key')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('change_key_target_dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('G').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('change_key_apply_button')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
      await waitForFinder(tester, find.text('Song saved.'));
      await tester.pumpAndSettle();
      final transposedSaved = await readFileStringWithRetry(choproFile);
      expect(transposedSaved, contains('{key: G}'));
      expect(transposedSaved, contains('[G]Hello [C]world [D7]now'));
    },
  );
}
