import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

class SongLibraryScanResult {
  const SongLibraryScanResult({
    required this.songs,
    this.warnings = const <String>[],
    this.rootUnavailable = false,
  });

  final List<SongFile> songs;
  final List<String> warnings;
  final bool rootUnavailable;
}

abstract class SongLibraryScanner {
  Future<SongLibraryScanResult> scan(String rootPath);
}
