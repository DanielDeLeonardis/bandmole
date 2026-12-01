import 'dart:io';

import 'package:bandmole/src/features/song_loader/data/io_song_library_scanner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SongLibrary', () {
    test('IoSongLibraryScanner returns supported song files recursively', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'bandmole_song_library_test',
      );
      addTearDown(() => tempDir.delete(recursive: true));

      final a = File('${tempDir.path}/songs/one.cho');
      final b = File('${tempDir.path}/songs/inside/two.TXT');
      final c = File('${tempDir.path}/songs/ignore.md');

      await a.parent.create(recursive: true);
      await b.parent.create(recursive: true);
      await a.writeAsString('{title: One}');
      await b.writeAsString('Two');
      await c.writeAsString('skip');

      final scanResult = await const IoSongLibraryScanner().scan(tempDir.path);
      final files = scanResult.songs;

      final canonicalPaths = files
          .map((song) => song.path.replaceAll('\\', '/'))
          .toList();
      expect(
        canonicalPaths,
        containsAll([
          a.path.replaceAll('\\', '/'),
          b.path.replaceAll('\\', '/'),
        ]),
      );
      expect(files, hasLength(2));
      expect(files.every((song) => song.isSupportedExtension), isTrue);
    });
  });
}
