import 'package:bandmole/src/features/song_loader/data/web_directory_bridge.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_directory_picker_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/web_song_library_store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<PlatformDirectoryPickerCallback>
songLibraryDirectoryPickerProvider = Provider<PlatformDirectoryPickerCallback>(
  (ref) {
    final store = ref.watch(webSongLibraryStoreProvider);
    return ({required String title, String? initialDirectory}) async {
      // If a previous browser folder is remembered in localStorage but not yet
      // mounted after page reload, try one-click IndexedDB handle reconnect
      // before opening a brand-new folder chooser.
      if (initialDirectory != null &&
          initialDirectory.startsWith('web://') &&
          !store.hasRoot(initialDirectory)) {
        final reconnected = await reconnectWebSongDirectory(
          store,
          initialDirectory,
        );
        if (reconnected != null) {
          return reconnected;
        }
      }
      return pickWebSongDirectory(store);
    };
  },
);
