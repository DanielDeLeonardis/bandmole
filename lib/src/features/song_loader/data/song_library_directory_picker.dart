import 'dart:io';

import 'package:filepicker_windows/filepicker_windows.dart' as windows_picker;

typedef DirectoryExistsCheck = bool Function(String path);
typedef WindowsDirectoryDialogRunner =
    String? Function(String title, String? initialDirectory);

/// Resolves safe initial directories for native folder pickers and shields
/// Windows `DirectoryPicker` calls from `SHCreateItemFromParsingName` errors
/// (such as `HRESULT(0x80070002)`) when a remembered path no longer exists.
class SongLibraryDirectoryPickerHelper {
  const SongLibraryDirectoryPickerHelper._();

  static bool _defaultDirectoryExists(String path) {
    try {
      return Directory(path).existsSync();
    } on FileSystemException {
      return false;
    }
  }

  static String? _defaultWindowsDialogRunner(
    String title,
    String? initialDirectory,
  ) {
    final picker = windows_picker.DirectoryPicker()
      ..title = title
      ..initialDirectory = initialDirectory;
    return picker.getDirectory()?.path;
  }

  /// Resolves [preferredDirectory] (walking up to its nearest existing parent
  /// directory if it is missing), falling back to [fallbackDirectory] when it
  /// exists, or `null` if no valid existing directory is available.
  static String? resolveInitialDirectory(
    String? preferredDirectory, {
    String? fallbackDirectory,
    DirectoryExistsCheck? directoryExists,
    bool? normalizeWindowsSeparators,
  }) {
    final exists = directoryExists ?? _defaultDirectoryExists;
    final useWindowsSeparators =
        normalizeWindowsSeparators ?? Platform.isWindows;

    final resolvedPreferred = _findExistingDirectoryOrAncestor(
      preferredDirectory,
      exists: exists,
      useWindowsSeparators: useWindowsSeparators,
    );
    if (resolvedPreferred != null) {
      return resolvedPreferred;
    }

    return _findExistingDirectory(
      fallbackDirectory,
      exists: exists,
      useWindowsSeparators: useWindowsSeparators,
    );
  }

  static String? _sanitizePath(
    String? rawPath, {
    required bool useWindowsSeparators,
  }) {
    if (rawPath == null) return null;
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty || trimmed.startsWith('content://')) {
      return null;
    }
    return useWindowsSeparators ? trimmed.replaceAll('/', '\\') : trimmed;
  }

  static String? _findExistingDirectory(
    String? rawPath, {
    required DirectoryExistsCheck exists,
    required bool useWindowsSeparators,
  }) {
    final candidate = _sanitizePath(
      rawPath,
      useWindowsSeparators: useWindowsSeparators,
    );
    if (candidate == null) return null;
    return exists(candidate) ? candidate : null;
  }

  static String? _findExistingDirectoryOrAncestor(
    String? rawPath, {
    required DirectoryExistsCheck exists,
    required bool useWindowsSeparators,
  }) {
    var current = _sanitizePath(
      rawPath,
      useWindowsSeparators: useWindowsSeparators,
    );
    while (current != null) {
      if (exists(current)) {
        return current;
      }
      final parent = _parentDirectory(
        current,
        useWindowsSeparators: useWindowsSeparators,
      );
      if (parent == null || parent == current) {
        return null;
      }
      current = parent;
    }
    return null;
  }

  static String? _parentDirectory(
    String path, {
    required bool useWindowsSeparators,
  }) {
    final separator = useWindowsSeparators ? '\\' : '/';
    var trimmed = path;
    while (trimmed.length > 1 && trimmed.endsWith(separator)) {
      if (useWindowsSeparators && trimmed.length == 3 && trimmed[1] == ':') {
        break;
      }
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }

    final lastSep = trimmed.lastIndexOf(separator);
    if (lastSep < 0) {
      return null;
    }
    if (lastSep == 0) {
      return separator;
    }
    if (useWindowsSeparators && lastSep == 2 && trimmed[1] == ':') {
      return '${trimmed.substring(0, 2)}\\';
    }
    if (useWindowsSeparators && trimmed.startsWith('\\\\')) {
      final afterUnc = trimmed.substring(2);
      final firstSep = afterUnc.indexOf('\\');
      if (firstSep < 0 || lastSep <= firstSep + 2) {
        return null;
      }
    }
    return trimmed.substring(0, lastSep);
  }

  /// Opens the Windows folder picker with a validated initial directory.
  /// If invoking the dialog with an initial directory throws (for example a
  /// Win32 `WindowsException` from `SHCreateItemFromParsingName`), retries once
  /// with `initialDirectory: null`.
  static String? pickWindowsDirectory({
    required String title,
    String? initialDirectory,
    String? fallbackDirectory,
    DirectoryExistsCheck? directoryExists,
    WindowsDirectoryDialogRunner? dialogRunner,
  }) {
    final runner = dialogRunner ?? _defaultWindowsDialogRunner;
    final safeInitial = resolveInitialDirectory(
      initialDirectory,
      fallbackDirectory: fallbackDirectory,
      directoryExists: directoryExists,
      normalizeWindowsSeparators: true,
    );
    try {
      return runner(title, safeInitial);
    } catch (_) {
      if (safeInitial == null) {
        rethrow;
      }
      return runner(title, null);
    }
  }
}
