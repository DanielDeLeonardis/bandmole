import 'dart:typed_data';

import 'pdf_file_saver_stub.dart'
    if (dart.library.io) 'pdf_file_saver_io.dart'
    if (dart.library.js_interop) 'pdf_file_saver_web.dart'
    as impl;

class PdfSaveResult {
  const PdfSaveResult({
    required this.fileName,
    this.savedPath,
    this.isWebDownload = false,
  });

  final String fileName;
  final String? savedPath;
  final bool isWebDownload;
}

abstract interface class PdfFileSaver {
  Future<PdfSaveResult?> savePdf({
    required Uint8List bytes,
    required String suggestedFileName,
    required String dialogTitle,
  });
}

PdfFileSaver createPlatformPdfFileSaver() => impl.createPdfFileSaver();
