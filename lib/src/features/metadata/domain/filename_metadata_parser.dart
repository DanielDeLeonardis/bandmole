import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';

abstract final class FilenameMetadataParser {
  static final RegExp _leadingTrackNumber = RegExp(
    r'^\d{1,3}\s*(?:[-._)]|\s)\s*',
  );
  static final RegExp _trailingParen = RegExp(
    r'^(.+?)\s*[\(\[]([^()\[\]]+)[\)\]]\s*$',
  );

  static MetadataQuery parse(
    String? filePath, {
    SongMetadata? existingMetadata,
    bool enableFilenameMatching = true,
    Iterable<String>? ignoredTokens,
  }) {
    var title = existingMetadata?.title?.trim() ?? '';
    var artist = existingMetadata?.artist?.trim() ?? '';
    var release = existingMetadata?.album?.trim() ?? '';

    final normalizedIgnored = (ignoredTokens ??
            BandMoleDatabase.defaultIgnoredFilenameTokens)
        .map((token) => token.trim().toLowerCase())
        .where((token) => token.isNotEmpty)
        .toSet();

    if (enableFilenameMatching &&
        filePath != null &&
        filePath.trim().isNotEmpty) {
      final parsed = _parseFileNameOnly(filePath, normalizedIgnored);
      if (title.isEmpty && parsed.title.isNotEmpty) {
        title = parsed.title;
      }
      if (artist.isEmpty && parsed.artist.isNotEmpty) {
        artist = parsed.artist;
      }
      if (release.isEmpty && parsed.release.isNotEmpty) {
        release = parsed.release;
      }
    }

    return MetadataQuery(title: title, artist: artist, release: release);
  }

  static MetadataQuery _parseFileNameOnly(
    String filePath,
    Set<String> ignoredTokens,
  ) {
    final segments = filePath.split(RegExp(r'[\\/]'));
    final basename = segments.isNotEmpty ? segments.last : filePath;
    var stem = basename.replaceFirst(RegExp(r'\.[^.]+$'), '').trim();
    if (stem.isEmpty) return const MetadataQuery();

    stem = stem.replaceAll('_', ' ');
    stem = stem.replaceFirst(_leadingTrackNumber, '');
    stem = _collapseWhitespace(stem);

    final dashParts = stem
        .split(RegExp(r'\s+[-–—]\s+'))
        .map(_collapseWhitespace)
        .where((part) => part.isNotEmpty)
        .toList(growable: false);

    if (dashParts.length >= 3) {
      return MetadataQuery(
        artist: dashParts[0],
        release: dashParts[1],
        title: _stripIgnoredSuffix(
          dashParts.sublist(2).join(' - '),
          ignoredTokens,
        ),
      );
    }

    if (dashParts.length == 2) {
      return MetadataQuery(
        artist: dashParts[0],
        title: _stripIgnoredSuffix(dashParts[1], ignoredTokens),
      );
    }

    final parenMatch = _trailingParen.firstMatch(stem);
    if (parenMatch != null) {
      final main = _collapseWhitespace(parenMatch.group(1)!);
      final tag = _collapseWhitespace(parenMatch.group(2)!);
      if (!_isIgnoredTag(tag, ignoredTokens)) {
        return MetadataQuery(title: main, artist: tag);
      }
      return MetadataQuery(title: main);
    }

    return MetadataQuery(title: stem);
  }

  static String _stripIgnoredSuffix(String input, Set<String> ignoredTokens) {
    final match = _trailingParen.firstMatch(input);
    if (match != null && _isIgnoredTag(match.group(2)!, ignoredTokens)) {
      return _collapseWhitespace(match.group(1)!);
    }
    return input;
  }

  static bool _isIgnoredTag(String tag, Set<String> ignoredTokens) {
    final normalized = tag.trim().toLowerCase();
    if (ignoredTokens.contains(normalized)) return true;
    return ignoredTokens.any(normalized.contains);
  }

  static String _collapseWhitespace(String value) =>
      value.trim().replaceAll(RegExp(r'\s+'), ' ');
}
