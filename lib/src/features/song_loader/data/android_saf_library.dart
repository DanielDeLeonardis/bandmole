import 'package:flutter/services.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

class AndroidSafLibrary {
  static const _channel = MethodChannel('bandmole/android_library');

  const AndroidSafLibrary();

  Future<String?> pickRoot({String? initialUri}) async {
    return _channel.invokeMethod<String>('pickRoot', {
      'initialUri': initialUri,
    });
  }

  Future<List<SongFile>> scan(String treeUri) async {
    final result = await scanWithWarnings(treeUri);
    return result.songs;
  }

  Future<({List<SongFile> songs, List<String> warnings})> scanWithWarnings(
    String treeUri,
  ) async {
    final raw = await _channel.invokeMethod<Object?>('scan', {
      'treeUri': treeUri,
    });
    final List<Object?> entries;
    final List<String> warnings;
    if (raw is Map<Object?, Object?>) {
      entries = (raw['songs'] as List<Object?>?) ?? const <Object?>[];
      warnings = ((raw['warnings'] as List<Object?>?) ?? const <Object?>[])
          .whereType<String>()
          .toList(growable: false);
    } else if (raw is List<Object?>) {
      entries = raw;
      warnings = const <String>[];
    } else {
      entries = const <Object?>[];
      warnings = const <String>[];
    }
    final songs = entries
        .whereType<Map<Object?, Object?>>()
        .map((entry) {
          return SongFile(
            path: entry['uri']! as String,
            displayPath: entry['displayPath']! as String,
          );
        })
        .toList(growable: false);
    return (songs: songs, warnings: warnings);
  }

  Future<List<int>> readBytes(String documentUri) async {
    final bytes = await _channel.invokeMethod<Uint8List>('read', {
      'uri': documentUri,
    });
    return bytes ?? const <int>[];
  }

  Future<String> writeSong({
    String? uri,
    String? treeUri,
    String? relativePath,
    required String text,
    bool overwrite = false,
    bool createSubfolders = false,
  }) async {
    final savedUri = await _channel.invokeMethod<String>('writeSong', {
      'uri': uri,
      'treeUri': treeUri,
      'relativePath': relativePath,
      'text': text,
      'overwrite': overwrite,
      'createSubfolders': createSubfolders,
    });
    if (savedUri == null) {
      throw StateError('Android did not return the saved song URI.');
    }
    return savedUri;
  }

  Future<String> writeBytes({
    String? uri,
    String? treeUri,
    String? relativePath,
    required Uint8List bytes,
    bool overwrite = false,
    bool createSubfolders = false,
  }) async {
    final savedUri = await _channel.invokeMethod<String>('writeBytes', {
      'uri': uri,
      'treeUri': treeUri,
      'relativePath': relativePath,
      'bytes': bytes,
      'overwrite': overwrite,
      'createSubfolders': createSubfolders,
    });
    if (savedUri == null) {
      throw StateError('Android did not return the saved song URI.');
    }
    return savedUri;
  }

  Future<bool> deleteDocument(String documentUri) async {
    final deleted = await _channel.invokeMethod<bool>('deleteDocument', {
      'uri': documentUri,
    });
    return deleted ?? false;
  }
}
