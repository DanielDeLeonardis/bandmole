import 'package:bandmole/src/features/song_loader/data/song_file_reader.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

class WebSongFileReader implements SongFileReader {
  WebSongFileReader({WebSongLibraryStore? store})
    : _store = store ?? WebSongLibraryStore.instance;

  final WebSongLibraryStore _store;

  @override
  Future<List<int>> readBytes(SongFile file) async {
    final bytes =
        _store.readBytes(file.path) ??
        (file.displayPath != null ? _store.readBytes(file.displayPath!) : null);
    if (bytes == null) {
      throw StateError(
        'Song file "${file.namePath}" is not available in Web library.',
      );
    }
    return bytes;
  }
}
