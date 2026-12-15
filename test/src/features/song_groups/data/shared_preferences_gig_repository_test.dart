import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/core/domain/app_settings_repository.dart';
import 'package:bandmole/src/features/song_groups/data/shared_preferences_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('SharedPreferencesGigRepository persists, updates, deletes, and handles corrupt JSON', () async {
    final settings = SharedPreferencesAppSettingsRepository();
    final repo = SharedPreferencesGigRepository(settings);

    expect(await repo.loadGigs(), isEmpty);

    final gig = Gig(
      id: 'g1',
      title: 'Friday Live',
      venue: 'Blue Note',
      sets: const [
        SongSet(
          id: 's1',
          title: 'Set 1',
          songs: [GigSong(id: 'gs1', relativePath: 'Acoustic/a.chopro')],
        ),
      ],
    );
    await repo.saveGig(gig);

    // Reload via a fresh repository instance backed by the same settings store.
    final repo2 = SharedPreferencesGigRepository(settings);
    final loaded = await repo2.loadGigs();
    expect(loaded, hasLength(1));
    expect(loaded.single.title, 'Friday Live');
    expect(loaded.single.sets.single.songs.single.relativePath, 'Acoustic/a.chopro');

    // Update existing gig in place.
    await repo2.saveGig(gig.copyWith(title: 'Saturday Live'));
    expect((await repo.loadGigs()).single.title, 'Saturday Live');

    // Delete gig.
    await repo2.deleteGig('g1');
    expect(await repo.loadGigs(), isEmpty);

    // Corrupt JSON recovers cleanly to empty list.
    await settings.setString(
      SharedPreferencesGigRepository.storageKey,
      '{not-valid-json',
    );
    expect(await repo.loadGigs(), isEmpty);
  });

  test('SharedPreferencesGigRepository prunes cache and retries once on storage quota errors', () async {
    final fakeSettings = _QuotaFailingSettingsRepository(
      errorToThrow: StateError('QuotaExceededError: localStorage full'),
    );
    var pruneCalls = 0;
    final repo = SharedPreferencesGigRepository(
      fakeSettings,
      onStorageQuotaExceeded: () async {
        pruneCalls++;
        fakeSettings.shouldFailNextWrite = false;
      },
    );

    await repo.saveGig(
      Gig(
        id: 'g1',
        title: 'Quota Recovery Gig',
        sets: const [SongSet(id: 's1', title: 'Set 1')],
      ),
    );
    expect(pruneCalls, 1);
    expect((await repo.loadGigs()).single.title, 'Quota Recovery Gig');

    // Non-quota errors are rethrown without invoking the callback.
    fakeSettings.errorToThrow = StateError('Unexpected I/O failure');
    fakeSettings.shouldFailNextWrite = true;
    await expectLater(
      () => repo.saveGig(
        Gig(
          id: 'g2',
          title: 'Fails',
          sets: const [SongSet(id: 's2', title: 'Set 1')],
        ),
      ),
      throwsStateError,
    );
    expect(pruneCalls, 1);
  });
}

class _QuotaFailingSettingsRepository implements AppSettingsRepository {
  _QuotaFailingSettingsRepository({required this.errorToThrow});

  Object errorToThrow;
  bool shouldFailNextWrite = true;
  final Map<String, String> _strings = <String, String>{};

  @override
  Future<String?> getString(String key) async => _strings[key];

  @override
  Future<void> setString(String key, String value) async {
    if (shouldFailNextWrite) {
      throw errorToThrow;
    }
    _strings[key] = value;
  }

  @override
  Future<bool?> getBool(String key) async => null;

  @override
  Future<void> setBool(String key, bool value) async {}

  @override
  Future<double?> getDouble(String key) async => null;

  @override
  Future<void> setDouble(String key, double value) async {}

  @override
  Future<int?> getInt(String key) async => null;

  @override
  Future<void> setInt(String key, int value) async {}

  @override
  Future<List<String>?> getStringList(String key) async => null;

  @override
  Future<void> setStringList(String key, List<String> value) async {}

  @override
  Future<void> remove(String key) async => _strings.remove(key);
}
