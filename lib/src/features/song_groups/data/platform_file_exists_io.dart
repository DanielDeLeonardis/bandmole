import 'dart:io';

bool localSongFileExists(String rootDirectory, String relativePath) {
  if (rootDirectory.startsWith('content://')) {
    return false;
  }
  try {
    final fullPath =
        rootDirectory.endsWith('/') || rootDirectory.endsWith('\\')
        ? '$rootDirectory$relativePath'
        : '$rootDirectory${Platform.pathSeparator}$relativePath';
    return File(fullPath).existsSync();
  } catch (_) {
    return false;
  }
}
