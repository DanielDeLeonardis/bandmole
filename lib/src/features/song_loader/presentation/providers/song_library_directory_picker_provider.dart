import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'song_library_directory_picker_provider_stub.dart'
    if (dart.library.io) 'song_library_directory_picker_provider_io.dart'
    as impl;

typedef PlatformDirectoryPickerCallback =
    Future<String?> Function({required String title, String? initialDirectory});

final Provider<PlatformDirectoryPickerCallback>
songLibraryDirectoryPickerProvider = impl.songLibraryDirectoryPickerProvider;
