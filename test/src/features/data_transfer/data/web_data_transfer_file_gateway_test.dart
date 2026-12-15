import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/src/features/data_transfer/data/web_data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WebDataTransferFileGateway handles export/import callbacks, reads, commit, and atomic rollback', () async {
    final store = WebSongLibraryStore();
    String? savedName;
    Uint8List? savedBytes;
    final gateway = WebDataTransferFileGateway(
      store: store,
      saveArchive: ({required fileName, required bytes}) async {
        savedName = fileName;
        savedBytes = bytes;
        return fileName;
      },
      pickArchive: () async => (
        fileName: 'backup.zip',
        bytes: Uint8List.fromList([80, 75, 5, 6]),
      ),
    );

    expect(
      await gateway.saveArchiveBytes(
        suggestedFileName: 'bandmole.zip',
        bytes: Uint8List.fromList([1, 2, 3]),
      ),
      'bandmole.zip',
    );
    expect(savedName, 'bandmole.zip');
    expect(savedBytes, [1, 2, 3]);

    final picked = await gateway.pickArchiveBytes();
    expect(picked?.fileName, 'backup.zip');

    // Unmounted / empty root returns empty / null.
    expect(await gateway.readLibrarySongs(''), isEmpty);
    expect(await gateway.readLibrarySongs('web://Unmounted'), isEmpty);
    expect(
      await gateway.readLocalSongBytes(
        rootDirectory: 'web://Unmounted',
        relativePath: 'a.chopro',
      ),
      isNull,
    );

    // Empty staged write is a safe no-op.
    final noopStage = await gateway.stageSongWrites(
      rootDirectory: 'web://Unmounted',
      songsToWrite: const [],
    );
    await noopStage.commit();
    await noopStage.rollback();

    // Non-empty stage on unmounted root throws StateError.
    await expectLater(
      () => gateway.stageSongWrites(
        rootDirectory: 'web://Unmounted',
        songsToWrite: [
          ExportableSongEntry(
            relativePath: 'a.chopro',
            bytes: Uint8List.fromList([65]),
          ),
        ],
      ),
      throwsStateError,
    );

    // Mount a Web library with a controllable write failure for rollback testing.
    String? failOnPath;
    final deletedPaths = <String>[];
    store.mountDirectory(
      rootId: 'web://Band',
      files: {
        'exist.chopro': Uint8List.fromList(utf8.encode('{title: Original}')),
      },
      writeDelegate: (rel, bytes) async {
        if (failOnPath != null && rel == failOnPath) {
          throw StateError('Simulated write failure');
        }
      },
      deleteDelegate: (rel) async => deletedPaths.add(rel),
    );

    final libSongs = await gateway.readLibrarySongs('web://Band');
    expect(libSongs.single.relativePath, 'exist.chopro');
    expect(
      utf8.decode(
        (await gateway.readLocalSongBytes(
          rootDirectory: 'web://Band',
          relativePath: 'exist.chopro',
        ))!,
      ),
      '{title: Original}',
    );

    // Successful commit writes both updated and new songs.
    final okStage = await gateway.stageSongWrites(
      rootDirectory: 'web://Band',
      songsToWrite: [
        ExportableSongEntry(
          relativePath: 'exist.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Updated}')),
        ),
        ExportableSongEntry(
          relativePath: 'sub/added.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Added}')),
        ),
      ],
    );
    await okStage.commit();
    expect(utf8.decode(store.readBytes('exist.chopro')!), '{title: Updated}');
    expect(utf8.decode(store.readBytes('sub/added.chopro')!), '{title: Added}');

    // Failed commit rolls back overwritten file AND deletes newly created file.
    failOnPath = 'boom.chopro';
    final failStage = await gateway.stageSongWrites(
      rootDirectory: 'web://Band',
      songsToWrite: [
        ExportableSongEntry(
          relativePath: 'exist.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Mutated}')),
        ),
        ExportableSongEntry(
          relativePath: 'orphan.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Orphan}')),
        ),
        ExportableSongEntry(
          relativePath: 'boom.chopro',
          bytes: Uint8List.fromList(utf8.encode('{title: Boom}')),
        ),
      ],
    );
    await expectLater(() => failStage.commit(), throwsStateError);
    expect(utf8.decode(store.readBytes('exist.chopro')!), '{title: Updated}');
    expect(store.containsFile('web://Band', 'orphan.chopro'), isFalse);
    expect(deletedPaths, contains('orphan.chopro'));
  });
}
