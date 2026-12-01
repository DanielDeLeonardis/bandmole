import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';

class UnsupportedSongLibraryScanner implements SongLibraryScanner {
  const UnsupportedSongLibraryScanner();

  @override
  Future<SongLibraryScanResult> scan(String rootPath) async {
    return const SongLibraryScanResult(songs: <SongFile>[]);
  }
}
