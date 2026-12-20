import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

abstract final class ArchivePathValidator {
  static final RegExp _windowsDrive = RegExp(r'^[a-zA-Z]:');
  static final RegExp _controlChars = RegExp(r'[\x00-\x1f]');

  /// Validates and normalizes an archive-relative song path (e.g. `rock/song.chopro`).
  /// Throws [ArchiveValidationException] if the path attempts traversal,
  /// uses an absolute/drive-qualified path, or is not a supported song file.
  static String validateSongRelativePath(String rawPath) {
    if (rawPath.isEmpty || _controlChars.hasMatch(rawPath)) {
      throw ArchiveValidationException(
        ArchiveValidationErrorCode.unsafePath,
        'Song archive path is empty or contains control characters.',
      );
    }

    final normalized = rawPath.replaceAll('\\', '/');
    if (normalized.startsWith('/') ||
        normalized.endsWith('/') ||
        _windowsDrive.hasMatch(normalized)) {
      throw ArchiveValidationException(
        ArchiveValidationErrorCode.unsafePath,
        'Song archive path "$rawPath" must be relative.',
      );
    }

    final segments = normalized.split('/');
    for (final segment in segments) {
      if (segment.isEmpty || segment == '.' || segment == '..') {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.unsafePath,
          'Song archive path "$rawPath" contains unsafe traversal segments.',
        );
      }
      if (segment.contains(':')) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.unsafePath,
          'Song archive path "$rawPath" contains illegal characters.',
        );
      }
    }

    if (!SongFile(path: normalized).isSupportedExtension) {
      throw ArchiveValidationException(
        ArchiveValidationErrorCode.unsafePath,
        'Song archive path "$rawPath" does not have a supported song extension.',
      );
    }

    return segments.join('/');
  }

  /// Validates and normalizes a relative asset path (such as `{image: src="..."}`)
  /// strictly inside the song library root, rejecting absolute paths, traversal
  /// segments, URLs/schemes, and unsupported extensions. Returns `null` when
  /// [rawPath] is unsafe or unsupported.
  static String? validateRelativeAssetPath(
    String rawPath, {
    Set<String> allowedExtensions = const <String>{
      '.png',
      '.jpg',
      '.jpeg',
      '.gif',
      '.webp',
      '.svg',
    },
  }) {
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty || _controlChars.hasMatch(trimmed)) return null;
    final normalized = trimmed.replaceAll('\\', '/');
    if (normalized.startsWith('/') ||
        normalized.endsWith('/') ||
        _windowsDrive.hasMatch(normalized)) {
      return null;
    }
    final segments = normalized.split('/');
    for (final segment in segments) {
      if (segment.isEmpty ||
          segment == '.' ||
          segment == '..' ||
          segment.contains(':')) {
        return null;
      }
    }
    final last = segments.last.toLowerCase();
    final dot = last.lastIndexOf('.');
    if (dot <= 0) return null;
    final ext = last.substring(dot);
    if (!allowedExtensions.contains(ext)) return null;
    return segments.join('/');
  }

  /// Ensures a resolved local destination path stays strictly inside [rootDirectory].
  static bool isContainedWithinRoot({
    required String rootDirectory,
    required String relativePath,
  }) {
    try {
      validateSongRelativePath(relativePath);
    } on ArchiveValidationException {
      return false;
    }
    return rootDirectory.trim().isNotEmpty;
  }
}
