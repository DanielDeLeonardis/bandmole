import 'dart:typed_data';

import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';

import 'web_directory_bridge_stub.dart'
    if (dart.library.js_interop) 'web_directory_bridge_web.dart'
    as impl;

/// Prompts the user in a browser to pick a song library folder, mounts its
/// supported song files into [store], persists the directory handle in
/// IndexedDB when supported, and returns the logical `web://...` root ID, or
/// `null` if cancelled.
Future<String?> pickWebSongDirectory(WebSongLibraryStore store) =>
    impl.pickWebSongDirectory(store);

/// Attempts to reconnect a previously persisted `FileSystemDirectoryHandle`
/// from IndexedDB for [rootId] without re-navigating the OS folder tree.
/// Returns [rootId] if reconnected, or `null` if unavailable or denied.
Future<String?> reconnectWebSongDirectory(
  WebSongLibraryStore store,
  String rootId,
) => impl.reconnectWebSongDirectory(store, rootId);

/// Triggers a browser file download for [bytes] with [fileName], returning
/// [fileName] on success.
Future<String?> downloadWebArchiveBytes({
  required String fileName,
  required Uint8List bytes,
}) => impl.downloadWebArchiveBytes(fileName: fileName, bytes: bytes);
