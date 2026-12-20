import 'dart:typed_data';

import 'package:bandmole/src/features/lyrics_scroller/data/song_asset_loader_stub.dart'
    if (dart.library.io) 'package:bandmole/src/features/lyrics_scroller/data/song_asset_loader_io.dart'
    as impl;

/// Loads validated relative-path asset bytes (e.g. `{image: src="..."}`) from
/// inside the active song library root without exposing `dart:io` to Web.
Future<Uint8List?> loadSongAssetBytes({
  required String rootDirectory,
  required String relativePath,
}) => impl.loadSongAssetBytes(
  rootDirectory: rootDirectory,
  relativePath: relativePath,
);
