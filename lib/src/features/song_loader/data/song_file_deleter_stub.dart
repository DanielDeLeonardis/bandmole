import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file_deleter.dart';

class StubSongFileDeleter implements SongFileDeleter {
  const StubSongFileDeleter();

  @override
  Future<void> deleteSong({
    required String rootDirectory,
    required SongFile file,
  }) async {
    throw UnsupportedError('Song deletion is unsupported on this platform.');
  }
}

SongFileDeleter createPlatformSongFileDeleter() => const StubSongFileDeleter();
