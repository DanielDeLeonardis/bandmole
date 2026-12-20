import 'dart:io';
import 'dart:typed_data';

import 'package:bandmole/src/features/data_transfer/domain/archive_path_validator.dart';

const int _maxSongAssetBytes = 5 * 1024 * 1024; // 5 MiB safety cap

bool _isStrictlyWithinRoot(String canonicalRoot, String canonicalTarget) {
  final rootSegments = Uri.directory(canonicalRoot)
      .pathSegments
      .where((segment) => segment.isNotEmpty)
      .toList(growable: false);
  final targetSegments = Uri.file(canonicalTarget)
      .pathSegments
      .where((segment) => segment.isNotEmpty)
      .toList(growable: false);
  if (targetSegments.length <= rootSegments.length) return false;
  for (var i = 0; i < rootSegments.length; i++) {
    final matches = Platform.isWindows
        ? rootSegments[i].toLowerCase() == targetSegments[i].toLowerCase()
        : rootSegments[i] == targetSegments[i];
    if (!matches) return false;
  }
  return true;
}

Future<Uint8List?> loadSongAssetBytes({
  required String rootDirectory,
  required String relativePath,
}) async {
  final root = rootDirectory.trim();
  if (root.isEmpty || root.startsWith('content://')) {
    return null;
  }
  final safeRelative = ArchivePathValidator.validateRelativeAssetPath(
    relativePath,
  );
  if (safeRelative == null) return null;

  try {
    final rootDir = Directory(root);
    if (!await rootDir.exists()) return null;
    final canonicalRoot = await rootDir.resolveSymbolicLinks();
    final sep = Platform.pathSeparator;
    final trimmedRoot = canonicalRoot.endsWith(sep)
        ? canonicalRoot.substring(0, canonicalRoot.length - 1)
        : canonicalRoot;
    final targetPath = <String>[trimmedRoot, ...safeRelative.split('/')].join(sep);
    final file = File(targetPath);
    if (!await file.exists()) return null;
    final canonicalTarget = await file.resolveSymbolicLinks();
    if (!_isStrictlyWithinRoot(canonicalRoot, canonicalTarget)) {
      return null;
    }
    final length = await file.length();
    if (length <= 0 || length > _maxSongAssetBytes) return null;
    return await file.readAsBytes();
  } catch (_) {
    return null;
  }
}
