import 'platform_file_exists_stub.dart'
    if (dart.library.io) 'platform_file_exists_io.dart'
    as impl;

/// Checks whether [relativePath] exists under [rootDirectory] on IO platforms.
bool localSongFileExists(String rootDirectory, String relativePath) =>
    impl.localSongFileExists(rootDirectory, relativePath);
