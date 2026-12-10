import 'dart:convert';
import 'dart:io';

import 'package:bandmole/src/features/song_groups/data/sqlite_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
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
      'bandmole_sqlite_gigs_test',
    );
  });

  tearDown(() async {
    await temporaryDirectory.delete(recursive: true);
  });

  test('persists gig hierarchy and ordering across repository reopen', () async {
    final gig = _gig();
    final firstRepository = _repository(temporaryDirectory);
    addTearDown(firstRepository.close);

    await firstRepository.saveGig(gig);
    await firstRepository.close();

    final reopenedRepository = _repository(temporaryDirectory);
    addTearDown(reopenedRepository.close);
    expect(await reopenedRepository.loadGigs(), [gig]);
  });

  test('migrates legacy preferences once and removes them after commit', () async {
    final preferences = await SharedPreferences.getInstance();
    final gig = _gig();
    await preferences.setString(
      SqliteGigRepository.legacyStorageKey,
      jsonEncode([gig.toJson()]),
    );
    final repository = SqliteGigRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => _databasePath(temporaryDirectory),
      preferences: preferences,
    );
    addTearDown(repository.close);

    expect(await repository.loadGigs(), [gig]);
    expect(
      preferences.containsKey(SqliteGigRepository.legacyStorageKey),
      isFalse,
    );
  });

  test('retains corrupt legacy data instead of silently replacing it', () async {
    final preferences = await SharedPreferences.getInstance();
    const corruptData = '{not valid json';
    await preferences.setString(
      SqliteGigRepository.legacyStorageKey,
      corruptData,
    );
    final repository = SqliteGigRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => _databasePath(temporaryDirectory),
      preferences: preferences,
    );
    addTearDown(repository.close);

    await expectLater(
      repository.loadGigs(),
      throwsA(isA<FormatException>()),
    );
    expect(
      preferences.getString(SqliteGigRepository.legacyStorageKey),
      corruptData,
    );
  });

  test('rejects non-list or non-map legacy gig payloads and skips duplicate migration', () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(SqliteGigRepository.legacyStorageKey, '{}');
    final nonListRepo = SqliteGigRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async =>
          '${temporaryDirectory.path}${Platform.pathSeparator}non_list.db',
      preferences: preferences,
    );
    addTearDown(nonListRepo.close);
    await expectLater(nonListRepo.loadGigs(), throwsA(isA<FormatException>()));

    await preferences.setString(SqliteGigRepository.legacyStorageKey, '[123]');
    final nonMapRepo = SqliteGigRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async =>
          '${temporaryDirectory.path}${Platform.pathSeparator}non_map.db',
      preferences: preferences,
    );
    addTearDown(nonMapRepo.close);
    await expectLater(nonMapRepo.loadGigs(), throwsA(isA<FormatException>()));

    // First valid migration marks legacy_migration_complete; re-seeding legacy key skips re-import.
    await preferences.setString(
      SqliteGigRepository.legacyStorageKey,
      jsonEncode([_gig().toJson()]),
    );
    final migratedRepo = SqliteGigRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async =>
          '${temporaryDirectory.path}${Platform.pathSeparator}migrated_once.db',
      preferences: preferences,
    );
    addTearDown(migratedRepo.close);
    expect(await migratedRepo.loadGigs(), hasLength(1));
    await migratedRepo.close();

    await preferences.setString(
      SqliteGigRepository.legacyStorageKey,
      jsonEncode([
        Gig(
          id: 'gig-extra',
          title: 'Should Skip',
          sets: const [SongSet(id: 'set-extra', title: 'Set 1')],
        ).toJson(),
      ]),
    );
    final reopened = SqliteGigRepository(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async =>
          '${temporaryDirectory.path}${Platform.pathSeparator}migrated_once.db',
      preferences: preferences,
    );
    addTearDown(reopened.close);
    expect((await reopened.loadGigs()).map((g) => g.id), ['gig-1']);

    // Closing an unopened repository is a safe no-op.
    final unopened = _repository(temporaryDirectory);
    await unopened.close();
  });

  test('rolls back a failed gig replacement without losing prior data', () async {
    final repository = _repository(temporaryDirectory);
    addTearDown(repository.close);
    final original = _gig();
    await repository.saveGig(original);
    final invalidReplacement = Gig(
      id: original.id,
      title: 'Replacement',
      sets: const [
        SongSet(
          id: 'set-a',
          title: 'A',
          songs: [GigSong(id: 'duplicate-song', relativePath: 'one.txt')],
        ),
        SongSet(
          id: 'set-b',
          title: 'B',
          songs: [GigSong(id: 'duplicate-song', relativePath: 'two.txt')],
        ),
      ],
    );

    await expectLater(
      repository.saveGig(invalidReplacement),
      throwsA(isA<DatabaseException>()),
    );

    expect(await repository.loadGigs(), [original]);
  });
}

SqliteGigRepository _repository(Directory directory) => SqliteGigRepository(
  databaseFactory: databaseFactoryFfi,
  databasePath: () async => _databasePath(directory),
);

String _databasePath(Directory directory) =>
    '${directory.path}${Platform.pathSeparator}gigs.db';

Gig _gig() => Gig(
  id: 'gig-1',
  title: 'Friday Show',
  date: DateTime(2026, 10, 2),
  venue: 'The Hall',
  notes: 'Doors at seven',
  startTime: '19:30',
  sets: const [
    SongSet(
      id: 'set-1',
      title: 'Opening',
      songs: [
        GigSong(
          id: 'song-1',
          relativePath: 'openers/first.cho',
          isBroken: true,
          brokenReason: 'File missing',
        ),
      ],
    ),
    SongSet(id: 'set-2', title: 'Encore'),
  ],
);