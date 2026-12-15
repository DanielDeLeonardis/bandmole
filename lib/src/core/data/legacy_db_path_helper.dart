import 'legacy_db_path_helper_stub.dart'
    if (dart.library.io) 'legacy_db_path_helper_io.dart'
    as impl;

/// Resolves a sibling filename next to [targetDbPath] on IO platforms, or
/// returns `null` on non-IO platforms where legacy split SQLite files do not exist.
String? siblingDatabasePath(String targetDbPath, String fileName) =>
    impl.siblingDatabasePath(targetDbPath, fileName);

/// Returns `true` if a file exists at [path] on IO platforms.
bool localFileExists(String path) => impl.localFileExists(path);
