import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'song_library_scanner_provider_stub.dart'
    if (dart.library.io) 'song_library_scanner_provider_io.dart'
    as impl;

final Provider<SongLibraryScanner> songLibraryScannerProvider =
    impl.songLibraryScannerProvider;
