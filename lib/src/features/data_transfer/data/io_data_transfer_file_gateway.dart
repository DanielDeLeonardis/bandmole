import 'dart:io';
import 'dart:typed_data';

import 'package:bandmole/src/features/data_transfer/domain/archive_path_validator.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/song_loader/data/android_saf_library.dart';
import 'package:bandmole/src/features/song_loader/data/io_song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_path_utils.dart';
import 'package:file_picker/file_picker.dart';

typedef SaveZipPathPicker =
    Future<String?> Function({
      required String suggestedFileName,
      required Uint8List bytes,
    });
typedef PickZipArchiveCallback =
    Future<({String fileName, Uint8List bytes})?> Function();

class IoDataTransferFileGateway implements DataTransferFileGateway {
  IoDataTransferFileGateway({
    SongLibraryScanner? scanner,
    AndroidSafLibrary safLibrary = const AndroidSafLibrary(),
    SaveZipPathPicker? saveZipPicker,
    PickZipArchiveCallback? pickZipArchive,
  }) : this._(
         scanner ?? const IoSongLibraryScanner(),
         safLibrary,
         saveZipPicker,
         pickZipArchive,
       );

  IoDataTransferFileGateway._(
    this._scanner,
    this._safLibrary,
    this._saveZipPicker,
    this._pickZipArchive,
  );

  final SongLibraryScanner _scanner;
  final AndroidSafLibrary _safLibrary;
  final SaveZipPathPicker? _saveZipPicker;
  final PickZipArchiveCallback? _pickZipArchive;

  @override
  Future<String?> saveArchiveBytes({
    required String suggestedFileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) async {
    final customPicker = _saveZipPicker;
    if (customPicker != null) {
      return customPicker(suggestedFileName: suggestedFileName, bytes: bytes);
    }
    final savedUri = await FilePicker.saveFile(
      dialogTitle: dialogTitle ?? 'Export BandMole Backup',
      fileName: suggestedFileName,
      mimeType: 'application/zip',
      type: FileType.custom,
      allowedExtensions: const <String>['zip'],
      bytes: bytes,
    );
    if (savedUri == null) return null;
    if (savedUri.scheme == 'file') {
      return savedUri.toFilePath();
    }
    return savedUri.toString();
  }

  @override
  Future<({String fileName, Uint8List bytes})?> pickArchiveBytes() async {
    final customPicker = _pickZipArchive;
    if (customPicker != null) {
      return customPicker();
    }
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const <String>['zip'],
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    return (fileName: picked.name, bytes: bytes);
  }

  @override
  Future<List<ExportableSongEntry>> readLibrarySongs(
    String rootDirectory,
  ) async {
    if (rootDirectory.trim().isEmpty) return const <ExportableSongEntry>[];
    final scan = await _scanner.scan(rootDirectory);
    final entries = <ExportableSongEntry>[];
    for (final song in scan.songs) {
      final relative = SongPathUtils.relativePath(song, rootDirectory);
      final safePath = ArchivePathValidator.validateSongRelativePath(relative);
      final List<int> bytes;
      if (song.path.startsWith('content://')) {
        bytes = await _safLibrary.readBytes(song.path);
      } else {
        bytes = await File(song.path).readAsBytes();
      }
      entries.add(
        ExportableSongEntry(
          relativePath: safePath,
          bytes: Uint8List.fromList(bytes),
        ),
      );
    }
    entries.sort((a, b) => a.relativePath.compareTo(b.relativePath));
    return List<ExportableSongEntry>.unmodifiable(entries);
  }

  @override
  Future<Uint8List?> readLocalSongBytes({
    required String rootDirectory,
    required String relativePath,
  }) async {
    final safePath = ArchivePathValidator.validateSongRelativePath(
      relativePath,
    );
    if (rootDirectory.trim().isEmpty) return null;
    if (rootDirectory.startsWith('content://')) {
      final scan = await _scanner.scan(rootDirectory);
      for (final song in scan.songs) {
        final current = SongPathUtils.relativePath(song, rootDirectory);
        if (current.toLowerCase() == safePath.toLowerCase()) {
          return Uint8List.fromList(await _safLibrary.readBytes(song.path));
        }
      }
      return null;
    }
    final target = _resolveContainedFile(rootDirectory, safePath);
    if (!await target.exists()) return null;
    return await target.readAsBytes();
  }

  @override
  Future<StagedSongImport> stageSongWrites({
    required String rootDirectory,
    required List<ExportableSongEntry> songsToWrite,
  }) async {
    if (songsToWrite.isEmpty) {
      return const _NoOpStagedSongImport();
    }
    if (rootDirectory.trim().isEmpty) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.unsafePath,
        'Select a song library folder before importing song files.',
      );
    }

    if (rootDirectory.startsWith('content://')) {
      return _SafStagedSongImport(
        rootDirectory: rootDirectory,
        songsToWrite: songsToWrite,
        safLibrary: _safLibrary,
        scanner: _scanner,
      );
    }

    final stagingDir = await Directory.systemTemp.createTemp(
      'bandmole_import_stage_',
    );
    final stagedItems = <_StagedFileRecord>[];
    try {
      for (var i = 0; i < songsToWrite.length; i++) {
        final song = songsToWrite[i];
        final safePath = ArchivePathValidator.validateSongRelativePath(
          song.relativePath,
        );
        final destination = _resolveContainedFile(rootDirectory, safePath);
        final stagedFile = File(
          '${stagingDir.path}${Platform.pathSeparator}in_$i.bin',
        );
        await stagedFile.writeAsBytes(song.bytes, flush: true);
        stagedItems.add(
          _StagedFileRecord(
            relativePath: safePath,
            stagedFile: stagedFile,
            destination: destination,
            backupFile: File(
              '${stagingDir.path}${Platform.pathSeparator}bak_$i.bin',
            ),
          ),
        );
      }
      return _IoStagedSongImport(
        stagingDir: stagingDir,
        items: stagedItems,
      );
    } catch (_) {
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
      rethrow;
    }
  }

  File _resolveContainedFile(String rootDirectory, String safeRelativePath) {
    final normalizedRoot = Directory(rootDirectory).absolute.path;
    final relativeNative = safeRelativePath.replaceAll(
      '/',
      Platform.pathSeparator,
    );
    final candidate = File(
      '$normalizedRoot${Platform.pathSeparator}$relativeNative',
    ).absolute;
    final rootPrefix = normalizedRoot.endsWith(Platform.pathSeparator)
        ? normalizedRoot
        : '$normalizedRoot${Platform.pathSeparator}';
    final isContained = Platform.isWindows
        ? candidate.path.toLowerCase().startsWith(rootPrefix.toLowerCase())
        : candidate.path.startsWith(rootPrefix);
    if (!isContained) {
      throw ArchiveValidationException(
        ArchiveValidationErrorCode.unsafePath,
        'Song destination "$safeRelativePath" escapes the configured song directory.',
      );
    }
    return candidate;
  }
}

class _NoOpStagedSongImport implements StagedSongImport {
  const _NoOpStagedSongImport();

  @override
  Future<void> commit() async {}

  @override
  Future<void> rollback() async {}
}

class _StagedFileRecord {
  _StagedFileRecord({
    required this.relativePath,
    required this.stagedFile,
    required this.destination,
    required this.backupFile,
  });

  final String relativePath;
  final File stagedFile;
  final File destination;
  final File backupFile;
  bool existedBefore = false;
  bool written = false;
}

class _IoStagedSongImport implements StagedSongImport {
  _IoStagedSongImport({required this.stagingDir, required this.items});

  final Directory stagingDir;
  final List<_StagedFileRecord> items;

  @override
  Future<void> commit() async {
    try {
      for (final item in items) {
        if (await item.destination.exists()) {
          item.existedBefore = true;
          await item.destination.copy(item.backupFile.path);
        } else {
          await item.destination.parent.create(recursive: true);
        }
        final bytes = await item.stagedFile.readAsBytes();
        await item.destination.writeAsBytes(bytes, flush: true);
        item.written = true;
      }
      await _cleanupStaging();
    } catch (_) {
      await rollback();
      rethrow;
    }
  }

  @override
  Future<void> rollback() async {
    for (final item in items.reversed) {
      if (!item.written) continue;
      try {
        if (item.existedBefore && await item.backupFile.exists()) {
          final original = await item.backupFile.readAsBytes();
          await item.destination.writeAsBytes(original, flush: true);
        } else if (!item.existedBefore && await item.destination.exists()) {
          await item.destination.delete();
        }
      } catch (_) {
        // Continue restoring remaining files on best-effort rollback.
      }
      item.written = false;
    }
    await _cleanupStaging();
  }

  Future<void> _cleanupStaging() async {
    try {
      if (await stagingDir.exists()) {
        await stagingDir.delete(recursive: true);
      }
    } catch (_) {
      // Ignore temp cleanup failure.
    }
  }
}

class _SafStagedSongImport implements StagedSongImport {
  _SafStagedSongImport({
    required this.rootDirectory,
    required this.songsToWrite,
    required this.safLibrary,
    required this.scanner,
  });

  final String rootDirectory;
  final List<ExportableSongEntry> songsToWrite;
  final AndroidSafLibrary safLibrary;
  final SongLibraryScanner scanner;
  final List<({String relativePath, Uint8List? originalBytes, String? uri})>
      _applied =
          <({String relativePath, Uint8List? originalBytes, String? uri})>[];

  @override
  Future<void> commit() async {
    try {
      final scan = await scanner.scan(rootDirectory);
      final byRel = <String, String>{
        for (final song in scan.songs)
          SongPathUtils.relativePath(song, rootDirectory).toLowerCase():
              song.path,
      };
      for (final song in songsToWrite) {
        final safePath = ArchivePathValidator.validateSongRelativePath(
          song.relativePath,
        );
        final existingUri = byRel[safePath.toLowerCase()];
        Uint8List? previous;
        if (existingUri != null) {
          previous = Uint8List.fromList(
            await safLibrary.readBytes(existingUri),
          );
        }
        final writtenUri = await safLibrary.writeBytes(
          treeUri: existingUri == null ? rootDirectory : null,
          uri: existingUri,
          relativePath: existingUri == null ? safePath : null,
          bytes: song.bytes,
          overwrite: true,
          createSubfolders: existingUri == null,
        );
        _applied.add((
          relativePath: safePath,
          originalBytes: previous,
          uri: writtenUri,
        ));
      }
    } catch (_) {
      await rollback();
      rethrow;
    }
  }

  @override
  Future<void> rollback() async {
    for (final entry in _applied.reversed) {
      final uri = entry.uri;
      if (uri == null) continue;
      try {
        if (entry.originalBytes != null) {
          await safLibrary.writeBytes(
            uri: uri,
            bytes: entry.originalBytes!,
            overwrite: true,
          );
        } else {
          await safLibrary.deleteDocument(uri);
        }
      } catch (_) {}
    }
    _applied.clear();
  }
}
