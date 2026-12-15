import 'dart:typed_data';

import 'package:bandmole/src/features/data_transfer/domain/archive_path_validator.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/song_loader/data/web_directory_bridge.dart';
import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:file_picker/file_picker.dart';

typedef WebArchiveSaveCallback =
    Future<String?> Function({
      required String fileName,
      required Uint8List bytes,
    });
typedef WebArchivePickCallback =
    Future<({String fileName, Uint8List bytes})?> Function();

class WebDataTransferFileGateway implements DataTransferFileGateway {
  WebDataTransferFileGateway({
    WebSongLibraryStore? store,
    WebArchiveSaveCallback? saveArchive,
    WebArchivePickCallback? pickArchive,
  }) : _store = store ?? WebSongLibraryStore.instance,
       _saveArchive = saveArchive ?? downloadWebArchiveBytes,
       _pickArchive = pickArchive ?? _defaultPickArchive;

  final WebSongLibraryStore _store;
  final WebArchiveSaveCallback _saveArchive;
  final WebArchivePickCallback _pickArchive;

  static Future<({String fileName, Uint8List bytes})?> _defaultPickArchive() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const <String>['zip'],
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    return (fileName: picked.name, bytes: bytes);
  }

  @override
  Future<String?> saveArchiveBytes({
    required String suggestedFileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) {
    return _saveArchive(fileName: suggestedFileName, bytes: bytes);
  }

  @override
  Future<({String fileName, Uint8List bytes})?> pickArchiveBytes() {
    return _pickArchive();
  }

  @override
  Future<List<ExportableSongEntry>> readLibrarySongs(
    String rootDirectory,
  ) async {
    if (rootDirectory.trim().isEmpty || !_store.hasRoot(rootDirectory)) {
      return const <ExportableSongEntry>[];
    }
    final songs = _store.listSongs(rootDirectory);
    final entries = <ExportableSongEntry>[];
    for (final song in songs) {
      final relative = song.displayPath ?? song.path;
      final bytes = _store.readBytes(relative);
      if (bytes != null) {
        entries.add(ExportableSongEntry(relativePath: relative, bytes: bytes));
      }
    }
    return entries;
  }

  @override
  Future<Uint8List?> readLocalSongBytes({
    required String rootDirectory,
    required String relativePath,
  }) async {
    if (rootDirectory.trim().isEmpty || !_store.hasRoot(rootDirectory)) {
      return null;
    }
    final normalized = ArchivePathValidator.validateSongRelativePath(
      relativePath,
    );
    return _store.readBytes(normalized);
  }

  @override
  Future<StagedSongImport> stageSongWrites({
    required String rootDirectory,
    required List<ExportableSongEntry> songsToWrite,
  }) async {
    if (songsToWrite.isEmpty) {
      return const _NoopWebStagedSongImport();
    }
    if (!_store.hasRoot(rootDirectory)) {
      throw StateError(
        'Cannot import songs: song library "$rootDirectory" is not mounted in the browser.',
      );
    }

    final staged = <_StagedWebEntry>[];
    for (final song in songsToWrite) {
      final normalized = ArchivePathValidator.validateSongRelativePath(
        song.relativePath,
      );
      staged.add(
        _StagedWebEntry(
          relativePath: normalized,
          newBytes: Uint8List.fromList(song.bytes),
          originalBytes: _store.readBytes(normalized),
        ),
      );
    }
    return _WebStagedSongImport(
      store: _store,
      rootDirectory: rootDirectory,
      entries: staged,
    );
  }
}

class _NoopWebStagedSongImport implements StagedSongImport {
  const _NoopWebStagedSongImport();

  @override
  Future<void> commit() async {}

  @override
  Future<void> rollback() async {}
}

class _StagedWebEntry {
  const _StagedWebEntry({
    required this.relativePath,
    required this.newBytes,
    required this.originalBytes,
  });

  final String relativePath;
  final Uint8List newBytes;
  final Uint8List? originalBytes;
}

class _WebStagedSongImport implements StagedSongImport {
  _WebStagedSongImport({
    required this.store,
    required this.rootDirectory,
    required this.entries,
  });

  final WebSongLibraryStore store;
  final String rootDirectory;
  final List<_StagedWebEntry> entries;
  final List<_StagedWebEntry> _written = <_StagedWebEntry>[];

  @override
  Future<void> commit() async {
    try {
      for (final entry in entries) {
        await store.writeBytes(rootDirectory, entry.relativePath, entry.newBytes);
        _written.add(entry);
      }
    } catch (_) {
      await rollback();
      rethrow;
    }
  }

  @override
  Future<void> rollback() async {
    for (final entry in _written.reversed) {
      try {
        if (entry.originalBytes != null) {
          await store.writeBytes(
            rootDirectory,
            entry.relativePath,
            entry.originalBytes!,
          );
        } else {
          await store.deleteFile(rootDirectory, entry.relativePath);
        }
      } catch (_) {
        // Best-effort restore for remaining files.
      }
    }
    _written.clear();
  }
}
