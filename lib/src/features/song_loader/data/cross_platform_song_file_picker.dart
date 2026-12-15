import 'package:bandmole/src/features/song_loader/data/song_file_picker.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:file_picker/file_picker.dart';

typedef PickSingleSongPath = Future<String?> Function();

class CrossPlatformSongFilePicker implements SongFilePicker {
  CrossPlatformSongFilePicker({PickSingleSongPath? pickPath})
    : _pickPath = pickPath ?? _defaultPickPath;

  final PickSingleSongPath _pickPath;

  static Future<String?> _defaultPickPath() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>[
        'cho',
        'crd',
        'chopro',
        'chordpro',
        'pro',
        'txt',
      ],
    );
    return result.singleOrNull?.path;
  }

  @override
  Future<SongFile?> pickSongFile() async {
    final path = await _pickPath();
    if (path == null || path.isEmpty) {
      return null;
    }
    return SongFile(path: path);
  }
}
