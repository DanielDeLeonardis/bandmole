import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';

abstract final class ChordProMetadataMerger {
  static const String _utf8Bom = '\uFEFF';
  static final RegExp _directivePattern = RegExp(
    r'^\s*\{([A-Za-z_][\w-]*!?)(?:(?::\s*|\s+)(.*?))?\}\s*$',
  );
  static final RegExp _metaValuePattern = RegExp(
    r'^([A-Za-z_][\w-]*)(?::\s*|\s+)(.+)$',
  );

  static const Map<String, MetadataField> _nameToField = <String, MetadataField>{
    'title': MetadataField.title,
    't': MetadataField.title,
    'artist': MetadataField.artist,
    'album': MetadataField.album,
    'year': MetadataField.year,
    'duration': MetadataField.duration,
    'composer': MetadataField.composer,
    'lyricist': MetadataField.lyricist,
  };

  static SongMetadata extract(String chordProText) {
    String? title;
    String? artist;
    String? album;
    String? year;
    String? duration;
    final composers = <String>[];
    final lyricists = <String>[];

    final normalized = _stripBom(chordProText);
    final document = ChordProDocument(normalized);
    for (final line in document.lines) {
      final parsed = _parseMetadataDirectiveLine(line);
      if (parsed == null) continue;
      final value = parsed.value.trim();
      if (value.isEmpty) continue;
      switch (parsed.field) {
        case MetadataField.title:
          title ??= value;
        case MetadataField.artist:
          artist ??= value;
        case MetadataField.album:
          album ??= value;
        case MetadataField.year:
          year ??= value;
        case MetadataField.duration:
          duration ??= value;
        case MetadataField.composer:
          composers.add(value);
        case MetadataField.lyricist:
          lyricists.add(value);
      }
    }

    return SongMetadata(
      title: title,
      artist: artist,
      album: album,
      year: year,
      duration: duration,
      composers: SongMetadata.normalizeMultiValues(composers),
      lyricists: SongMetadata.normalizeMultiValues(lyricists),
    );
  }

  static Set<MetadataField> defaultSelectedFields({
    required SongMetadata existing,
    required SongMetadata proposed,
  }) {
    final selected = <MetadataField>{};
    for (final field in MetadataField.values) {
      if (!existing.hasValue(field) && proposed.hasValue(field)) {
        selected.add(field);
      }
    }
    return selected;
  }

  static List<String> previewDirectives({
    required SongMetadata proposed,
    required Set<MetadataField> selectedFields,
  }) {
    final directives = <String>[];
    for (final field in MetadataField.values) {
      if (!selectedFields.contains(field)) continue;
      for (final value in proposed.valuesFor(field)) {
        directives.add('{${field.directiveName}: $value}');
      }
    }
    return List<String>.unmodifiable(directives);
  }

  static String apply({
    required String chordProText,
    required SongMetadata proposed,
    required Set<MetadataField> selectedFields,
  }) {
    if (selectedFields.isEmpty) return chordProText;

    final hasBom = chordProText.startsWith(_utf8Bom);
    final bodyText = hasBom ? chordProText.substring(1) : chordProText;

    final document = ChordProDocument(bodyText);
    final lineEnding = document.lineEnding;
    final hasTrailingNewline =
        bodyText.endsWith('\r\n') ||
        bodyText.endsWith('\n') ||
        bodyText.endsWith('\r');

    final lines = bodyText.isEmpty
        ? <String>[]
        : List<String>.from(document.lines);
    if (hasTrailingNewline && lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }

    final toInsert = <String>[];

    for (final field in MetadataField.values) {
      if (!selectedFields.contains(field)) continue;
      final values = proposed.valuesFor(field);
      final newLines = values
          .map((value) => '{${field.directiveName}: $value}')
          .toList(growable: false);

      final matchingIndices = <int>[];
      for (var i = 0; i < lines.length; i++) {
        final parsed = _parseMetadataDirectiveLine(lines[i]);
        if (parsed != null && parsed.field == field) {
          matchingIndices.add(i);
        }
      }

      if (matchingIndices.isNotEmpty) {
        final firstIndex = matchingIndices.first;
        for (final index in matchingIndices.reversed) {
          lines.removeAt(index);
        }
        if (newLines.isNotEmpty) {
          lines.insertAll(firstIndex, newLines);
        }
      } else if (newLines.isNotEmpty) {
        toInsert.addAll(newLines);
      }
    }

    if (toInsert.isNotEmpty) {
      final insertIndex = _headerInsertIndex(lines);
      lines.insertAll(insertIndex, toInsert);
    }

    if (lines.isEmpty) return hasBom ? _utf8Bom : '';
    final joined = lines.join(lineEnding);
    final result = hasTrailingNewline ? '$joined$lineEnding' : joined;
    return hasBom ? '$_utf8Bom$result' : result;
  }

  static String _stripBom(String value) =>
      value.startsWith(_utf8Bom) ? value.substring(1) : value;

  static int _headerInsertIndex(List<String> lines) {
    var index = 0;
    while (index < lines.length) {
      final line = lines[index];
      final trimmed = line.trim();
      if (trimmed.startsWith('#')) {
        index++;
        continue;
      }
      final match = _directivePattern.firstMatch(line);
      if (match != null) {
        final name = match.group(1)!.toLowerCase();
        if (_isHeaderDirective(name)) {
          index++;
          continue;
        }
      }
      break;
    }
    return index;
  }

  static bool _isHeaderDirective(String name) {
    return const <String>{
      'title',
      't',
      'subtitle',
      'st',
      'artist',
      'album',
      'year',
      'composer',
      'lyricist',
      'arranger',
      'key',
      'capo',
      'tempo',
      'time',
      'duration',
      'meta',
    }.contains(name);
  }

  static ({MetadataField field, String value})? _parseMetadataDirectiveLine(
    String line,
  ) {
    final cleanedLine = _stripBom(line);
    final match = _directivePattern.firstMatch(cleanedLine);
    if (match == null) return null;
    final rawName = match.group(1)!.toLowerCase();
    final rawValue = match.group(2)?.trim() ?? '';

    if (rawName == 'meta') {
      final metaMatch = _metaValuePattern.firstMatch(rawValue);
      if (metaMatch == null) return null;
      final metaKey = metaMatch.group(1)!.toLowerCase();
      final field = _nameToField[metaKey];
      if (field == null) return null;
      return (field: field, value: metaMatch.group(2)!.trim());
    }

    final field = _nameToField[rawName];
    if (field == null) return null;
    return (field: field, value: rawValue);
  }
}
