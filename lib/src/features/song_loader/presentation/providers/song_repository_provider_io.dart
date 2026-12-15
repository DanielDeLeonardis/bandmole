import 'package:bandmole/src/features/song_loader/data/cross_platform_song_file_picker.dart';
import 'package:bandmole/src/features/song_loader/data/io_song_file_reader.dart';
import 'package:bandmole/src/features/song_loader/data/song_repository_impl.dart';
import 'package:bandmole/src/features/song_loader/domain/song_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<SongRepository> songRepositoryProvider =
    Provider<SongRepository>((_) {
      return SongRepositoryImpl(
        picker: CrossPlatformSongFilePicker(),
        fileReader: const IoSongFileReader(),
      );
    });
