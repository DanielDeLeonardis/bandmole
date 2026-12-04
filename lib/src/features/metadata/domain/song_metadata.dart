import 'package:flutter/foundation.dart';

enum MetadataField {
  title('title'),
  artist('artist'),
  album('album'),
  year('year'),
  duration('duration'),
  composer('composer'),
  lyricist('lyricist');

  const MetadataField(this.directiveName);

  final String directiveName;

  bool get isMultiValue =>
      this == MetadataField.composer || this == MetadataField.lyricist;
}

@immutable
class SongMetadata {
  const SongMetadata({
    this.title,
    this.artist,
    this.album,
    this.year,
    this.duration,
    this.composers = const <String>[],
    this.lyricists = const <String>[],
  });

  final String? title;
  final String? artist;
  final String? album;
  final String? year;
  final String? duration;
  final List<String> composers;
  final List<String> lyricists;

  bool get isEmpty =>
      _isBlank(title) &&
      _isBlank(artist) &&
      _isBlank(album) &&
      _isBlank(year) &&
      _isBlank(duration) &&
      composers.every(_isBlank) &&
      lyricists.every(_isBlank);

  bool hasValue(MetadataField field) => valuesFor(field).isNotEmpty;

  List<String> valuesFor(MetadataField field) {
    switch (field) {
      case MetadataField.title:
        return _singleValueList(title);
      case MetadataField.artist:
        return _singleValueList(artist);
      case MetadataField.album:
        return _singleValueList(album);
      case MetadataField.year:
        return _singleValueList(year);
      case MetadataField.duration:
        return _singleValueList(duration);
      case MetadataField.composer:
        return normalizeMultiValues(composers);
      case MetadataField.lyricist:
        return normalizeMultiValues(lyricists);
    }
  }

  String displayValue(MetadataField field) => valuesFor(field).join(', ');

  SongMetadata copyWith({
    String? title,
    bool clearTitle = false,
    String? artist,
    bool clearArtist = false,
    String? album,
    bool clearAlbum = false,
    String? year,
    bool clearYear = false,
    String? duration,
    bool clearDuration = false,
    List<String>? composers,
    List<String>? lyricists,
  }) {
    return SongMetadata(
      title: clearTitle ? null : _cleanSingle(title ?? this.title),
      artist: clearArtist ? null : _cleanSingle(artist ?? this.artist),
      album: clearAlbum ? null : _cleanSingle(album ?? this.album),
      year: clearYear ? null : _cleanSingle(year ?? this.year),
      duration: clearDuration ? null : _cleanSingle(duration ?? this.duration),
      composers: normalizeMultiValues(composers ?? this.composers),
      lyricists: normalizeMultiValues(lyricists ?? this.lyricists),
    );
  }

  SongMetadata withFieldValues(MetadataField field, List<String> values) {
    final cleaned = normalizeMultiValues(values);
    final first = cleaned.isEmpty ? null : cleaned.first;
    switch (field) {
      case MetadataField.title:
        return copyWith(title: first, clearTitle: first == null);
      case MetadataField.artist:
        return copyWith(artist: first, clearArtist: first == null);
      case MetadataField.album:
        return copyWith(album: first, clearAlbum: first == null);
      case MetadataField.year:
        return copyWith(year: first, clearYear: first == null);
      case MetadataField.duration:
        return copyWith(duration: first, clearDuration: first == null);
      case MetadataField.composer:
        return copyWith(composers: cleaned);
      case MetadataField.lyricist:
        return copyWith(lyricists: cleaned);
    }
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'title': _cleanSingle(title),
    'artist': _cleanSingle(artist),
    'album': _cleanSingle(album),
    'year': _cleanSingle(year),
    'duration': _cleanSingle(duration),
    'composers': normalizeMultiValues(composers),
    'lyricists': normalizeMultiValues(lyricists),
  };

  factory SongMetadata.fromJson(Map<String, Object?> json) {
    return SongMetadata(
      title: _cleanSingle(json['title'] as String?),
      artist: _cleanSingle(json['artist'] as String?),
      album: _cleanSingle(json['album'] as String?),
      year: _cleanSingle(json['year'] as String?),
      duration: _cleanSingle(json['duration'] as String?),
      composers: normalizeMultiValues(
        (json['composers'] as List<Object?>? ?? const <Object?>[])
            .whereType<String>(),
      ),
      lyricists: normalizeMultiValues(
        (json['lyricists'] as List<Object?>? ?? const <Object?>[])
            .whereType<String>(),
      ),
    );
  }

  static String? formatDurationMs(int? milliseconds) {
    if (milliseconds == null || milliseconds <= 0) return null;
    final totalSeconds = (milliseconds / 1000).round();
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final secPadded = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final minPadded = minutes.toString().padLeft(2, '0');
      return '$hours:$minPadded:$secPadded';
    }
    return '$minutes:$secPadded';
  }

  static List<String> parseMultiValueInput(String raw) {
    if (raw.trim().isEmpty) return const <String>[];
    return normalizeMultiValues(raw.split(RegExp(r'[\r\n,;]+')));
  }

  static List<String> normalizeMultiValues(Iterable<String> rawValues) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in rawValues) {
      final cleaned = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (cleaned.isEmpty) continue;
      if (seen.add(cleaned.toLowerCase())) {
        result.add(cleaned);
      }
    }
    return List<String>.unmodifiable(result);
  }

  static bool _isBlank(String? value) => value == null || value.trim().isEmpty;

  static String? _cleanSingle(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static List<String> _singleValueList(String? value) {
    final cleaned = _cleanSingle(value);
    return cleaned == null ? const <String>[] : <String>[cleaned];
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is SongMetadata &&
            _cleanSingle(title) == _cleanSingle(other.title) &&
            _cleanSingle(artist) == _cleanSingle(other.artist) &&
            _cleanSingle(album) == _cleanSingle(other.album) &&
            _cleanSingle(year) == _cleanSingle(other.year) &&
            _cleanSingle(duration) == _cleanSingle(other.duration) &&
            listEquals(
              normalizeMultiValues(composers),
              normalizeMultiValues(other.composers),
            ) &&
            listEquals(
              normalizeMultiValues(lyricists),
              normalizeMultiValues(other.lyricists),
            );
  }

  @override
  int get hashCode => Object.hash(
    _cleanSingle(title),
    _cleanSingle(artist),
    _cleanSingle(album),
    _cleanSingle(year),
    _cleanSingle(duration),
    Object.hashAll(normalizeMultiValues(composers)),
    Object.hashAll(normalizeMultiValues(lyricists)),
  );
}
