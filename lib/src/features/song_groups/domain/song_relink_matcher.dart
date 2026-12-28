import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_path_utils.dart';

enum SongRelinkMatchReason {
  movedToAnotherFolder,
  convertedExtension,
  similarFilename,
}

class SongRelinkSuggestion {
  const SongRelinkSuggestion({
    required this.song,
    required this.relativePath,
    required this.score,
    required this.reason,
  });

  final SongFile song;
  final String relativePath;
  final int score;
  final SongRelinkMatchReason reason;
}

/// Deterministic filename-heuristic matcher that suggests likely moved,
/// renamed, or converted targets for broken gig song references. Always
/// presents ranked suggestions for explicit user confirmation rather than
/// silently mutating ambiguous links.
class SongRelinkMatcher {
  const SongRelinkMatcher._();

  static final RegExp _extensionPattern = RegExp(r'\.[^.]+$');
  static final RegExp _leadingTrackNumber = RegExp(r'^\s*\d+[\s._-]+');
  static final RegExp _nonAlnum = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

  static List<SongRelinkSuggestion> suggest({
    required String brokenRelativePath,
    required List<SongFile> availableSongs,
    String? rootDirectory,
    int limit = 5,
  }) {
    final normalizedBroken = brokenRelativePath
        .replaceAll('\\', '/')
        .trim()
        .toLowerCase();
    if (normalizedBroken.isEmpty || availableSongs.isEmpty) {
      return const <SongRelinkSuggestion>[];
    }

    final brokenFileName = normalizedBroken.split('/').last;
    final brokenStem = brokenFileName.replaceFirst(_extensionPattern, '');
    final brokenNorm = _normalizeStem(brokenStem);
    final brokenTokens = _tokenize(brokenNorm);

    final suggestions = <SongRelinkSuggestion>[];

    for (final song in availableSongs) {
      final relPath = SongPathUtils.relativePath(song, rootDirectory);
      final normalizedRel = relPath.replaceAll('\\', '/').trim().toLowerCase();
      if (normalizedRel == normalizedBroken) continue;

      final candFileName = normalizedRel.split('/').last;
      final candStem = candFileName.replaceFirst(_extensionPattern, '');
      final candNorm = _normalizeStem(candStem);

      if (candFileName == brokenFileName) {
        suggestions.add(
          SongRelinkSuggestion(
            song: song,
            relativePath: relPath,
            score: 96,
            reason: SongRelinkMatchReason.movedToAnotherFolder,
          ),
        );
        continue;
      }

      if (candStem == brokenStem ||
          (brokenNorm.isNotEmpty && candNorm == brokenNorm)) {
        final brokenExt = _extensionPattern.firstMatch(brokenFileName)?.group(0) ?? '';
        final candExt = _extensionPattern.firstMatch(candFileName)?.group(0) ?? '';
        final reason = brokenExt != candExt
            ? SongRelinkMatchReason.convertedExtension
            : SongRelinkMatchReason.similarFilename;
        suggestions.add(
          SongRelinkSuggestion(
            song: song,
            relativePath: relPath,
            score: 92,
            reason: reason,
          ),
        );
        continue;
      }

      final candTokens = _tokenize(candNorm);
      final score = _similarityScore(
        brokenNorm: brokenNorm,
        candNorm: candNorm,
        brokenTokens: brokenTokens,
        candTokens: candTokens,
      );
      if (score >= 40) {
        suggestions.add(
          SongRelinkSuggestion(
            song: song,
            relativePath: relPath,
            score: score,
            reason: SongRelinkMatchReason.similarFilename,
          ),
        );
      }
    }

    suggestions.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      return a.relativePath.toLowerCase().compareTo(
        b.relativePath.toLowerCase(),
      );
    });

    if (suggestions.length > limit) {
      return List<SongRelinkSuggestion>.unmodifiable(suggestions.take(limit));
    }
    return List<SongRelinkSuggestion>.unmodifiable(suggestions);
  }

  /// Returns a single unambiguous high-confidence suggestion for pre-filling
  /// (never auto-saving without confirmation), or `null` when ambiguous.
  static SongRelinkSuggestion? singleHighConfidenceMatch(
    List<SongRelinkSuggestion> suggestions,
  ) {
    if (suggestions.isEmpty) return null;
    final top = suggestions.first;
    if (top.score < 90) return null;
    if (suggestions.length > 1 && top.score - suggestions[1].score < 10) {
      return null;
    }
    return top;
  }

  static String _normalizeStem(String stem) {
    final withoutTrack = stem.replaceFirst(_leadingTrackNumber, '');
    return withoutTrack.replaceAll(_nonAlnum, ' ').trim();
  }

  static Set<String> _tokenize(String normalized) {
    return normalized
        .split(' ')
        .where((token) => token.length >= 2)
        .toSet();
  }

  static int _similarityScore({
    required String brokenNorm,
    required String candNorm,
    required Set<String> brokenTokens,
    required Set<String> candTokens,
  }) {
    if (brokenNorm.isEmpty || candNorm.isEmpty) return 0;
    var score = 0;

    if (brokenTokens.isNotEmpty && candTokens.isNotEmpty) {
      final intersection = brokenTokens.intersection(candTokens).length;
      final union = brokenTokens.union(candTokens).length;
      if (intersection > 0) {
        score = ((intersection / union) * 84).round();
      }
    }

    if (candNorm.contains(brokenNorm) || brokenNorm.contains(candNorm)) {
      final shorter = brokenNorm.length < candNorm.length
          ? brokenNorm.length
          : candNorm.length;
      final longer = brokenNorm.length > candNorm.length
          ? brokenNorm.length
          : candNorm.length;
      final ratioScore = ((shorter / longer) * 86).round();
      if (ratioScore > score) score = ratioScore;
    }

    return score.clamp(0, 88);
  }
}
