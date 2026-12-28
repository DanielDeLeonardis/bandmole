import 'dart:js_interop';
import 'dart:typed_data';

import 'pdf_file_saver.dart';

@JS('Blob')
extension type _JsPdfBlob._(JSObject _) implements JSObject {
  external factory _JsPdfBlob(JSArray<JSAny> parts, _JsPdfBlobOptions options);
}

extension type _JsPdfBlobOptions._(JSObject _) implements JSObject {
  external factory _JsPdfBlobOptions({String type});
}

@JS('URL')
extension type _JsPdfUrl._(JSObject _) implements JSObject {
  external static String createObjectURL(_JsPdfBlob blob);
  external static void revokeObjectURL(String url);
}

@JS('document')
external _JsPdfDocument get _pdfDocument;

extension type _JsPdfDocument._(JSObject _) implements JSObject {
  external _JsPdfAnchor createElement(String tagName);
  external _JsPdfBody? get body;
}

extension type _JsPdfBody._(JSObject _) implements JSObject {
  external void appendChild(_JsPdfAnchor child);
  external void removeChild(_JsPdfAnchor child);
}

extension type _JsPdfAnchor._(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
}

class WebPdfFileSaver implements PdfFileSaver {
  const WebPdfFileSaver();

  @override
  Future<PdfSaveResult?> savePdf({
    required Uint8List bytes,
    required String suggestedFileName,
    required String dialogTitle,
  }) async {
    final normalizedName = suggestedFileName.toLowerCase().endsWith('.pdf')
        ? suggestedFileName
        : '$suggestedFileName.pdf';
    final blob = _JsPdfBlob(
      <JSAny>[bytes.toJS].toJS,
      _JsPdfBlobOptions(type: 'application/pdf'),
    );
    final url = _JsPdfUrl.createObjectURL(blob);
    final anchor = _pdfDocument.createElement('a')
      ..href = url
      ..download = normalizedName;
    final body = _pdfDocument.body;
    if (body != null) {
      body.appendChild(anchor);
      anchor.click();
      body.removeChild(anchor);
    } else {
      anchor.click();
    }
    Future<void>.delayed(const Duration(seconds: 5), () {
      try {
        _JsPdfUrl.revokeObjectURL(url);
      } catch (_) {}
    });
    return PdfSaveResult(fileName: normalizedName, isWebDownload: true);
  }
}

PdfFileSaver createPdfFileSaver() => const WebPdfFileSaver();
