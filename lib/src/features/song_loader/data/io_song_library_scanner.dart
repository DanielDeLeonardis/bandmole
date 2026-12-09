import 'dart:io';

import 'package:bandmole/src/features/song_loader/data/android_saf_library.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';

class IoSongLibraryScanner implements SongLibraryScanner {
  const IoSongLibraryScanner({
    AndroidSafLibrary safLibrary = const AndroidSafLibrary(),
  }) : this._(safLibrary);

  const IoSongLibraryScanner._(this._safLibrary);

  final AndroidSafLibrary _safLibrary;

  @override
  Future<SongLibraryScanResult> scan(String rootPath) async {
    if (rootPath.startsWith('content://')) {
      final songs = await _safLibrary.scan(rootPath);
      return SongLibraryScanResult(songs: songs);
    }

    final rootDirectory = Directory(rootPath);
    var rootExists = false;
    try {
      rootExists = rootDirectory.existsSync();
    } on FileSystemException {
      rootExists = false;
    }
    if (!rootExists) {
      return const SongLibraryScanResult(
        songs: <SongFile>[],
        rootUnavailable: true,
      );
    }

    final files = <SongFile>[];
    final warnings = <String>[];
    final queue = <Directory>[rootDirectory];

    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      final List<FileSystemEntity> entries;
      try {
        entries = current.listSync(recursive: false, followLinks: false);
      } on FileSystemException catch (error) {
        warnings.add(error.message);
        continue;
      }

      for (final entity in entries) {
        if (entity is Directory) {
          queue.add(entity);
        } else if (entity is File) {
          final songFile = SongFile(path: entity.path);
          if (songFile.isSupportedExtension) {
            files.add(songFile);
          }
        }
      }
    }

    files.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
    return SongLibraryScanResult(
      songs: List<SongFile>.unmodifiable(files),
      warnings: List<String>.unmodifiable(warnings),
    );
  }
}
