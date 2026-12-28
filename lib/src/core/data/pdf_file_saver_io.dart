import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'pdf_file_saver.dart';

typedef SavePdfPathPicker =
    Future<String?> Function({
      required String dialogTitle,
      required String fileName,
      required Uint8List bytes,
    });

class IoPdfFileSaver implements PdfFileSaver {
  const IoPdfFileSaver({this.pathPicker});

  final SavePdfPathPicker? pathPicker;

  @override
  Future<PdfSaveResult?> savePdf({
    required Uint8List bytes,
    required String suggestedFileName,
    required String dialogTitle,
  }) async {
    final normalizedName = suggestedFileName.toLowerCase().endsWith('.pdf')
        ? suggestedFileName
        : '$suggestedFileName.pdf';

    final customPicker = pathPicker;
    if (customPicker != null) {
      final pickedPath = await customPicker(
        dialogTitle: dialogTitle,
        fileName: normalizedName,
        bytes: bytes,
      );
      if (pickedPath == null || pickedPath.trim().isEmpty) return null;
      final targetPath = pickedPath.toLowerCase().endsWith('.pdf')
          ? pickedPath
          : '$pickedPath.pdf';
      await File(targetPath).writeAsBytes(bytes, flush: true);
      return PdfSaveResult(fileName: normalizedName, savedPath: targetPath);
    }

    final savedUri = await FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: normalizedName,
      mimeType: 'application/pdf',
      type: FileType.custom,
      allowedExtensions: const <String>['pdf'],
      bytes: bytes,
    );
    if (savedUri == null) return null;
    final resolvedPath = savedUri.scheme == 'file'
        ? savedUri.toFilePath()
        : savedUri.toString();
    if (savedUri.scheme == 'file') {
      final file = File(resolvedPath);
      if (!await file.exists() || await file.length() == 0) {
        await file.writeAsBytes(bytes, flush: true);
      }
    }
    return PdfSaveResult(fileName: normalizedName, savedPath: resolvedPath);
  }
}

PdfFileSaver createPdfFileSaver() => const IoPdfFileSaver();
