import 'package:bandmole/src/features/song_loader/data/io_song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<SongLibraryScanner> songLibraryScannerProvider =
    Provider<SongLibraryScanner>((ref) => const IoSongLibraryScanner());
