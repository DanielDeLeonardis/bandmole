import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file_deleter.dart';
import 'package:bandmole/src/features/song_loader/domain/song_path_utils.dart';

class WebSongFileDeleter implements SongFileDeleter {
  WebSongFileDeleter({WebSongLibraryStore? store})
    : _store = store ?? WebSongLibraryStore.instance;

  final WebSongLibraryStore _store;

  @override
  Future<void> deleteSong({
    required String rootDirectory,
    required SongFile file,
  }) async {
    final relativePath = SongPathUtils.relativePath(file, rootDirectory);
    await _store.deleteFile(rootDirectory, relativePath);
  }
}

SongFileDeleter createPlatformSongFileDeleter() => WebSongFileDeleter();
