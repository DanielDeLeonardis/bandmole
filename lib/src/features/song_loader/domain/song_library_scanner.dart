import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

class SongLibraryScanResult {
  const SongLibraryScanResult({
    required this.songs,
    this.warnings = const <String>[],
  });

  final List<SongFile> songs;
  final List<String> warnings;
}

abstract class SongLibraryScanner {
  Future<SongLibraryScanResult> scan(String rootPath);
}
