import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/main.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/text_compatibility_scanner.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_preferences_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/character_compatibility_dialog.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_repository.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_scanner_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_repository_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../helpers/test_app.dart';

class _NoopSongStore implements ChordProSongStore {
  String? lastSavedText;
  bool? lastPreservePlainText;
  SongFile? lastSourceFile;
  int saveCount = 0;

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
    saveCount++;
    lastSavedText = text;
    lastPreservePlainText = preservePlainText;
    lastSourceFile = sourceFile;
    if (sourceFile != null && (sourceFile.isChordPro || preservePlainText)) {
      return sourceFile;
    }
    return SongFile(path: '$rootDirectory/$fileName.chopro');
  }
}

class _FakeScanner implements SongLibraryScanner {
  _FakeScanner(this.files);
  final List<SongFile> files;

  @override
  Future<SongLibraryScanResult> scan(String rootPath) async =>
      SongLibraryScanResult(songs: files);
}

class _FakeSongRepository implements SongRepository {
  _FakeSongRepository(this.songsByPath);
  final Map<String, Song> songsByPath;

  @override
  Future<SongFile?> pickSongFile() async => null;

  @override
  Future<Song> loadSong(SongFile file) async => songsByPath[file.path]!;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('CharacterCompatibilityDialog displays clean state when no issues exist', (tester) async {
    final l10n = EnglishAppLocalizations();
    final report = TextCompatibilityScanner.scan(text: '{title: Clean}\n[G]Hi\n');

    await tester.pumpWidget(
      buildTestApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                showDialog<void>(
                  context: context,
                  builder: (_) => CharacterCompatibilityDialog(
                    report: report,
                    l10n: l10n,
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('char_check_clean_message')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('char_check_apply_button')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey<String>('char_check_cancel_button')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('character_compatibility_dialog')),
      findsNothing,
    );
  });

  testWidgets('CharacterCompatibilityDialog renders all categories, toggles selection, and adapts across narrow and landscape viewports', (tester) async {
    final l10n = EnglishAppLocalizations();
    final bytes = Uint8List.fromList(<int>[
      ...utf8.encode('｛title：It'),
      0x92,
      ...utf8.encode('s\u00A0\u200B\x07\u201Cok\u201D\u2014\u2026｝\r\n[F♯m]Hi\nBad \uFFFD'),
    ]);
    final decoded = utf8.decode(bytes, allowMalformed: true);
    final report = TextCompatibilityScanner.scan(text: decoded, rawBytes: bytes);

    List<TextCompatibilityIssue>? dialogResult;
    for (final size in const [Size(320, 568), Size(640, 360), Size(1280, 720)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        buildTestApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  dialogResult = await showDialog<List<TextCompatibilityIssue>>(
                    context: context,
                    builder: (_) => CharacterCompatibilityDialog(
                      report: report,
                      l10n: l10n,
                      isReadOnlyPlainText: true,
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('char_check_readonly_note')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      if (size == const Size(1280, 720)) {
        // Clear selection disables Apply button.
        await tester.tap(
          find.byKey(const ValueKey<String>('char_check_clear_selection')),
        );
        await tester.pumpAndSettle();
        final applyBtn = tester.widget<FilledButton>(
          find.byKey(const ValueKey<String>('char_check_apply_button')),
        );
        expect(applyBtn.onPressed, isNull);

        // Select all safe fixes re-enables Apply button.
        await tester.tap(
          find.byKey(const ValueKey<String>('char_check_select_all_safe')),
        );
        await tester.pumpAndSettle();

        // Toggle top displayed checkbox off and back on, and scroll down to a virtualized row.
        final topIssue =
            report.issuesByCategory[TextCompatibilityCategory.encoding]!.first;
        final firstBox = find.byKey(
          ValueKey<String>('char_check_item_${topIssue.id}'),
        );
        await tester.tap(firstBox);
        await tester.pumpAndSettle();
        await tester.tap(firstBox);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(ValueKey<String>('char_check_item_${report.issues.first.id}')),
          120,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey<String>('char_check_issues_list')),
                matching: find.byType(Scrollable),
              )
              .first,
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('char_check_apply_button')),
        );
        await tester.pumpAndSettle();
        expect(dialogResult, isNotNull);
        expect(dialogResult, isNotEmpty);
      } else {
        await tester.tap(
          find.byKey(const ValueKey<String>('char_check_cancel_button')),
        );
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('ChordProEditorView Check characters lets user save repaired .txt directly OR convert to ChordPro afterwards', (tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const dirtyTxt = '[Verse]\rG\rDon\u2019t\u200B stop';
    final song = Song(
      file: const SongFile(path: '/songs/notes.txt'),
      text: dirtyTxt,
      isMalformed: false,
    );
    final store = _NoopSongStore();

    await tester.pumpWidget(
      buildTestApp(
        home: ChordProEditorView(
          request: ChordProEditorRequest(rootDirectory: '/songs', song: song),
          store: store,
          preferencesRepository: SharedPreferencesChordProPreferencesRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open Check characters from wide toolbar.
    await tester.tap(
      find.byKey(const ValueKey<String>('editor_check_characters')),
    );
    await tester.pumpAndSettle();

    // Cancel first -> buffer remains unchanged and Save remains disabled.
    await tester.tap(
      find.byKey(const ValueKey<String>('char_check_cancel_button')),
    );
    await tester.pumpAndSettle();
    final sourceField = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('chordpro_source')),
    );
    expect(sourceField.controller!.text, dirtyTxt);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey<String>('chordpro_save')))
          .onPressed,
      isNull,
    );

    // Re-open and apply fixes -> buffer repaired, NOT auto-converted, Convert to ChordPro stays available!
    await tester.tap(
      find.byKey(const ValueKey<String>('editor_check_characters')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('char_check_apply_button')),
    );
    await tester.pumpAndSettle();

    expect(sourceField.controller!.text, "[Verse]\nG\nDon't stop");
    expect(
      find.byKey(const ValueKey<String>('chordpro_convert')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('chordpro_filename')),
          )
          .decoration
          ?.suffixText,
      '.txt',
    );

    // Workflow A: Save directly as repaired .txt (without converting to ChordPro).
    await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
    await tester.pumpAndSettle();

    expect(store.saveCount, 1);
    expect(store.lastPreservePlainText, isTrue);
    expect(store.lastSavedText, "[Verse]\nG\nDon't stop");
    expect(store.lastSourceFile?.path, '/songs/notes.txt');

    // Re-running Check characters after saving reports clean file.
    await tester.tap(
      find.byKey(const ValueKey<String>('editor_check_characters')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('char_check_clean_message')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('char_check_cancel_button')),
    );
    await tester.pumpAndSettle();

    // Workflow B: User can STILL click Convert to ChordPro after repairing .txt,
    // then save as a separate .chopro file.
    await tester.tap(find.byKey(const ValueKey<String>('chordpro_convert')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('conversion_apply_button')),
    );
    await tester.pumpAndSettle();
    expect(sourceField.controller!.text, contains('{start_of_verse: Verse}'));
    expect(sourceField.controller!.text, contains("[G]Don't stop"));
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey<String>('chordpro_filename')),
          )
          .decoration
          ?.suffixText,
      '.chopro',
    );

    await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
    await tester.pumpAndSettle();

    expect(store.saveCount, 2);
    expect(store.lastPreservePlainText, isFalse);
  });

  testWidgets('MainView displays compatibility banner for malformed/syntax-broken songs and opens editor character check directly', (tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const brokenFile = SongFile(path: '/songs/broken.chopro');
    final badBytes = Uint8List.fromList(<int>[
      ...utf8.encode('{title: Broken}\n[G]It'),
      0x92,
      ...utf8.encode('s fine\n'),
    ]);
    final brokenSong = Song(
      file: brokenFile,
      text: utf8.decode(badBytes, allowMalformed: true),
      isMalformed: true,
      rawBytes: badBytes,
    );

    SharedPreferences.setMockInitialValues({
      'song_root_directory': '/songs',
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          songLibraryScannerProvider.overrideWithValue(
            _FakeScanner(const [brokenFile]),
          ),
          songRepositoryProvider.overrideWithValue(
            _FakeSongRepository({brokenFile.path: brokenSong}),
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

    // Select the song with invalid UTF-8 byte 0x92.
    await tester.tap(find.text('broken.chopro'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('main_character_compatibility_banner')),
      findsOneWidget,
    );

    // Tap Inspect & Fix Characters -> navigates to Editor and opens CharacterCompatibilityDialog automatically.
    await tester.tap(
      find.byKey(const ValueKey<String>('main_inspect_characters_button')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('character_compatibility_dialog')),
      findsOneWidget,
    );
    expect(find.textContaining('0x92'), findsOneWidget);

    // Apply fix, then press Back and Discard -> must pop cleanly via GoRouter
    // without deactivated-widget ancestor lookup exceptions.
    await tester.tap(
      find.byKey(const ValueKey<String>('char_check_apply_button')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Close editor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey<String>('main_character_compatibility_banner')),
      findsOneWidget,
    );
  });

  testWidgets('ChordProEditorView narrow overflow menu exposes Check characters action', (tester) async {
    tester.view.physicalSize = const Size(420, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final song = Song(
      file: const SongFile(path: '/songs/tune.chopro'),
      text: '{title: Tune}\n[C]Hello\u2019\n',
      isMalformed: false,
    );

    await tester.pumpWidget(
      buildTestApp(
        home: ChordProEditorView(
          request: ChordProEditorRequest(rootDirectory: '/songs', song: song),
          store: _NoopSongStore(),
          preferencesRepository: SharedPreferencesChordProPreferencesRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('editor_more_actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check characters'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('character_compatibility_dialog')),
      findsOneWidget,
    );
  });

  testWidgets('CharacterCompatibilityDialog supports category toggle, jump-to-line, custom U+FFFD replacement, and large virtualized lists (TD-08, TD-10c)', (tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final l10n = EnglishAppLocalizations();
    const text = 'Line 1\u200B\nLine 2\uFFFD\nLine 3\u2019\n';
    final report = TextCompatibilityScanner.scan(text: text);

    int? jumpedLine;
    int? jumpedCol;
    List<TextCompatibilityIssue>? dialogResult;

    await tester.pumpWidget(
      buildTestApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                dialogResult = await showDialog<List<TextCompatibilityIssue>>(
                  context: context,
                  builder: (_) => CharacterCompatibilityDialog(
                    report: report,
                    l10n: l10n,
                    onJumpToLocation: (line, col) {
                      jumpedLine = line;
                      jumpedCol = col;
                    },
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open and test jump-to-line button.
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('[ZWSP]'), findsOneWidget);

    final firstIssue = report.issues.first;
    await tester.tap(
      find.byKey(ValueKey<String>('char_check_jump_${firstIssue.id}')),
    );
    await tester.pumpAndSettle();
    expect(jumpedLine, firstIssue.lineNumber);
    expect(jumpedCol, firstIssue.column);

    // Re-open, toggle category header off/on, and type custom replacement for U+FFFD.
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final syntaxHeader = find.byKey(
      const ValueKey<String>('char_check_category_syntaxBreaking'),
    );
    await tester.tap(syntaxHeader);
    await tester.pumpAndSettle();
    await tester.tap(syntaxHeader);
    await tester.pumpAndSettle();

    final fffdIssue = report.issues.firstWhere(
      (i) => i.type == TextCompatibilityIssueType.replacementCharacter,
    );
    await tester.enterText(
      find.byKey(
        ValueKey<String>('char_check_custom_replacement_${fffdIssue.id}'),
      ),
      'é',
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('char_check_apply_button')),
    );
    await tester.pumpAndSettle();

    expect(dialogResult, isNotNull);
    final applied = TextCompatibilityScanner.applyFixes(text, dialogResult!);
    expect(applied, "Line 1\nLine 2é\nLine 3'\n");
  });

  testWidgets('ChordProEditorView handles UTF-16LE file conversion and preserves unchecked mixed line endings on save (TD-06, TD-07)', (tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Part 1: UTF-16LE file repair & direct .txt save.
    const utf16Content = 'Hello world\r\nSecond line\r\n';
    final leBytes = <int>[0xFF, 0xFE];
    for (final unit in utf16Content.codeUnits) {
      leBytes
        ..add(unit & 0xFF)
        ..add((unit >> 8) & 0xFF);
    }
    final rawLe = Uint8List.fromList(leBytes);
    final utf16Song = Song(
      file: const SongFile(path: '/songs/notepad.txt'),
      text: utf8.decode(rawLe, allowMalformed: true),
      isMalformed: true,
      rawBytes: rawLe,
    );
    final store1 = _NoopSongStore();

    await tester.pumpWidget(
      buildTestApp(
        home: ChordProEditorView(
          request: ChordProEditorRequest(
            rootDirectory: '/songs',
            song: utf16Song,
            openCharacterCheckOnStart: true,
          ),
          store: store1,
          preferencesRepository: SharedPreferencesChordProPreferencesRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('UTF-16LE'), findsWidgets);
    await tester.tap(
      find.byKey(const ValueKey<String>('char_check_apply_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
    await tester.pumpAndSettle();

    expect(store1.lastPreservePlainText, isTrue);
    expect(store1.lastSavedText, utf16Content);

    // Part 2: Mixed line endings unchecked -> save preserves mixed endings verbatim.
    const mixedSource = 'Line 1\r\nDon\u2019t\nLine 3\n';
    final mixedSong = Song(
      file: const SongFile(path: '/songs/mixed.chopro'),
      text: mixedSource,
      isMalformed: false,
    );
    final store2 = _NoopSongStore();

    await tester.pumpWidget(
      buildTestApp(
        home: ChordProEditorView(
          key: const ValueKey<String>('mixed_editor'),
          request: ChordProEditorRequest(
            rootDirectory: '/songs',
            song: mixedSong,
            openCharacterCheckOnStart: true,
          ),
          store: store2,
          preferencesRepository: SharedPreferencesChordProPreferencesRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Uncheck the lineEndings category so only the smart quote is applied.
    await tester.tap(
      find.byKey(const ValueKey<String>('char_check_category_lineEndings')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('char_check_apply_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('chordpro_save')));
    await tester.pumpAndSettle();

    expect(store2.lastSavedText, "Line 1\r\nDon't\nLine 3\n");
  });

  testWidgets('MainView clamps compatibility banner count to >= 1 when isMalformed has zero parsed issues (TD-10b)', (tester) async {
    tester.view.physicalSize = const Size(1280, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const malformedFile = SongFile(path: '/songs/weird.txt');
    final malformedSong = Song(
      file: malformedFile,
      text: 'Clean looking text',
      isMalformed: true,
    );

    SharedPreferences.setMockInitialValues({'song_root_directory': '/songs'});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          songLibraryScannerProvider.overrideWithValue(
            _FakeScanner(const [malformedFile]),
          ),
          songRepositoryProvider.overrideWithValue(
            _FakeSongRepository({malformedFile.path: malformedSong}),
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

    await tester.tap(find.text('weird.txt'));
    await tester.pumpAndSettle();

    expect(
      find.text('1 character compatibility issue detected in this song.'),
      findsOneWidget,
    );
  });
}
