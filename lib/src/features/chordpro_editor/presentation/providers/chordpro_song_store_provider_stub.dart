import 'package:bandmole/src/features/chordpro_editor/data/web_chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/web_song_library_store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<ChordProSongStore> chordProSongStoreProvider =
    Provider<ChordProSongStore>(
      (ref) => WebChordProSongStore(
        store: ref.watch(webSongLibraryStoreProvider),
      ),
    );
