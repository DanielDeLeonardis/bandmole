import 'package:bandmole/src/features/song_loader/data/song_repository_impl.dart';
import 'package:bandmole/src/features/song_loader/data/unsupported_song_file_picker.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_file_reader.dart';
import 'package:bandmole/src/features/song_loader/domain/song_repository.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/web_song_library_store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<SongRepository> songRepositoryProvider =
    Provider<SongRepository>((ref) {
      return SongRepositoryImpl(
        picker: const UnsupportedSongFilePicker(),
        fileReader: WebSongFileReader(
          store: ref.watch(webSongLibraryStoreProvider),
        ),
      );
    });
