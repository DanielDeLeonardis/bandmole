import 'dart:typed_data';

import 'package:bandmole/src/features/data_transfer/domain/archive_path_validator.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';

Future<Uint8List?> loadSongAssetBytes({
  required String rootDirectory,
  required String relativePath,
}) async {
  final root = rootDirectory.trim();
  if (root.isEmpty) return null;
  final safeRelative = ArchivePathValidator.validateRelativeAssetPath(
    relativePath,
  );
  if (safeRelative == null) return null;
  final store = WebSongLibraryStore.instance;
  if (!store.hasRoot(root)) return null;
  return store.readBytes(safeRelative);
}
