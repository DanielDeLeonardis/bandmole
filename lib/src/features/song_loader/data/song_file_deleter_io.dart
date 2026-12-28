import 'dart:io';

import 'package:bandmole/src/features/song_loader/data/android_saf_library.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file_deleter.dart';

class IoSongFileDeleter implements SongFileDeleter {
  const IoSongFileDeleter({this.safLibrary = const AndroidSafLibrary()});

  final AndroidSafLibrary safLibrary;

  @override
  Future<void> deleteSong({
    required String rootDirectory,
    required SongFile file,
  }) async {
    if (file.path.startsWith('content://')) {
      final deleted = await safLibrary.deleteDocument(file.path);
      if (!deleted) {
        throw StateError('Unable to delete SAF document ${file.namePath}.');
      }
      return;
    }

    final rootNorm = _normalizePath(rootDirectory);
    final fileNorm = _normalizePath(file.path);
    final caseInsensitive = Platform.isWindows || Platform.isMacOS;
    if (!_isInsideRoot(fileNorm, rootNorm, caseInsensitive: caseInsensitive) ||
        fileNorm.split('/').contains('..')) {
      throw StateError('Refusing to delete file outside the song library.');
    }

    final entityType = await FileSystemEntity.type(
      file.path,
      followLinks: false,
    );
    if (entityType == FileSystemEntityType.notFound) return;

    if (entityType == FileSystemEntityType.link) {
      final canonicalRoot = _normalizePath(
        await Directory(rootDirectory).resolveSymbolicLinks(),
      );
      final canonicalTarget = _normalizePath(
        await File(file.path).resolveSymbolicLinks(),
      );
      if (!_isInsideRoot(
        canonicalTarget,
        canonicalRoot,
        caseInsensitive: caseInsensitive,
      )) {
        throw StateError(
          'Refusing to delete symlink targeting outside the song library.',
        );
      }
    }

    final target = File(file.path);
    if (await target.exists()) {
      await target.delete();
    }
  }

  static bool _isInsideRoot(
    String fileNorm,
    String rootNorm, {
    required bool caseInsensitive,
  }) {
    return caseInsensitive
        ? fileNorm.toLowerCase().startsWith('${rootNorm.toLowerCase()}/')
        : fileNorm.startsWith('$rootNorm/');
  }

  static String _normalizePath(String path) =>
      path.replaceAll('\\', '/').replaceFirst(RegExp(r'/+$'), '');
}

SongFileDeleter createPlatformSongFileDeleter() => const IoSongFileDeleter();
