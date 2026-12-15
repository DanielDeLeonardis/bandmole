import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Scoped provider for the active Web song library store so Web providers and
/// tests do not hard-code [WebSongLibraryStore.instance] directly.
final Provider<WebSongLibraryStore> webSongLibraryStoreProvider =
    Provider<WebSongLibraryStore>((_) => WebSongLibraryStore.instance);
