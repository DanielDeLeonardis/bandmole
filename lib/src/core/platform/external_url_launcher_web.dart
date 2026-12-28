import 'dart:js_interop';

import 'external_url_launcher.dart';

@JS('window.open')
external JSAny? _jsWindowOpen(String url, String target, String features);

class WebExternalUrlLauncher implements ExternalUrlLauncher {
  const WebExternalUrlLauncher();

  @override
  Future<bool> openHttpUrl(String url) async {
    final safeUrl = ExternalUrlLauncher.sanitizeHttpUrl(url);
    if (safeUrl == null) return false;
    try {
      _jsWindowOpen(safeUrl, '_blank', 'noopener,noreferrer');
      return true;
    } catch (_) {
      return false;
    }
  }
}

ExternalUrlLauncher createExternalUrlLauncher() =>
    const WebExternalUrlLauncher();
