import 'dart:io';

String? siblingDatabasePath(String targetDbPath, String fileName) {
  final dir = File(targetDbPath).parent;
  return '${dir.path}${Platform.pathSeparator}$fileName';
}

bool localFileExists(String path) => File(path).existsSync();
