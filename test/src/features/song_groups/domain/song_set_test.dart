import 'dart:io';

import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_group_utils.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gig_repository_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('SongSet equality distinguishes identical and different instances', () {
    const first = SongSet(id: 'set-1', title: 'Set 1');
    const sameValues = SongSet(id: 'set-1', title: 'Set 1');
    const differentTitle = SongSet(id: 'set-1', title: 'Set 2');

    expect(first == first, isTrue);
    expect(first == sameValues, isTrue);
    expect(first == differentTitle, isFalse);
  });

  test('SongSet.fromJson accepts missing song lists', () {
    final song = GigSong(id: 'song-1', relativePath: 'opening.txt');
    final set = SongSet.fromJson({
      'id': 'set-1',
      'title': 'Set 1',
      'songs': [song.toJson()],
    });

    expect(set.songs, [song]);
    expect(SongSet.fromJson({'id': 'set-2', 'title': 'Set 2'}).songs, isEmpty);
  });

  test('Gig, SongSet, SongGroupUtils, and gigRepositoryProvider cover equality, validation, and default/SQLite wiring', () async {
    const song1 = GigSong(id: 's1', relativePath: 'a.txt');
    const song2 = GigSong(id: 's2', relativePath: 'b.txt');
    const setA = SongSet(id: 'set-1', title: 'Set 1', songs: [song1]);
    const setB = SongSet(id: 'set-1', title: 'Set 1', songs: [song1, song2]);
    const setC = SongSet(id: 'set-1', title: 'Set 1', songs: [song2]);
    expect(setA.hashCode, const SongSet(id: 'set-1', title: 'Set 1', songs: [song1]).hashCode);
    expect(setA == setB, isFalse);
    expect(setA == setC, isFalse);
    expect(song1.hashCode, const GigSong(id: 's1', relativePath: 'a.txt').hashCode);

    final gigA = Gig(id: 'g1', title: 'Show', sets: const [setA]);
    final gigB = Gig(id: 'g1', title: 'Show', sets: const [setA, setB]);
    final gigC = Gig(id: 'g1', title: 'Show', sets: const [setC]);
    expect(gigA.allSongs, [song1]);
    expect(gigA.hashCode, Gig(id: 'g1', title: 'Show', sets: const [setA]).hashCode);
    expect(gigA == gigB, isFalse);
    expect(gigA == gigC, isFalse);

    expect(
      const SongGroupException(SongGroupErrorCode.duplicateGigTitle).toString(),
      contains('duplicateGigTitle'),
    );
    expect(SongGroupUtils.areTitlesEqual('  My  Show ', 'my show'), isTrue);
    expect(
      () => SongGroupUtils.validateSetTitle('   ', const []),
      throwsA(
        isA<SongGroupException>().having(
          (e) => e.code,
          'code',
          SongGroupErrorCode.setTitleRequired,
        ),
      ),
    );

    // Default in-memory fallback gigRepositoryProvider (when bandMoleDatabaseProvider is null).
    final memContainer = ProviderContainer();
    addTearDown(memContainer.dispose);
    final memRepo = memContainer.read(gigRepositoryProvider);
    await memRepo.saveGig(gigA);
    expect(await memRepo.loadGigs(), [gigA]);
    await memRepo.deleteGig(gigA.id);
    expect(await memRepo.loadGigs(), isEmpty);

    // SQLite-backed gigRepositoryProvider when BandMoleDatabase is supplied.
    sqfliteFfiInit();
    final tempDir = await Directory.systemTemp.createTemp('bandmole_gig_prov');
    addTearDown(() => tempDir.delete(recursive: true));
    final db = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => '${tempDir.path}${Platform.pathSeparator}bandmole.db',
    );
    addTearDown(db.close);
    final sqlContainer = ProviderContainer(
      overrides: [bandMoleDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(sqlContainer.dispose);
    final sqlRepo = sqlContainer.read(gigRepositoryProvider);
    await sqlRepo.saveGig(gigA);
    expect((await sqlRepo.loadGigs()).single.id, gigA.id);
  });
}
