import 'package:bandmole/src/features/song_loader/data/web_song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/web_song_library_store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<SongLibraryScanner> songLibraryScannerProvider =
    Provider<SongLibraryScanner>(
      (ref) => WebSongLibraryScanner(
        store: ref.watch(webSongLibraryStoreProvider),
      ),
    );
