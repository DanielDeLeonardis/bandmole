import 'dart:typed_data';

import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';

/// Represents a staged set of song-file extractions/overwrites that can be
/// committed once the database transaction succeeds or rolled back cleanly on error.
abstract interface class StagedSongImport {
  Future<void> commit();
  Future<void> rollback();
}

abstract interface class DataTransferFileGateway {
  /// Prompts the user to pick a `.zip` output path and writes [bytes].
  /// Returns the saved destination path, or `null` if cancelled.
  Future<String?> saveArchiveBytes({
    required String suggestedFileName,
    required Uint8List bytes,
    String? dialogTitle,
  });

  /// Prompts the user to pick a `.zip` archive to import.
  /// Returns `(fileName, bytes)`, or `null` if cancelled.
  Future<({String fileName, Uint8List bytes})?> pickArchiveBytes();

  /// Reads raw bytes for all supported songs under [rootDirectory] as relative paths.
  Future<List<ExportableSongEntry>> readLibrarySongs(String rootDirectory);

  /// Reads bytes of a single local song at [relativePath] under [rootDirectory],
  /// or returns `null` if the file does not exist locally.
  Future<Uint8List?> readLocalSongBytes({
    required String rootDirectory,
    required String relativePath,
  });

  /// Stages song-file writes in a temporary area and backs up any overwritten
  /// local targets so [StagedSongImport.commit] / [StagedSongImport.rollback]
  /// can finalize or undo all file mutations atomically with database changes.
  Future<StagedSongImport> stageSongWrites({
    required String rootDirectory,
    required List<ExportableSongEntry> songsToWrite,
  });
}
