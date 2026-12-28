import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

/// Platform-neutral contract for deleting a song file from the user's active
/// song library after explicit user confirmation.
abstract interface class SongFileDeleter {
  Future<void> deleteSong({
    required String rootDirectory,
    required SongFile file,
  });
}
