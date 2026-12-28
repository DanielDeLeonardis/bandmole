import 'dart:typed_data';

import 'pdf_file_saver.dart';

class StubPdfFileSaver implements PdfFileSaver {
  const StubPdfFileSaver();

  @override
  Future<PdfSaveResult?> savePdf({
    required Uint8List bytes,
    required String suggestedFileName,
    required String dialogTitle,
  }) async => null;
}

PdfFileSaver createPdfFileSaver() => const StubPdfFileSaver();
