import 'dart:typed_data';

import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

typedef WebWriteFileCallback =
    Future<void> Function(String relativePath, Uint8List bytes);
typedef WebDeleteFileCallback = Future<void> Function(String relativePath);

/// Pure-Dart store holding the active browser-selected song library for Web.
///
/// When a directory is opened via the browser File System Access API
/// (`showDirectoryPicker`), [writeDelegate] and [deleteDelegate] persist edits
/// and ZIP restores directly back to the user's local folder. When opened via
/// the `<input webkitdirectory>` fallback, edits remain active in-session.
class WebSongLibraryStore {
  WebSongLibraryStore();

  static final WebSongLibraryStore instance = WebSongLibraryStore();

  String? _rootId;
  final Map<String, Uint8List> _files = <String, Uint8List>{};
  List<String> _warnings = const <String>[];
  WebWriteFileCallback? _writeDelegate;
  WebDeleteFileCallback? _deleteDelegate;

  String? get rootId => _rootId;
  List<String> get warnings => List<String>.unmodifiable(_warnings);
  bool get canWriteThrough => _writeDelegate != null;

  static String normalizeRelativePath(String path) {
    return path
        .replaceAll('\\', '/')
        .replaceFirst(RegExp(r'^/+'), '')
        .replaceFirst(RegExp(r'/+$'), '');
  }

  static String normalizeRootId(String rootDirectory) {
    return rootDirectory.replaceAll('\\', '/').replaceFirst(RegExp(r'/+$'), '');
  }

  void mountDirectory({
    required String rootId,
    required Map<String, Uint8List> files,
    List<String> warnings = const <String>[],
    WebWriteFileCallback? writeDelegate,
    WebDeleteFileCallback? deleteDelegate,
  }) {
    _rootId = normalizeRootId(rootId);
    _files
      ..clear()
      ..addEntries(
        files.entries.map(
          (e) => MapEntry(
            normalizeRelativePath(e.key),
            Uint8List.fromList(e.value),
          ),
        ),
      );
    _warnings = List<String>.unmodifiable(warnings);
    _writeDelegate = writeDelegate;
    _deleteDelegate = deleteDelegate;
  }

  void clear() {
    _rootId = null;
    _files.clear();
    _warnings = const <String>[];
    _writeDelegate = null;
    _deleteDelegate = null;
  }

  bool hasRoot(String rootDirectory) {
    final active = _rootId;
    if (active == null || active.isEmpty) return false;
    return active == normalizeRootId(rootDirectory);
  }

  SongFile songFileFor(String rootDirectory, String relativePath) {
    final normalizedRoot = normalizeRootId(rootDirectory);
    final normalizedRel = normalizeRelativePath(relativePath);
    return SongFile(
      path: '$normalizedRoot/$normalizedRel',
      displayPath: normalizedRel,
    );
  }

  String? _findKey(String pathOrRelative) {
    final normalized = normalizeRelativePath(pathOrRelative);
    String candidate = normalized;
    final active = _rootId;
    if (active != null && active.isNotEmpty) {
      final prefix = '$active/';
      final normalizedInput = pathOrRelative.replaceAll('\\', '/');
      if (normalizedInput.startsWith(prefix)) {
        candidate = normalizeRelativePath(
          normalizedInput.substring(prefix.length),
        );
      }
    }
    if (_files.containsKey(candidate)) {
      return candidate;
    }
    final lower = candidate.toLowerCase();
    for (final key in _files.keys) {
      if (key.toLowerCase() == lower) {
        return key;
      }
    }
    return null;
  }

  bool containsFile(String rootDirectory, String relativePath) {
    if (!hasRoot(rootDirectory)) return false;
    return _findKey(relativePath) != null;
  }

  Uint8List? readBytes(String pathOrRelative) {
    final key = _findKey(pathOrRelative);
    if (key == null) return null;
    return Uint8List.fromList(_files[key]!);
  }

  List<SongFile> listSongs(String rootDirectory) {
    if (!hasRoot(rootDirectory)) return const <SongFile>[];
    final normalizedRoot = normalizeRootId(rootDirectory);
    final keys = _files.keys.toList(growable: false)
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return keys
        .where((key) => SongFile(path: key, displayPath: key).isSupportedExtension)
        .map((key) => songFileFor(normalizedRoot, key))
        .toList(growable: false);
  }

  Future<void> writeBytes(
    String rootDirectory,
    String relativePath,
    Uint8List bytes,
  ) async {
    if (!hasRoot(rootDirectory)) {
      throw StateError('Song library root "$rootDirectory" is not mounted.');
    }
    final normalizedRel = normalizeRelativePath(relativePath);
    final existingKey = _findKey(normalizedRel);
    final targetKey = existingKey ?? normalizedRel;
    if (_writeDelegate != null) {
      await _writeDelegate!(targetKey, bytes);
    }
    _files[targetKey] = Uint8List.fromList(bytes);
  }

  Future<void> deleteFile(String rootDirectory, String relativePath) async {
    if (!hasRoot(rootDirectory)) return;
    final key = _findKey(relativePath);
    if (key == null) return;
    if (_deleteDelegate != null) {
      await _deleteDelegate!(key);
    }
    _files.remove(key);
  }
}
