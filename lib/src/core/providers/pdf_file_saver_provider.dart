import 'package:bandmole/src/core/data/pdf_file_saver.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final pdfFileSaverProvider = Provider<PdfFileSaver>(
  (ref) => createPlatformPdfFileSaver(),
);
