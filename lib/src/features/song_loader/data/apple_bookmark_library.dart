import 'package:flutter/services.dart';

/// Persists and resolves native Apple security-scoped folder bookmarks
/// (`NSURL.bookmarkData` / `startAccessingSecurityScopedResource`) on macOS
/// and iOS via a platform [MethodChannel].
///
/// On non-Apple platforms (or when no native handler is registered in tests),
/// all methods degrade safely without throwing.
class AppleBookmarkLibrary {
  static const MethodChannel _channel = MethodChannel(
    'bandmole/apple_bookmarks',
  );

  const AppleBookmarkLibrary();

  /// Persists a security-scoped bookmark for [path] so the app can regain
  /// sandboxed folder access across restarts.
  Future<bool> saveBookmark(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return false;
    try {
      final saved = await _channel.invokeMethod<bool>('saveBookmark', {
        'path': trimmed,
      });
      return saved ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Resolves a previously saved security-scoped bookmark for [path] and
  /// activates sandboxed access for the current process.
  ///
  /// Returns the resolved canonical path when access is granted, or `null` if
  /// no bookmark exists or access could not be restored.
  Future<String?> resolveBookmark(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return null;
    try {
      final resolved = await _channel.invokeMethod<String>('resolveBookmark', {
        'path': trimmed,
      });
      if (resolved == null || resolved.trim().isEmpty) {
        return null;
      }
      return resolved;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Releases active security-scoped resource access for [path].
  Future<void> stopAccessing(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('stopAccessing', {'path': trimmed});
    } on MissingPluginException {
      // Safe no-op on non-Apple platforms.
    } on PlatformException {
      // Safe no-op if the bookmark was already released.
    }
  }
}
