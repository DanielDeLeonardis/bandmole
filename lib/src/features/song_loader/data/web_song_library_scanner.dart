import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';

class WebSongLibraryScanner implements SongLibraryScanner {
  WebSongLibraryScanner({WebSongLibraryStore? store})
    : _store = store ?? WebSongLibraryStore.instance;

  final WebSongLibraryStore _store;

  @override
  Future<SongLibraryScanResult> scan(String rootPath) async {
    if (rootPath.trim().isEmpty || !_store.hasRoot(rootPath)) {
      return const SongLibraryScanResult(
        songs: [],
        rootUnavailable: true,
      );
    }
    return SongLibraryScanResult(
      songs: _store.listSongs(rootPath),
      warnings: _store.warnings,
      rootUnavailable: false,
    );
  }
}
