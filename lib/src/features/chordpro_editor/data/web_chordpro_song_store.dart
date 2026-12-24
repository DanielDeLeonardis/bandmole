import 'dart:convert';
import 'dart:typed_data';

import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/data_transfer/domain/archive_path_validator.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

class WebChordProSongStore implements ChordProSongStore {
  WebChordProSongStore({WebSongLibraryStore? store})
    : _store = store ?? WebSongLibraryStore.instance;

  final WebSongLibraryStore _store;

  static final RegExp _invalidFilenameChars = RegExp(r'[<>:"/\\|?*\x00-\x1F]');
  static const Set<String> _reservedWindowsNames = {
    'con',
    'prn',
    'aux',
    'nul',
    'com1',
    'com2',
    'com3',
    'com4',
    'com5',
    'com6',
    'com7',
    'com8',
    'com9',
    'lpt1',
    'lpt2',
    'lpt3',
    'lpt4',
    'lpt5',
    'lpt6',
    'lpt7',
    'lpt8',
    'lpt9',
  };

  @override
  Future<SongFile> save({
    required String rootDirectory,
    required String fileName,
    required String text,
    SongFile? sourceFile,
    String? relativeDirectory,
    bool createSubfolders = false,
    bool overwrite = false,
    bool preservePlainText = false,
  }) async {
    if (!_store.hasRoot(rootDirectory)) {
      throw ChordProSaveException(
        ChordProSaveErrorCode.folderUnavailable,
        targetPath: rootDirectory,
      );
    }

    final bytes = Uint8List.fromList(utf8.encode(text));

    // Editing an existing ChordPro file or saving repaired plain text updates it in place.
    if (sourceFile != null && (sourceFile.isChordPro || preservePlainText)) {
      final relPath = _extractRelativePath(rootDirectory, sourceFile);
      try {
        await _store.writeBytes(rootDirectory, relPath, bytes);
        return _store.songFileFor(rootDirectory, relPath);
      } catch (error) {
        throw ChordProSaveException(
          ChordProSaveErrorCode.writeFailed,
          targetPath: relPath,
          detail: error.toString(),
        );
      }
    }

    final sanitized = _validateFileName(fileName);
    final String subfolder;
    if (relativeDirectory != null && relativeDirectory.trim().isNotEmpty) {
      final String probe;
      try {
        probe = ArchivePathValidator.validateSongRelativePath(
          '${relativeDirectory.trim().replaceAll('\\', '/')}/probe.chopro',
        );
      } on ArchiveValidationException {
        throw ChordProSaveException(
          ChordProSaveErrorCode.outsideLibrary,
          targetPath: relativeDirectory,
        );
      }
      final idx = probe.lastIndexOf('/');
      subfolder = idx <= 0 ? '' : probe.substring(0, idx);
    } else {
      subfolder = sourceFile == null
          ? ''
          : _parentDirectory(_extractRelativePath(rootDirectory, sourceFile));
    }
    final targetRelative = subfolder.isEmpty
        ? '$sanitized.chopro'
        : '$subfolder/$sanitized.chopro';

    if (!overwrite && _store.containsFile(rootDirectory, targetRelative)) {
      throw ChordProSaveException(
        ChordProSaveErrorCode.fileAlreadyExists,
        targetPath: targetRelative,
      );
    }

    try {
      await _store.writeBytes(rootDirectory, targetRelative, bytes);
      return _store.songFileFor(rootDirectory, targetRelative);
    } catch (error) {
      throw ChordProSaveException(
        ChordProSaveErrorCode.writeFailed,
        targetPath: targetRelative,
        detail: error.toString(),
      );
    }
  }

  String _extractRelativePath(String rootDirectory, SongFile sourceFile) {
    final normalizedRoot = WebSongLibraryStore.normalizeRootId(rootDirectory);
    final raw = (sourceFile.displayPath ?? sourceFile.path).replaceAll('\\', '/');
    final prefix = '$normalizedRoot/';
    if (raw.startsWith(prefix)) {
      return WebSongLibraryStore.normalizeRelativePath(
        raw.substring(prefix.length),
      );
    }
    return WebSongLibraryStore.normalizeRelativePath(raw);
  }

  String _parentDirectory(String relativePath) {
    final slash = relativePath.lastIndexOf('/');
    return slash <= 0 ? '' : relativePath.substring(0, slash);
  }

  String _validateFileName(String raw) {
    var cleaned = raw.trim();
    if (cleaned.toLowerCase().endsWith('.chopro')) {
      cleaned = cleaned.substring(0, cleaned.length - '.chopro'.length).trim();
    }
    if (cleaned.isEmpty ||
        cleaned == '.' ||
        cleaned == '..' ||
        cleaned.endsWith('.') ||
        _invalidFilenameChars.hasMatch(cleaned)) {
      throw ChordProSaveException(
        ChordProSaveErrorCode.invalidFilename,
        detail: raw,
      );
    }
    final stem = cleaned.split('.').first.toLowerCase();
    if (_reservedWindowsNames.contains(stem)) {
      throw ChordProSaveException(
        ChordProSaveErrorCode.invalidFilename,
        detail: raw,
      );
    }
    return cleaned;
  }
}
