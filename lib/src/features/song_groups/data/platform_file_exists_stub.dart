import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';

bool localSongFileExists(String rootDirectory, String relativePath) =>
    WebSongLibraryStore.instance.containsFile(rootDirectory, relativePath);
