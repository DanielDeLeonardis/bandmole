import 'dart:io';

import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temporaryDirectory;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'bandmole_editor_prefs_test',
    );
  });

  tearDown(() async {
    await temporaryDirectory.delete(recursive: true);
  });

  SqliteChordProPreferencesRepository createRepo() {
    return SqliteChordProPreferencesRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async =>
          '${temporaryDirectory.path}${Platform.pathSeparator}editor.db',
    );
  }

  test('persists global custom directives and hint dismissal across reopen', () async {
    final repo = createRepo();
    addTearDown(repo.close);
    expect(await repo.loadGlobalCustomDirectives(), isEmpty);
    expect(await repo.isHintDismissed(), isFalse);

    await repo.addGlobalCustomDirective('  Stage_Cue ');
    await repo.addGlobalCustomDirective('aaa_intro');
    await repo.setHintDismissed(true);
    expect(await repo.loadGlobalCustomDirectives(), ['aaa_intro', 'stage_cue']);
    await repo.close();

    final reopened = createRepo();
    addTearDown(reopened.close);
    expect(await reopened.loadGlobalCustomDirectives(), [
      'aaa_intro',
      'stage_cue',
    ]);
    expect(await reopened.isHintDismissed(), isTrue);

    await reopened.removeGlobalCustomDirective('STAGE_CUE');
    expect(await reopened.loadGlobalCustomDirectives(), ['aaa_intro']);
  });

  test('migrates legacy SharedPreferences directives into SQLite once', () async {
    SharedPreferences.setMockInitialValues({
      SqliteChordProPreferencesRepository.legacyCustomDirectivesKey: [
        'Legacy_One',
        'bad name!',
        'legacy_two',
      ],
    });

    final repo = createRepo();
    addTearDown(repo.close);
    expect(await repo.loadGlobalCustomDirectives(), [
      'legacy_one',
      'legacy_two',
    ]);
    await repo.close();

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getStringList(
        SqliteChordProPreferencesRepository.legacyCustomDirectivesKey,
      ),
      isNull,
    );

    // Re-seeding legacy directives after migration does not re-import them.
    await prefs.setStringList(
      SqliteChordProPreferencesRepository.legacyCustomDirectivesKey,
      ['should_not_import'],
    );
    final reopened = createRepo();
    addTearDown(reopened.close);
    expect(await reopened.loadGlobalCustomDirectives(), [
      'legacy_one',
      'legacy_two',
    ]);
  });

  test('SQLite chord palette handles empty table fallback, blank chords, and close edge cases', () async {
    final unified = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async =>
          '${temporaryDirectory.path}${Platform.pathSeparator}shared.db',
    );
    addTearDown(unified.close);

    final sharedRepo = SqliteChordProPreferencesRepository.shared(
      openDatabase: () => unified.database,
    );
    // Blank / bracket-only chord is ignored.
    await sharedRepo.addChordToPalette(' [] ');
    final rawDb = await unified.database;
    await rawDb.delete('editor_chord_palette');
    expect(
      await sharedRepo.loadChordPalette(),
      BandMoleDatabase.defaultEditorChords,
    );
    // Closing shared repo is a safe no-op (does not close shared DB).
    await sharedRepo.close();
    expect(rawDb.isOpen, isTrue);

    // Closing an unopened standalone repo is a safe no-op.
    final unopened = createRepo();
    await unopened.close();
  });

  test('SharedPreferencesChordProPreferencesRepository persists directives, palette, and hint', () async {
    final repo = SharedPreferencesChordProPreferencesRepository();
    expect(await repo.loadGlobalCustomDirectives(), isEmpty);
    expect(await repo.isHintDismissed(), isFalse);

    await repo.addGlobalCustomDirective('My_Cue');
    await repo.addGlobalCustomDirective('my_cue');
    await repo.addGlobalCustomDirective('alpha');
    expect(await repo.loadGlobalCustomDirectives(), ['alpha', 'my_cue']);

    await repo.removeGlobalCustomDirective('ALPHA');
    expect(await repo.loadGlobalCustomDirectives(), ['my_cue']);

    await repo.addChordToPalette(' [] ');
    await repo.addChordToPalette('C');
    await repo.addChordToPalette('Fmaj7');
    expect(await repo.loadChordPalette(), contains('Fmaj7'));

    await repo.setHintDismissed(true);
    expect(await repo.isHintDismissed(), isTrue);
  });
}
