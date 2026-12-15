import 'dart:io';

import 'package:bandmole/src/features/song_loader/data/android_saf_library.dart';
import 'package:bandmole/src/features/song_loader/data/io_song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_path_utils.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('IoSongLibraryScanner scans nested supported files asynchronously and flags missing roots', () async {
    const scanner = IoSongLibraryScanner();
    final missingPath =
        '${Directory.systemTemp.path}${Platform.pathSeparator}non_existent_bandmole_dir_${DateTime.now().microsecondsSinceEpoch}';
    final missing = await scanner.scan(missingPath);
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

    // Android SAF content:// tree delegates to AndroidSafLibrary.
    const channel = MethodChannel('bandmole/android_library');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'scan') {
            return <Map<String, Object?>>[
              <String, Object?>{
                'uri': 'content://tree/doc1',
                'displayPath': 'saf/song.chopro',
              },
            ];
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    const safScanner = IoSongLibraryScanner(safLibrary: AndroidSafLibrary());
    final safResult = await safScanner.scan('content://tree/test');
    expect(safResult.rootUnavailable, isFalse);
    expect(safResult.songs.single.displayPath, 'saf/song.chopro');
    expect(safResult.warnings, isEmpty);

    // Map payload with partial-scan warnings propagates warnings through IoSongLibraryScanner.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'scan') {
            return <String, Object?>{
              'songs': <Map<String, Object?>>[
                <String, Object?>{
                  'uri': 'content://tree/doc2',
                  'displayPath': 'saf/two.chopro',
                },
              ],
              'warnings': <String>['Unreadable subfolder'],
            };
          }
          return null;
        });
    final safWarnResult = await safScanner.scan('content://tree/test');
    expect(safWarnResult.songs.single.displayPath, 'saf/two.chopro');
    expect(safWarnResult.warnings, ['Unreadable subfolder']);
  });

  test('SongPathUtils handles relative path edge cases', () {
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
