import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/src/features/song_loader/data/web_directory_bridge.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_file_reader.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/web_song_library_store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WebSongLibraryStore mounts, lists, reads, writes, deletes, and clears', () async {
    final store = WebSongLibraryStore();
    expect(store.rootId, isNull);
    expect(store.hasRoot('web://Songs'), isFalse);
    expect(store.containsFile('web://Songs', 'a.chopro'), isFalse);
    expect(store.listSongs('web://Songs'), isEmpty);
    expect(store.canWriteThrough, isFalse);

    final written = <String, Uint8List>{};
    final deleted = <String>[];
    store.mountDirectory(
      rootId: 'web://MySongs/',
      files: {
        'Rock/z.chopro': Uint8List.fromList(utf8.encode('[G]Rock')),
        'Acoustic/a.txt': Uint8List.fromList(utf8.encode('Plain lyrics')),
        'notes.pdf': Uint8List.fromList(utf8.encode('ignored')),
      },
      warnings: const ['Skipped hidden folder'],
      writeDelegate: (rel, bytes) async => written[rel] = bytes,
      deleteDelegate: (rel) async => deleted.add(rel),
    );

    expect(store.rootId, 'web://MySongs');
    expect(store.hasRoot('web://MySongs'), isTrue);
    expect(store.hasRoot('web://Other'), isFalse);
    expect(store.canWriteThrough, isTrue);
    expect(store.warnings, ['Skipped hidden folder']);

    final songs = store.listSongs('web://MySongs');
    expect(songs.map((s) => s.displayPath), ['Acoustic/a.txt', 'Rock/z.chopro']);
    expect(songs.first.path, 'web://MySongs/Acoustic/a.txt');

    expect(store.containsFile('web://MySongs', 'rock/Z.CHOPRO'), isTrue);
    expect(store.containsFile('web://MySongs', 'missing.chopro'), isFalse);
    expect(
      utf8.decode(store.readBytes('web://MySongs/Rock/z.chopro')!),
      '[G]Rock',
    );
    expect(utf8.decode(store.readBytes('Acoustic/a.txt')!), 'Plain lyrics');
    expect(store.readBytes('missing.chopro'), isNull);

    await store.writeBytes(
      'web://MySongs',
      'New/song.chopro',
      Uint8List.fromList(utf8.encode('[C]New')),
    );
    expect(written.containsKey('New/song.chopro'), isTrue);
    expect(utf8.decode(store.readBytes('New/song.chopro')!), '[C]New');

    await expectLater(
      () => store.writeBytes(
        'web://Other',
        'fail.chopro',
        Uint8List.fromList([1]),
      ),
      throwsStateError,
    );

    await store.deleteFile('web://Other', 'New/song.chopro');
    await store.deleteFile('web://MySongs', 'does_not_exist.chopro');
    await store.deleteFile('web://MySongs', 'New/song.chopro');
    expect(deleted, ['New/song.chopro']);
    expect(store.containsFile('web://MySongs', 'New/song.chopro'), isFalse);

    store.clear();
    expect(store.rootId, isNull);
    expect(store.hasRoot('web://MySongs'), isFalse);
  });

  test('WebSongLibraryScanner and WebSongFileReader delegate to WebSongLibraryStore', () async {
    final store = WebSongLibraryStore();
    final scanner = WebSongLibraryScanner(store: store);
    final reader = WebSongFileReader(store: store);

    final unmounted = await scanner.scan('web://Missing');
    expect(unmounted.rootUnavailable, isTrue);
    expect(unmounted.songs, isEmpty);

    final emptyRoot = await scanner.scan('   ');
    expect(emptyRoot.rootUnavailable, isTrue);

    store.mountDirectory(
      rootId: 'web://Band',
      files: {
        'opener.chopro': Uint8List.fromList(utf8.encode('{title: Opener}')),
      },
      warnings: const ['Warn 1'],
    );

    final mounted = await scanner.scan('web://Band');
    expect(mounted.rootUnavailable, isFalse);
    expect(mounted.warnings, ['Warn 1']);
    expect(mounted.songs.single.displayPath, 'opener.chopro');

    final bytesByPath = await reader.readBytes(mounted.songs.single);
    expect(utf8.decode(bytesByPath), '{title: Opener}');

    final bytesByDisplay = await reader.readBytes(
      const SongFile(path: 'unmatched', displayPath: 'opener.chopro'),
    );
    expect(utf8.decode(bytesByDisplay), '{title: Opener}');

    await expectLater(
      () => reader.readBytes(const SongFile(path: 'missing.chopro')),
      throwsStateError,
    );
  });

  test('web_directory_bridge stub and webSongLibraryStoreProvider behavior on VM', () async {
    final store = WebSongLibraryStore();
    await expectLater(
      () => pickWebSongDirectory(store),
      throwsUnsupportedError,
    );
    expect(await reconnectWebSongDirectory(store, 'web://Songs'), isNull);
    await expectLater(
      () => downloadWebArchiveBytes(
        fileName: 'backup.zip',
        bytes: Uint8List.fromList([1, 2, 3]),
      ),
      throwsUnsupportedError,
    );

    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      container.read(webSongLibraryStoreProvider),
      same(WebSongLibraryStore.instance),
    );
  });
}
