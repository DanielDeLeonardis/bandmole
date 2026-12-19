import 'dart:typed_data';

import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

class Song {
  final SongFile file;
  final String? text;
  final bool isMalformed;
  final Uint8List? rawBytes;

  Song({
    required this.file,
    required this.text,
    required this.isMalformed,
    this.rawBytes,
  });

  bool get canTranspose => file.isChordPro;
}
