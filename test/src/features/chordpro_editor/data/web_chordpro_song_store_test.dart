import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/src/features/chordpro_editor/data/web_chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WebChordProSongStore creates, converts, overwrites, edits in place, and validates errors', () async {
    final store = WebSongLibraryStore();
    final songStore = WebChordProSongStore(store: store);

    // Unmounted root fails with folderUnavailable.
    await expectLater(
      () => songStore.save(
        rootDirectory: 'web://Missing',
        fileName: 'song',
        text: '[C]Hello',
      ),
      throwsA(
        isA<ChordProSaveException>().having(
          (e) => e.code,
          'code',
          ChordProSaveErrorCode.folderUnavailable,
        ),
      ),
    );

    var failWrites = false;
    store.mountDirectory(
      rootId: 'web://Songs',
      files: {
        'Acoustic/plain.txt': Uint8List.fromList(utf8.encode('Original')),
      },
      writeDelegate: (_, _) async {
        if (failWrites) throw StateError('Disk write denied');
      },
    );

    // Invalid filenames rejected.
    for (final bad in ['', '.', '..', 'bad:name', 'con.foo', 'trailing.']) {
      await expectLater(
        () => songStore.save(
          rootDirectory: 'web://Songs',
          fileName: bad,
          text: '[C]Hi',
        ),
        throwsA(
          isA<ChordProSaveException>().having(
            (e) => e.code,
            'code',
            ChordProSaveErrorCode.invalidFilename,
          ),
        ),
      );
    }

    // Create new song at root (also trims duplicate .chopro suffix).
    final created = await songStore.save(
      rootDirectory: 'web://Songs',
      fileName: 'BrandNew.chopro',
      text: '[G]New song',
    );
    expect(created.displayPath, 'BrandNew.chopro');
    expect(utf8.decode(store.readBytes('BrandNew.chopro')!), '[G]New song');

    // Convert plain-text song in subfolder -> writes sibling .chopro and preserves .txt.
    final converted = await songStore.save(
      rootDirectory: 'web://Songs',
      fileName: 'plain',
      text: '[C]Converted',
      sourceFile: const SongFile(
        path: 'web://Songs/Acoustic/plain.txt',
        displayPath: 'Acoustic/plain.txt',
      ),
    );
    expect(converted.displayPath, 'Acoustic/plain.chopro');
    expect(utf8.decode(store.readBytes('Acoustic/plain.txt')!), 'Original');

    // Duplicate conversion without overwrite throws fileAlreadyExists.
    await expectLater(
      () => songStore.save(
        rootDirectory: 'web://Songs',
        fileName: 'plain',
        text: '[D]Second',
        sourceFile: const SongFile(
          path: 'web://Songs/Acoustic/plain.txt',
          displayPath: 'Acoustic/plain.txt',
        ),
      ),
      throwsA(
        isA<ChordProSaveException>().having(
          (e) => e.code,
          'code',
          ChordProSaveErrorCode.fileAlreadyExists,
        ),
      ),
    );

    // Overwrite succeeds.
    final overwritten = await songStore.save(
      rootDirectory: 'web://Songs',
      fileName: 'plain',
      text: '[D]Overwritten',
      sourceFile: const SongFile(
        path: 'web://Songs/Acoustic/plain.txt',
        displayPath: 'Acoustic/plain.txt',
      ),
      overwrite: true,
    );
    expect(overwritten.displayPath, 'Acoustic/plain.chopro');
    expect(
      utf8.decode(store.readBytes('Acoustic/plain.chopro')!),
      '[D]Overwritten',
    );

    // Edit existing ChordPro in place (using full path without displayPath).
    final edited = await songStore.save(
      rootDirectory: 'web://Songs',
      fileName: 'ignored',
      text: '[Em]Edited in place',
      sourceFile: const SongFile(path: 'web://Songs/Acoustic/plain.chopro'),
    );
    expect(edited.displayPath, 'Acoustic/plain.chopro');
    expect(
      utf8.decode(store.readBytes('Acoustic/plain.chopro')!),
      '[Em]Edited in place',
    );

    // Save repaired plain text in place without converting to .chopro.
    final repairedPlain = await songStore.save(
      rootDirectory: 'web://Songs',
      fileName: 'plain',
      text: "Don't stop",
      sourceFile: const SongFile(
        path: 'web://Songs/Acoustic/plain.txt',
        displayPath: 'Acoustic/plain.txt',
      ),
      preservePlainText: true,
    );
    expect(repairedPlain.displayPath, 'Acoustic/plain.txt');
    expect(
      utf8.decode(store.readBytes('Acoustic/plain.txt')!),
      "Don't stop",
    );

    // Delegate write failures map to writeFailed on both in-place and new saves.
    failWrites = true;
    await expectLater(
      () => songStore.save(
        rootDirectory: 'web://Songs',
        fileName: 'ignored',
        text: '[Em]Fail edit',
        sourceFile: const SongFile(path: 'web://Songs/Acoustic/plain.chopro'),
      ),
      throwsA(
        isA<ChordProSaveException>().having(
          (e) => e.code,
          'code',
          ChordProSaveErrorCode.writeFailed,
        ),
      ),
    );
    await expectLater(
      () => songStore.save(
        rootDirectory: 'web://Songs',
        fileName: 'AnotherNew',
        text: '[C]Fail create',
      ),
      throwsA(
        isA<ChordProSaveException>().having(
          (e) => e.code,
          'code',
          ChordProSaveErrorCode.writeFailed,
        ),
      ),
    );
  });
}
