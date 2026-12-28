import 'package:bandmole/src/features/song_loader/data/song_file_deleter_stub.dart'
    if (dart.library.io) 'package:bandmole/src/features/song_loader/data/song_file_deleter_io.dart'
    if (dart.library.js_interop) 'package:bandmole/src/features/song_loader/data/song_file_deleter_web.dart'
    as impl;
import 'package:bandmole/src/features/song_loader/domain/song_file_deleter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final songFileDeleterProvider = Provider<SongFileDeleter>(
  (ref) => impl.createPlatformSongFileDeleter(),
);
