import 'dart:typed_data';

import 'package:bandmole/src/features/data_transfer/domain/data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';

class UnsupportedDataTransferFileGateway implements DataTransferFileGateway {
  const UnsupportedDataTransferFileGateway();

  @override
  Future<({String fileName, Uint8List bytes})?> pickArchiveBytes() {
    throw UnsupportedError('Archive import is not supported on this platform.');
  }

  @override
  Future<List<ExportableSongEntry>> readLibrarySongs(String rootDirectory) async =>
      const <ExportableSongEntry>[];

  @override
  Future<Uint8List?> readLocalSongBytes({
    required String rootDirectory,
    required String relativePath,
  }) async => null;

  @override
  Future<String?> saveArchiveBytes({
    required String suggestedFileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) {
    throw UnsupportedError('Archive export is not supported on this platform.');
  }

  @override
  Future<StagedSongImport> stageSongWrites({
    required String rootDirectory,
    required List<ExportableSongEntry> songsToWrite,
  }) {
    throw UnsupportedError('Song file import is not supported on this platform.');
  }
}
