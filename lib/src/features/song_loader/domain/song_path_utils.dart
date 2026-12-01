import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

abstract final class SongPathUtils {
  static String relativePath(
    SongFile song,
    String? rootDirectory, {
    bool caseInsensitive = true,
  }) {
    final path = song.namePath.replaceAll('\\', '/');
    final root = rootDirectory
        ?.replaceAll('\\', '/')
        .replaceFirst(RegExp(r'/+$'), '');
    if (root == null || root.isEmpty) {
      return path;
    }

    final rootPrefix = '$root/';
    final pathToCheck = caseInsensitive ? path.toLowerCase() : path;
    final prefixToCheck = caseInsensitive
        ? rootPrefix.toLowerCase()
        : rootPrefix;
    return pathToCheck.startsWith(prefixToCheck)
        ? path.substring(rootPrefix.length)
        : path;
  }
}
