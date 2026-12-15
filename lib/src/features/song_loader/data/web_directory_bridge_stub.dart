import 'dart:typed_data';

import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';

Future<String?> pickWebSongDirectory(WebSongLibraryStore store) async {
  throw UnsupportedError(
    'Browser directory selection is only supported on Web.',
  );
}

Future<String?> reconnectWebSongDirectory(
  WebSongLibraryStore store,
  String rootId,
) async => null;

Future<String?> downloadWebArchiveBytes({
  required String fileName,
  required Uint8List bytes,
}) async {
  throw UnsupportedError('Browser file downloads are only supported on Web.');
}
