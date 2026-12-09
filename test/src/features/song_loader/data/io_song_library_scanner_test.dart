import 'dart:io';

import 'package:bandmole/src/features/song_loader/data/io_song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/data/unsupported_song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_path_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('IoSongLibraryScanner scans nested supported files asynchronously and ignores missing roots', () async {
    const scanner = IoSongLibraryScanner();
    final missing = await scanner.scan('Z:/non_existent_bandmole_dir_xyz');
    expect(missing.songs, isEmpty);
    expect(missing.warnings, isEmpty);
    expect(missing.rootUnavailable, isTrue);

    final dir = await Directory.systemTemp.createTemp('bandmole_scanner_test');
    addTearDown(() => dir.delete(recursive: true));
    final sub = Directory('${dir.path}${Platform.pathSeparator}nested');
    await sub.create();
    await File('${dir.path}${Platform.pathSeparator}b.chopro').writeAsString('[C]Hi');
    await File('${sub.path}${Platform.pathSeparator}a.txt').writeAsString('Hello');
    await File('${dir.path}${Platform.pathSeparator}ignore.pdf').writeAsString('x');

    final result = await scanner.scan(dir.path);
    expect(result.warnings, isEmpty);
    expect(result.rootUnavailable, isFalse);
    expect(result.songs.length, 2);
    expect(
      result.songs.map((s) => SongPathUtils.relativePath(s, dir.path)),
      unorderedEquals(['b.chopro', 'nested/a.txt']),
    );
  });

  test('UnsupportedSongLibraryScanner returns empty result and SongPathUtils handles edge cases', () async {
    const scanner = UnsupportedSongLibraryScanner();
    final result = await scanner.scan('/any');
    expect(result.songs, isEmpty);

    expect(
      SongPathUtils.relativePath(const SongFile(path: 'a/b.txt'), null),
      'a/b.txt',
    );
    expect(
      SongPathUtils.relativePath(
        const SongFile(path: r'C:\Songs\Set\MySong.chopro'),
        r'C:\songs\',
        caseInsensitive: true,
      ),
      'Set/MySong.chopro',
    );
    expect(
      SongPathUtils.relativePath(
        const SongFile(path: '/Other/MySong.chopro'),
        '/Songs',
        caseInsensitive: false,
      ),
      '/Other/MySong.chopro',
    );
  });
}
