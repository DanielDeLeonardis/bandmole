import 'external_url_launcher_stub.dart'
    if (dart.library.io) 'external_url_launcher_io.dart'
    if (dart.library.js_interop) 'external_url_launcher_web.dart';

/// Platform-neutral launcher for safe `http://` and `https://` links embedded
/// in ChordPro markup (e.g. `<span href="https://...">YouTube Video</span>`).
abstract interface class ExternalUrlLauncher {
  /// Opens [url] in the system browser if it is a valid `http` or `https` URL.
  /// Returns `true` when the platform launch succeeded, `false` otherwise.
  Future<bool> openHttpUrl(String url);

  /// Trims and validates [raw] as a safe `http://` or `https://` URL with a
  /// non-empty host. Rejects non-HTTP schemes (`javascript:`, `file:`, etc.)
  /// and control characters.
  static String? sanitizeHttpUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.codeUnits.any((c) => c < 0x20 || c == 0x7F)) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return null;
    if (!uri.hasAuthority || uri.host.trim().isEmpty) return null;
    return uri.toString();
  }
}

ExternalUrlLauncher createPlatformExternalUrlLauncher() =>
    createExternalUrlLauncher();
