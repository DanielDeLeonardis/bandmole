import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/data_transfer/domain/archive_migrator.dart';
import 'package:bandmole/src/features/data_transfer/domain/archive_path_validator.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_discovery/data/github_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';

class BandMoleArchiveCodec {
  BandMoleArchiveCodec({
    ArchiveMigrator? migrator,
    this.maxEntryCount = defaultMaxEntryCount,
    this.maxUncompressedBytes = defaultMaxUncompressedBytes,
  }) : _migrator = migrator ?? ArchiveMigrator();

  static const int defaultMaxEntryCount = 2000;
  static const int defaultMaxUncompressedBytes = 100 * 1024 * 1024; // 100 MiB

  static const String manifestPath = 'manifest.json';
  static const String gigsPath = 'data/gigs.json';
  static const String favoritesPath = 'data/favorites.json';
  static const String customTuningsPath = 'data/custom_tunings.json';
  static const String customLicksPath = 'data/custom_licks.json';
  static const String customDirectivesPath = 'data/custom_directives.json';
  static const String discoverySourcesPath = 'data/discovery_sources.json';
  static const String editorChordsPath = 'data/editor_chords.json';
  static const String settingsPath = 'data/settings.json';
  static const String songsPrefix = 'songs/';

  final ArchiveMigrator _migrator;
  final int maxEntryCount;
  final int maxUncompressedBytes;

  Uint8List encode(DataTransferBundle bundle) {
    final archive = Archive();
    final includedTypes = <DataTransferCategory>[];

    if (bundle.gigs.isNotEmpty) {
      includedTypes.add(DataTransferCategory.gigs);
      _addJsonFile(
        archive,
        gigsPath,
        bundle.gigs.map((gig) => gig.toJson()).toList(growable: false),
      );
    }

    if (bundle.favorites.isNotEmpty) {
      includedTypes.add(DataTransferCategory.favorites);
      _addJsonFile(
        archive,
        favoritesPath,
        bundle.favorites.map((chart) => chart.toJson()).toList(growable: false),
      );
    }

    if (bundle.customTunings.isNotEmpty) {
      includedTypes.add(DataTransferCategory.customTunings);
      _addJsonFile(
        archive,
        customTuningsPath,
        bundle.customTunings
            .map((tuning) => tuning.toJson())
            .toList(growable: false),
      );
    }

    if (bundle.customLicks.isNotEmpty) {
      includedTypes.add(DataTransferCategory.customLicks);
      _addJsonFile(
        archive,
        customLicksPath,
        bundle.customLicks
            .map((lick) => lick.toJson())
            .toList(growable: false),
      );
    }

    if (bundle.customDirectives.isNotEmpty) {
      includedTypes.add(DataTransferCategory.customDirectives);
      _addJsonFile(archive, customDirectivesPath, bundle.customDirectives);
    }

    if (bundle.customDiscoverySources.isNotEmpty) {
      includedTypes.add(DataTransferCategory.customDiscoverySources);
      _addJsonFile(
        archive,
        discoverySourcesPath,
        bundle.customDiscoverySources
            .map((source) => source.toJson())
            .toList(growable: false),
      );
    }

    if (bundle.settings.isNotEmpty || bundle.customEditorChords.isNotEmpty) {
      includedTypes.add(DataTransferCategory.settings);
      if (bundle.settings.isNotEmpty) {
        _addJsonFile(archive, settingsPath, bundle.settings);
      }
      if (bundle.customEditorChords.isNotEmpty) {
        _addJsonFile(archive, editorChordsPath, bundle.customEditorChords);
      }
    }

    if (bundle.songs.isNotEmpty) {
      includedTypes.add(DataTransferCategory.songs);
      for (final song in bundle.songs) {
        final safePath = ArchivePathValidator.validateSongRelativePath(
          song.relativePath,
        );
        archive.addFile(
          ArchiveFile('$songsPrefix$safePath', song.bytes.length, song.bytes),
        );
      }
    }

    final manifest = DataTransferManifest(
      format: bundle.manifest.format,
      schemaVersion: bundle.manifest.schemaVersion,
      createdAt: bundle.manifest.createdAt,
      appVersion: bundle.manifest.appVersion,
      entityTypes: includedTypes,
    );
    _addJsonFile(archive, manifestPath, manifest.toJson());

    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  DataTransferBundle decode(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.corruptedZip,
        'Archive file is empty.',
      );
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } catch (error) {
      throw ArchiveValidationException(
        ArchiveValidationErrorCode.corruptedZip,
        'Invalid or corrupted ZIP archive: $error',
      );
    }

    final filesByName = <String, ArchiveFile>{};
    var fileCount = 0;
    var totalUncompressedBytes = 0;
    for (final file in archive.files) {
      if (!file.isFile) continue;
      fileCount++;
      if (fileCount > maxEntryCount) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.corruptedZip,
          'Archive exceeds the maximum allowed file count ($maxEntryCount).',
        );
      }
      final declaredSize = file.size;
      if (declaredSize < 0 ||
          totalUncompressedBytes + declaredSize > maxUncompressedBytes) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.corruptedZip,
          'Archive exceeds the maximum allowed uncompressed size ($maxUncompressedBytes bytes).',
        );
      }
      totalUncompressedBytes += declaredSize;
      final normalizedName = file.name.replaceAll('\\', '/');
      filesByName[normalizedName] = file;
    }

    final manifestFile = filesByName[manifestPath];
    if (manifestFile == null) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.missingManifest,
        'Archive is missing manifest.json.',
      );
    }

    final rawManifestMap = _decodeJsonMap(manifestFile, manifestPath);
    final rawVersion = rawManifestMap['schemaVersion'];
    if (rawVersion is! int) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.unsupportedSchemaVersion,
        'Archive manifest is missing a valid integer schemaVersion.',
      );
    }

    final migratedRoot = _migrator.migrateToCurrent(
      schemaVersion: rawVersion,
      payload: <String, Object?>{
        'schemaVersion': rawVersion,
        'manifest': rawManifestMap,
        if (filesByName.containsKey(gigsPath))
          'gigs': _decodeJsonObject(filesByName[gigsPath]!, gigsPath),
        if (filesByName.containsKey(favoritesPath))
          'favorites': _decodeJsonObject(
            filesByName[favoritesPath]!,
            favoritesPath,
          ),
        if (filesByName.containsKey(customTuningsPath))
          'customTunings': _decodeJsonObject(
            filesByName[customTuningsPath]!,
            customTuningsPath,
          ),
        if (filesByName.containsKey(customLicksPath))
          'customLicks': _decodeJsonObject(
            filesByName[customLicksPath]!,
            customLicksPath,
          ),
        if (filesByName.containsKey(customDirectivesPath))
          'customDirectives': _decodeJsonObject(
            filesByName[customDirectivesPath]!,
            customDirectivesPath,
          ),
        if (filesByName.containsKey(discoverySourcesPath))
          'customDiscoverySources': _decodeJsonObject(
            filesByName[discoverySourcesPath]!,
            discoverySourcesPath,
          ),
        if (filesByName.containsKey(editorChordsPath))
          'editorChords': _decodeJsonObject(
            filesByName[editorChordsPath]!,
            editorChordsPath,
          ),
        if (filesByName.containsKey(settingsPath))
          'settings': _decodeJsonObject(
            filesByName[settingsPath]!,
            settingsPath,
          ),
      },
    );

    final manifestMap =
        (migratedRoot['manifest'] as Map<Object?, Object?>?)
            ?.cast<String, Object?>() ??
        rawManifestMap;
    final manifest = DataTransferManifest.fromJson(<String, Object?>{
      ...manifestMap,
      'schemaVersion': DataTransferManifest.currentSchemaVersion,
    });

    final warnings = <String>[];
    final gigs = _parseGigs(migratedRoot['gigs'], warnings);
    final favorites = _parseFavorites(migratedRoot['favorites']);
    final customTunings = _parseCustomTunings(migratedRoot['customTunings']);
    final customLicks = _parseCustomLicks(migratedRoot['customLicks']);
    final customDirectives = _parseCustomDirectives(
      migratedRoot['customDirectives'],
    );
    final customDiscoverySources = _parseCustomDiscoverySources(
      migratedRoot['customDiscoverySources'],
    );
    final customEditorChords = _parseEditorChords(migratedRoot['editorChords']);
    final settings = _parseSettings(migratedRoot['settings']);

    final songs = <ExportableSongEntry>[];
    final seenSongKeys = <String>{};
    var actualSongBytes = 0;
    for (final entry in filesByName.entries) {
      if (!entry.key.startsWith(songsPrefix)) continue;
      final relativePart = entry.key.substring(songsPrefix.length);
      final safeRelative = ArchivePathValidator.validateSongRelativePath(
        relativePart,
      );
      if (!seenSongKeys.add(safeRelative.toLowerCase())) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.unsafePath,
          'Archive contains conflicting case-insensitive song path "$safeRelative".',
        );
      }
      final fileBytes = Uint8List.fromList(entry.value.content);
      actualSongBytes += fileBytes.length;
      if (actualSongBytes > maxUncompressedBytes) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.corruptedZip,
          'Archive song contents exceed the maximum allowed uncompressed size.',
        );
      }
      songs.add(
        ExportableSongEntry(relativePath: safeRelative, bytes: fileBytes),
      );
    }
    songs.sort((a, b) => a.relativePath.compareTo(b.relativePath));

    _validateDeclaredEntityPayloads(
      manifest: manifest,
      filesByName: filesByName,
      songs: songs,
    );

    // Surface non-fatal warnings if gigs reference songs absent from the archive
    // or with broken paths, without corrupting gig structures.
    final archivedSongPaths = songs.map((s) => s.relativePath.toLowerCase()).toSet();
    for (final gig in gigs) {
      for (final songSet in gig.sets) {
        for (final gigSong in songSet.songs) {
          final raw = gigSong.relativePath.trim();
          if (raw.isEmpty || gigSong.isBroken) {
            warnings.add(
              'Gig "${gig.title}" contains a broken song link (${raw.isEmpty ? 'empty path' : raw}).',
            );
            continue;
          }
          try {
            final safe = ArchivePathValidator.validateSongRelativePath(raw);
            if (songs.isNotEmpty &&
                !archivedSongPaths.contains(safe.toLowerCase())) {
              warnings.add(
                'Gig "${gig.title}" references "$safe", which is not included in the archive.',
              );
            }
          } on ArchiveValidationException {
            warnings.add(
              'Gig "${gig.title}" references invalid song path "$raw".',
            );
          }
        }
      }
    }

    return DataTransferBundle(
      manifest: manifest,
      gigs: List<Gig>.unmodifiable(gigs),
      favorites: List<ChordChart>.unmodifiable(favorites),
      customTunings: List<InstrumentTuning>.unmodifiable(customTunings),
      customLicks: List<GuitarLick>.unmodifiable(customLicks),
      customDirectives: List<String>.unmodifiable(customDirectives),
      customDiscoverySources: List<CustomDiscoverySourceConfig>.unmodifiable(
        customDiscoverySources,
      ),
      customEditorChords: List<String>.unmodifiable(customEditorChords),
      settings: Map<String, String>.unmodifiable(settings),
      songs: List<ExportableSongEntry>.unmodifiable(songs),
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  void _validateDeclaredEntityPayloads({
    required DataTransferManifest manifest,
    required Map<String, ArchiveFile> filesByName,
    required List<ExportableSongEntry> songs,
  }) {
    for (final entity in manifest.entityTypes) {
      switch (entity) {
        case DataTransferCategory.gigs:
          if (!filesByName.containsKey(gigsPath)) {
            throw const ArchiveValidationException(
              ArchiveValidationErrorCode.invalidJsonSchema,
              'Archive manifest declares gigs, but data/gigs.json is missing.',
            );
          }
        case DataTransferCategory.favorites:
          if (!filesByName.containsKey(favoritesPath)) {
            throw const ArchiveValidationException(
              ArchiveValidationErrorCode.invalidJsonSchema,
              'Archive manifest declares favorites, but data/favorites.json is missing.',
            );
          }
        case DataTransferCategory.customTunings:
          if (!filesByName.containsKey(customTuningsPath)) {
            throw const ArchiveValidationException(
              ArchiveValidationErrorCode.invalidJsonSchema,
              'Archive manifest declares customTunings, but data/custom_tunings.json is missing.',
            );
          }
        case DataTransferCategory.customLicks:
          if (!filesByName.containsKey(customLicksPath)) {
            throw const ArchiveValidationException(
              ArchiveValidationErrorCode.invalidJsonSchema,
              'Archive manifest declares customLicks, but data/custom_licks.json is missing.',
            );
          }
        case DataTransferCategory.customDirectives:
          if (!filesByName.containsKey(customDirectivesPath)) {
            throw const ArchiveValidationException(
              ArchiveValidationErrorCode.invalidJsonSchema,
              'Archive manifest declares customDirectives, but data/custom_directives.json is missing.',
            );
          }
        case DataTransferCategory.customDiscoverySources:
          if (!filesByName.containsKey(discoverySourcesPath)) {
            throw const ArchiveValidationException(
              ArchiveValidationErrorCode.invalidJsonSchema,
              'Archive manifest declares customDiscoverySources, but data/discovery_sources.json is missing.',
            );
          }
        case DataTransferCategory.settings:
          if (!filesByName.containsKey(settingsPath) &&
              !filesByName.containsKey(editorChordsPath)) {
            throw const ArchiveValidationException(
              ArchiveValidationErrorCode.invalidJsonSchema,
              'Archive manifest declares settings, but data/settings.json is missing.',
            );
          }
        case DataTransferCategory.songs:
          if (songs.isEmpty) {
            throw const ArchiveValidationException(
              ArchiveValidationErrorCode.invalidJsonSchema,
              'Archive manifest declares songs, but no song files were found under songs/.',
            );
          }
      }
    }
  }

  void _addJsonFile(Archive archive, String path, Object payload) {
    final encoded = utf8.encode(
      const JsonEncoder.withIndent('  ').convert(payload),
    );
    archive.addFile(ArchiveFile(path, encoded.length, encoded));
  }

  Object? _decodeJsonObject(ArchiveFile file, String path) {
    try {
      final rawBytes = file.content as List<int>;
      return jsonDecode(utf8.decode(rawBytes));
    } catch (error) {
      throw ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'Invalid JSON in "$path": $error',
      );
    }
  }

  Map<String, Object?> _decodeJsonMap(ArchiveFile file, String path) {
    final decoded = _decodeJsonObject(file, path);
    if (decoded is! Map<Object?, Object?>) {
      throw ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'Expected a JSON object in "$path".',
      );
    }
    return decoded.cast<String, Object?>();
  }

  List<Gig> _parseGigs(Object? raw, List<String> warnings) {
    if (raw == null) return const <Gig>[];
    if (raw is! List<Object?>) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'data/gigs.json must be a JSON array.',
      );
    }
    final gigs = <Gig>[];
    for (final entry in raw) {
      if (entry is! Map<Object?, Object?>) {
        throw const ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Every gig entry must be a JSON object.',
        );
      }
      try {
        gigs.add(Gig.fromJson(entry.cast<String, dynamic>()));
      } catch (error) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Invalid gig record: $error',
        );
      }
    }
    return gigs;
  }

  List<ChordChart> _parseFavorites(Object? raw) {
    if (raw == null) return const <ChordChart>[];
    if (raw is! List<Object?>) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'data/favorites.json must be a JSON array.',
      );
    }
    final charts = <ChordChart>[];
    for (final entry in raw) {
      if (entry is! Map<Object?, Object?>) {
        throw const ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Every favorite chord chart must be a JSON object.',
        );
      }
      try {
        charts.add(ChordChart.fromJson(entry.cast<String, Object?>()));
      } catch (error) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Invalid favorite chord chart record: $error',
        );
      }
    }
    return charts;
  }

  List<InstrumentTuning> _parseCustomTunings(Object? raw) {
    if (raw == null) return const <InstrumentTuning>[];
    if (raw is! List<Object?>) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'data/custom_tunings.json must be a JSON array.',
      );
    }
    final tunings = <InstrumentTuning>[];
    final seenIds = <String>{};
    for (final entry in raw) {
      if (entry is! Map<Object?, Object?>) {
        throw const ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Every custom tuning entry must be a JSON object.',
        );
      }
      try {
        final parsed = InstrumentTuning.fromJson(
          entry.cast<String, Object?>(),
        ).copyWith(isCustom: true, isDefault: false);
        final parsedInstrument = ChordInstrument.tryFromId(parsed.instrumentId);
        final validMidi = parsed.openStringMidi.every(
          (midi) => midi >= 12 && midi <= 108,
        );
        if (parsed.id.trim().isEmpty ||
            parsed.name.trim().isEmpty ||
            parsedInstrument == null ||
            parsedInstrument.isKeyboard ||
            parsed.openStringMidi.length < 4 ||
            parsed.openStringMidi.length > 7 ||
            parsed.openStringMidi.length != parsed.openStringNames.length ||
            !validMidi) {
          throw const FormatException('Invalid custom tuning fields.');
        }
        if (seenIds.add(parsed.id)) {
          tunings.add(parsed);
        }
      } catch (error) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Invalid custom tuning record: $error',
        );
      }
    }
    return tunings;
  }

  List<GuitarLick> _parseCustomLicks(Object? raw) {
    if (raw == null) return const <GuitarLick>[];
    if (raw is! List<Object?>) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'data/custom_licks.json must be a JSON array.',
      );
    }
    final licks = <GuitarLick>[];
    final seenIds = <String>{};
    for (final entry in raw) {
      if (entry is! Map<Object?, Object?>) {
        throw const ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Every custom lick entry must be a JSON object.',
        );
      }
      try {
        final rawMap = entry.cast<String, Object?>();
        final rawEvents = rawMap['events'];
        if (rawEvents is! List<Object?> ||
            rawEvents.isEmpty ||
            rawEvents.length > 256) {
          throw const FormatException('Custom lick events out of bounds.');
        }
        for (final rawEvent in rawEvents) {
          if (rawEvent is! Map<Object?, Object?>) {
            throw const FormatException('Custom lick event must be an object.');
          }
          final step = rawEvent['step'];
          final stringIdx = rawEvent['string'];
          final fret = rawEvent['fret'];
          final tech = rawEvent['tech'];
          if (step is! num ||
              step.toInt() < 0 ||
              step.toInt() > 255 ||
              stringIdx is! num ||
              stringIdx.toInt() < 0 ||
              stringIdx.toInt() > 5 ||
              fret is! num ||
              fret.toInt() < 0 ||
              fret.toInt() > 24 ||
              (tech != null &&
                  (tech is! String || !LickTabEvent.isValidTechnique(tech)))) {
            throw const FormatException('Invalid custom lick TAB event.');
          }
        }
        final parsed = GuitarLick.fromJson(rawMap).copyWith(isCustom: true);
        if (parsed.id.trim().isEmpty ||
            parsed.title.trim().isEmpty ||
            parsed.events.isEmpty ||
            parsed.tempoBpm < 30 ||
            parsed.tempoBpm > 300) {
          throw const FormatException('Invalid custom lick fields.');
        }
        if (seenIds.add(parsed.id)) {
          licks.add(parsed);
        }
      } catch (error) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Invalid custom lick record: $error',
        );
      }
    }
    return licks;
  }

  List<CustomDiscoverySourceConfig> _parseCustomDiscoverySources(Object? raw) {
    if (raw == null) return const <CustomDiscoverySourceConfig>[];
    if (raw is! List<Object?>) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'data/discovery_sources.json must be a JSON array.',
      );
    }
    final sources = <CustomDiscoverySourceConfig>[];
    final seenIds = <String>{};
    for (final entry in raw) {
      if (entry is! Map<Object?, Object?>) {
        throw const ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Every custom discovery source entry must be a JSON object.',
        );
      }
      final rawMap = entry.cast<String, Object?>();
      final rawKind = rawMap['kind'];
      if (rawKind is! String ||
          (rawKind != CustomSourceKind.jsonCatalog.id &&
              rawKind != CustomSourceKind.githubRepo.id)) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Invalid custom discovery source kind "$rawKind".',
        );
      }
      final parsed = CustomDiscoverySourceConfig.fromJson(rawMap);
      final validUrl = switch (parsed.kind) {
        CustomSourceKind.jsonCatalog => () {
          final uri = Uri.tryParse(parsed.url.trim());
          return uri != null &&
              (uri.scheme == 'http' || uri.scheme == 'https') &&
              uri.host.trim().isNotEmpty;
        }(),
        CustomSourceKind.githubRepo =>
          GitHubRepoSpec.tryParse(parsed.url) != null,
      };
      if (parsed.id.trim().isEmpty ||
          parsed.name.trim().isEmpty ||
          !validUrl) {
        throw const ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Invalid custom discovery source fields or URL.',
        );
      }
      if (seenIds.add(parsed.id)) {
        sources.add(parsed);
      }
    }
    return sources;
  }

  List<String> _parseCustomDirectives(Object? raw) {
    if (raw == null) return const <String>[];
    if (raw is! List<Object?>) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'data/custom_directives.json must be a JSON array.',
      );
    }
    final result = <String>[];
    final seen = <String>{};
    for (final entry in raw) {
      if (entry is! String) {
        throw const ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Custom directive entries must be strings.',
        );
      }
      final normalized = ChordProDocument.normalizeDirectiveName(entry);
      if (!ChordProDocument.isValidCustomDirectiveName(normalized)) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Invalid custom directive name "$entry".',
        );
      }
      if (seen.add(normalized)) {
        result.add(normalized);
      }
    }
    return result;
  }

  List<String> _parseEditorChords(Object? raw) {
    if (raw == null) return const <String>[];
    if (raw is! List<Object?>) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'data/editor_chords.json must be a JSON array.',
      );
    }
    final result = <String>[];
    final seen = <String>{};
    for (final entry in raw) {
      if (entry is! String) {
        throw const ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Editor chord entries must be strings.',
        );
      }
      final trimmed = entry.trim();
      if (trimmed.isEmpty) continue;
      if (seen.add(trimmed)) {
        result.add(trimmed);
      }
    }
    return result;
  }

  Map<String, String> _parseSettings(Object? raw) {
    if (raw == null) return const <String, String>{};
    if (raw is! Map<Object?, Object?>) {
      throw const ArchiveValidationException(
        ArchiveValidationErrorCode.invalidJsonSchema,
        'data/settings.json must be a JSON object.',
      );
    }
    final map = <String, String>{};
    for (final entry in raw.entries) {
      if (entry.key is! String || entry.value is! String) {
        throw const ArchiveValidationException(
          ArchiveValidationErrorCode.invalidJsonSchema,
          'Settings entries must map string keys to string values.',
        );
      }
      map[entry.key! as String] = entry.value! as String;
    }
    return map;
  }
}
