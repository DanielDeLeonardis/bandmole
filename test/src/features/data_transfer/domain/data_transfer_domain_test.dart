import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:bandmole/src/features/data_transfer/domain/archive_migrator.dart';
import 'package:bandmole/src/features/data_transfer/domain/archive_path_validator.dart';
import 'package:bandmole/src/features/data_transfer/domain/bandmole_archive_codec.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/song_charts/domain/built_in_chord_library.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ArchivePathValidator', () {
    test('accepts valid relative song paths and rejects traversal/absolute/unsupported paths', () {
      expect(
        ArchivePathValidator.validateSongRelativePath('rock\\classic/song.chopro'),
        'rock/classic/song.chopro',
      );
      expect(
        ArchivePathValidator.isContainedWithinRoot(
          rootDirectory: '/songs',
          relativePath: 'acoustic/ballad.txt',
        ),
        isTrue,
      );
      expect(
        ArchivePathValidator.isContainedWithinRoot(
          rootDirectory: '',
          relativePath: 'song.chopro',
        ),
        isFalse,
      );

      for (final bad in const <String>[
        '',
        '/etc/passwd.chopro',
        'C:/songs/test.chopro',
        '../outside.chopro',
        'sub/./song.chopro',
        'sub/../../song.chopro',
        'dir/file:alt.chopro',
        'folder/script.exe',
        'bad\x00name.chopro',
      ]) {
        expect(
          () => ArchivePathValidator.validateSongRelativePath(bad),
          throwsA(
            isA<ArchiveValidationException>().having(
              (e) => e.code,
              'code',
              ArchiveValidationErrorCode.unsafePath,
            ),
          ),
          reason: 'Expected "$bad" to be rejected',
        );
      }
    });
  });

  group('ArchiveMigrator', () {
    test('migrates v1 and v2 to current v3 automatically and rejects unsupported or cyclic versions', () {
      final defaultMigrator = ArchiveMigrator();
      final fromV1 = defaultMigrator.migrateToCurrent(
        schemaVersion: 1,
        payload: const <String, Object?>{'schemaVersion': 1},
      );
      expect(fromV1['schemaVersion'], DataTransferManifest.currentSchemaVersion);
      expect(fromV1['editorChords'], isEmpty);
      expect(fromV1['customTunings'], isEmpty);

      final fromV2 = defaultMigrator.migrateToCurrent(
        schemaVersion: 2,
        payload: const <String, Object?>{'schemaVersion': 2},
      );
      expect(fromV2['schemaVersion'], DataTransferManifest.currentSchemaVersion);
      expect(fromV2['customTunings'], isEmpty);

      final customMigrator = ArchiveMigrator(
        migrations: <int, ArchiveSchemaMigration>{
          9: (payload) => <String, Object?>{
            ...payload,
            'schemaVersion': DataTransferManifest.currentSchemaVersion,
            'migrated': true,
          },
        },
      );

      final current = customMigrator.migrateToCurrent(
        schemaVersion: DataTransferManifest.currentSchemaVersion,
        payload: <String, Object?>{
          'schemaVersion': DataTransferManifest.currentSchemaVersion,
        },
      );
      expect(
        current['schemaVersion'],
        DataTransferManifest.currentSchemaVersion,
      );

      final fromV9 = customMigrator.migrateToCurrent(
        schemaVersion: 9,
        payload: const <String, Object?>{'schemaVersion': 9},
      );
      expect(
        fromV9['schemaVersion'],
        DataTransferManifest.currentSchemaVersion,
      );
      expect(fromV9['migrated'], isTrue);

      expect(
        () => customMigrator.migrateToCurrent(
          schemaVersion: 99,
          payload: const <String, Object?>{'schemaVersion': 99},
        ),
        throwsA(
          isA<ArchiveValidationException>().having(
            (e) => e.code,
            'code',
            ArchiveValidationErrorCode.unsupportedSchemaVersion,
          ),
        ),
      );
      expect(
        () => customMigrator.migrateToCurrent(
          schemaVersion: 0,
          payload: const <String, Object?>{'schemaVersion': 0},
        ),
        throwsA(isA<ArchiveValidationException>()),
      );

      final cyclic = ArchiveMigrator(
        migrations: <int, ArchiveSchemaMigration>{
          9: (payload) => <String, Object?>{...payload, 'schemaVersion': 9},
        },
      );
      expect(
        () => cyclic.migrateToCurrent(
          schemaVersion: 9,
          payload: const <String, Object?>{'schemaVersion': 9},
        ),
        throwsA(isA<ArchiveValidationException>()),
      );
    });
  });

  group('BandMoleArchiveCodec & DataTransferSelection', () {
    final sampleChart = const BuiltInChordLibrary()
        .lookup(ParsedChord.tryParse('G')!, ChordInstrument.guitar)
        .first;

    test('round-trips complete ZIP archive, preserves selection states, and surfaces gig warnings', () {
      final gig = Gig(
        id: 'g1',
        title: 'Friday Night',
        sets: [
          SongSet(
            id: 's1',
            title: 'Set 1',
            songs: const [
              GigSong(id: 'gs1', relativePath: 'rock/opening.chopro'),
              GigSong(id: 'gs2', relativePath: 'missing/absent.chopro'),
              GigSong(
                id: 'gs3',
                relativePath: 'broken.chopro',
                isBroken: true,
              ),
            ],
          ),
        ],
      );

      final bundle = DataTransferBundle(
        manifest: DataTransferManifest(
          createdAt: DateTime.utc(2026, 12, 4, 10, 0),
          entityTypes: DataTransferCategory.values,
        ),
        gigs: [gig],
        favorites: [sampleChart],
        customDirectives: const ['x_stage_cue'],
        settings: const {'themeData': 'greenDark'},
        songs: [
          ExportableSongEntry(
            relativePath: 'rock/opening.chopro',
            bytes: Uint8List.fromList(utf8.encode('{title: Opening}\n[G]Hello')),
          ),
        ],
      );

      final allSelected = bundle.selectAll();
      expect(allSelected.totalSelectedCount, 5);
      expect(
        allSelected.triStateForCategory(DataTransferCategory.gigs, bundle),
        isTrue,
      );
      final noneGigs = allSelected.toggleCategory(
        DataTransferCategory.gigs,
        bundle,
        false,
      );
      expect(
        noneGigs.triStateForCategory(DataTransferCategory.gigs, bundle),
        isFalse,
      );

      final codec = BandMoleArchiveCodec();
      final bytes = codec.encode(bundle);
      final decoded = codec.decode(bytes);

      expect(
        decoded.manifest.schemaVersion,
        DataTransferManifest.currentSchemaVersion,
      );
      expect(decoded.gigs.single.title, 'Friday Night');
      expect(decoded.favorites.single.id, sampleChart.id);
      expect(decoded.customDirectives, ['x_stage_cue']);
      expect(decoded.settings['themeData'], 'greenDark');
      expect(decoded.songs.single.relativePath, 'rock/opening.chopro');
      // Missing & broken song references produce warnings without corrupting gig structure.
      expect(decoded.gigs.single.sets.single.songs.length, 3);
      expect(decoded.warnings.length, 2);
    });

    test('rejects corrupted ZIP, missing manifest, unsupported version, bad JSON, and unsafe song paths', () {
      final codec = BandMoleArchiveCodec();

      expect(
        () => codec.decode(Uint8List(0)),
        throwsA(
          isA<ArchiveValidationException>().having(
            (e) => e.code,
            'code',
            ArchiveValidationErrorCode.corruptedZip,
          ),
        ),
      );
      expect(
        () => codec.decode(Uint8List.fromList(utf8.encode('not a zip'))),
        throwsA(
          isA<ArchiveValidationException>().having(
            (e) => e.code,
            'code',
            ArchiveValidationErrorCode.corruptedZip,
          ),
        ),
      );

      // Missing manifest.json
      final noManifest = Archive()
        ..addFile(ArchiveFile('data/settings.json', 2, utf8.encode('{}')));
      expect(
        () => codec.decode(Uint8List.fromList(ZipEncoder().encode(noManifest))),
        throwsA(
          isA<ArchiveValidationException>().having(
            (e) => e.code,
            'code',
            ArchiveValidationErrorCode.missingManifest,
          ),
        ),
      );

      // Unsupported schema version
      final badVersionBytes = utf8.encode(
        jsonEncode({
          'format': 'bandmole-backup',
          'schemaVersion': 42,
          'createdAt': '2026-12-04T00:00:00Z',
          'entityTypes': <String>[],
        }),
      );
      final badVersion = Archive()
        ..addFile(
          ArchiveFile('manifest.json', badVersionBytes.length, badVersionBytes),
        );
      expect(
        () => codec.decode(Uint8List.fromList(ZipEncoder().encode(badVersion))),
        throwsA(
          isA<ArchiveValidationException>().having(
            (e) => e.code,
            'code',
            ArchiveValidationErrorCode.unsupportedSchemaVersion,
          ),
        ),
      );

      // Unsafe song traversal path inside ZIP
      final traversalManifestBytes = utf8.encode(
        jsonEncode({
          'format': 'bandmole-backup',
          'schemaVersion': 1,
          'createdAt': '2026-12-04T00:00:00Z',
          'entityTypes': ['songs'],
        }),
      );
      final traversalZip = Archive()
        ..addFile(
          ArchiveFile(
            'manifest.json',
            traversalManifestBytes.length,
            traversalManifestBytes,
          ),
        )
        ..addFile(
          ArchiveFile('songs/../escape.chopro', 4, utf8.encode('evil')),
        );
      expect(
        () => codec.decode(Uint8List.fromList(ZipEncoder().encode(traversalZip))),
        throwsA(
          isA<ArchiveValidationException>().having(
            (e) => e.code,
            'code',
            ArchiveValidationErrorCode.unsafePath,
          ),
        ),
      );

      // Invalid JSON schema in gigs.json, favorites.json, custom_directives.json, settings.json
      Uint8List zipWithFiles(Map<String, String> files) {
        final archive = Archive();
        for (final entry in files.entries) {
          final bytes = utf8.encode(entry.value);
          archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
        }
        return Uint8List.fromList(ZipEncoder().encode(archive));
      }

      const validManifest =
          '{"format":"bandmole-backup","schemaVersion":1,"createdAt":"2026-12-04T00:00:00Z","entityTypes":["gigs","favorites","custom_directives","settings"]}';

      final invalidSchemaPayloads = <Map<String, String>>[
        {'manifest.json': '[]'},
        {
          'manifest.json':
              '{"format":"wrong","schemaVersion":1,"createdAt":"2026-12-04T00:00:00Z","entityTypes":[]}',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":1,"createdAt":"not-a-date","entityTypes":[]}',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":1,"createdAt":"2026-12-04T00:00:00Z","entityTypes":"gigs"}',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":1,"createdAt":"2026-12-04T00:00:00Z","entityTypes":["unknown_type"]}',
        },
        {'manifest.json': validManifest, 'data/gigs.json': '{"not":"a list"}'},
        {'manifest.json': validManifest, 'data/gigs.json': '[123]'},
        {'manifest.json': validManifest, 'data/gigs.json': '[{}]'},
        {'manifest.json': validManifest, 'data/favorites.json': '{}'},
        {'manifest.json': validManifest, 'data/favorites.json': '["bad"]'},
        {'manifest.json': validManifest, 'data/favorites.json': '[{}]'},
        {'manifest.json': validManifest, 'data/custom_directives.json': '{}'},
        {'manifest.json': validManifest, 'data/custom_directives.json': '[1]'},
        {
          'manifest.json': validManifest,
          'data/custom_directives.json': '["invalid directive!"]',
        },
        {'manifest.json': validManifest, 'data/settings.json': '[]'},
        {'manifest.json': validManifest, 'data/settings.json': '{"k": 123}'},
      ];

      expect(
        () => codec.decode(
          zipWithFiles({
            'manifest.json':
                '{"format":"bandmole-backup","schemaVersion":"one","createdAt":"2026-12-04T00:00:00Z","entityTypes":[]}',
          }),
        ),
        throwsA(
          isA<ArchiveValidationException>().having(
            (e) => e.code,
            'code',
            ArchiveValidationErrorCode.unsupportedSchemaVersion,
          ),
        ),
      );

      for (final files in invalidSchemaPayloads) {
        expect(
          () => codec.decode(zipWithFiles(files)),
          throwsA(
            isA<ArchiveValidationException>().having(
              (e) => e.code,
              'code',
              ArchiveValidationErrorCode.invalidJsonSchema,
            ),
          ),
        );
      }
    });

    test('DataTransferSelection toggles categories and individual items across all 5 categories', () {
      final bundle = DataTransferBundle(
        manifest: DataTransferManifest(
          createdAt: DateTime.utc(2026, 12, 4),
          entityTypes: DataTransferCategory.values,
        ),
        gigs: [
          Gig(
            id: 'g1',
            title: 'Gig 1',
            sets: [SongSet(id: 's1', title: 'Set 1')],
          ),
        ],
        favorites: [
          const BuiltInChordLibrary()
              .lookup(ParsedChord.tryParse('C')!, ChordInstrument.guitar)
              .first,
        ],
        customTunings: const [
          InstrumentTuning(
            id: 'custom_open_b',
            instrumentId: 'guitar',
            name: 'Open B',
            openStringMidi: <int>[35, 42, 47, 54, 59, 63],
            openStringNames: <String>['B', 'F#', 'B', 'F#', 'B', 'D#'],
            isCustom: true,
          ),
        ],
        customLicks: const [
          GuitarLick(
            id: 'custom_lick_1',
            title: 'Test Lick',
            style: LickStyle.rock,
            difficulty: LickDifficulty.beginner,
            defaultKey: 'Am',
            scaleId: 'minor_pentatonic',
            chordContext: 'Am7',
            description: 'Test lick description',
            tempoBpm: 110,
            isCustom: true,
            events: <LickTabEvent>[
              LickTabEvent(step: 0, stringIndex: 3, fret: 5),
            ],
          ),
        ],
        customDirectives: const ['x_capo'],
        customDiscoverySources: const [
          CustomDiscoverySourceConfig(
            id: 'src_1',
            name: 'Community Book',
            url: 'https://example.org/catalog.json',
            kind: CustomSourceKind.jsonCatalog,
          ),
        ],
        settings: const {'themeData': 'blueDark'},
        songs: [
          ExportableSongEntry(
            relativePath: 'song.chopro',
            bytes: Uint8List.fromList(utf8.encode('{title: Song}')),
          ),
        ],
      );

      var selection = const DataTransferSelection();
      expect(selection.isEmpty, isTrue);
      for (final category in DataTransferCategory.values) {
        expect(selection.triStateForCategory(category, bundle), isFalse);
        selection = selection.toggleCategory(category, bundle, true);
        expect(selection.triStateForCategory(category, bundle), isTrue);
      }
      expect(selection.totalSelectedCount, 8);

      // Toggle off individual items across all 8 categories.
      selection = selection
          .toggleItem(DataTransferCategory.gigs, 'g1', false)
          .toggleItem(
            DataTransferCategory.favorites,
            DataTransferBundle.favoriteKey(bundle.favorites.first),
            false,
          )
          .toggleItem(DataTransferCategory.customTunings, 'custom_open_b', false)
          .toggleItem(DataTransferCategory.customLicks, 'custom_lick_1', false)
          .toggleItem(DataTransferCategory.customDirectives, 'x_capo', false)
          .toggleItem(
            DataTransferCategory.customDiscoverySources,
            'src_1',
            false,
          )
          .toggleItem(DataTransferCategory.settings, 'themeData', false)
          .toggleItem(DataTransferCategory.songs, 'song.chopro', false);
      expect(selection.isEmpty, isTrue);

      // Toggle back on individually.
      selection = selection
          .toggleItem(DataTransferCategory.gigs, 'g1', true)
          .toggleItem(
            DataTransferCategory.favorites,
            DataTransferBundle.favoriteKey(bundle.favorites.first),
            true,
          )
          .toggleItem(DataTransferCategory.customTunings, 'custom_open_b', true)
          .toggleItem(DataTransferCategory.customLicks, 'custom_lick_1', true)
          .toggleItem(DataTransferCategory.customDirectives, 'x_capo', true)
          .toggleItem(
            DataTransferCategory.customDiscoverySources,
            'src_1',
            true,
          )
          .toggleItem(DataTransferCategory.settings, 'themeData', true)
          .toggleItem(DataTransferCategory.songs, 'song.chopro', true);
      expect(selection.totalSelectedCount, 8);

      // Toggle each category off.
      for (final category in DataTransferCategory.values) {
        selection = selection.toggleCategory(category, bundle, false);
        expect(selection.selectedCountForCategory(category), 0);
      }
      expect(selection.isEmpty, isTrue);
      expect(
        ArchivePathValidator.isContainedWithinRoot(
          rootDirectory: '/songs',
          relativePath: 'rock/song.chopro',
        ),
        isTrue,
      );
      expect(
        ArchivePathValidator.isContainedWithinRoot(
          rootDirectory: '/songs',
          relativePath: '../bad.chopro',
        ),
        isFalse,
      );
    });

    test('BandMoleArchiveCodec enforces safety limits, case-insensitive song uniqueness, declared payloads, and editor chords', () {
      Uint8List zipFiles(Map<String, String> files) {
        final archive = Archive();
        for (final entry in files.entries) {
          final bytes = utf8.encode(entry.value);
          archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
        }
        return Uint8List.fromList(ZipEncoder().encode(archive));
      }

      final codec = BandMoleArchiveCodec();
      // Round-trip customEditorChords (schema v2).
      final withChords = DataTransferBundle(
        manifest: DataTransferManifest(
          createdAt: DateTime.utc(2026, 12, 8),
          entityTypes: const [DataTransferCategory.settings],
        ),
        customEditorChords: const ['Cmaj9', 'F#m7b5'],
      );
      final decodedChords = codec.decode(codec.encode(withChords));
      expect(
        decodedChords.manifest.schemaVersion,
        DataTransferManifest.currentSchemaVersion,
      );
      expect(decodedChords.customEditorChords, ['Cmaj9', 'F#m7b5']);
      expect(
        decodedChords.selectAll().settingKeys,
        contains(DataTransferBundle.customEditorChordsSettingKey),
      );

      // Case-insensitive duplicate song path rejected.
      final dupSongsZip = zipFiles({
        'manifest.json':
            '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["songs"]}',
        'songs/Rock/Song.chopro': '{title: A}',
        'songs/rock/song.chopro': '{title: B}',
      });
      expect(
        () => codec.decode(dupSongsZip),
        throwsA(
          isA<ArchiveValidationException>().having(
            (e) => e.code,
            'code',
            ArchiveValidationErrorCode.unsafePath,
          ),
        ),
      );

      // Missing declared payload rejected.
      for (final entity in ['gigs', 'favorites', 'customDirectives', 'settings', 'songs']) {
        final missingPayloadZip = zipFiles({
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["$entity"]}',
        });
        expect(
          () => codec.decode(missingPayloadZip),
          throwsA(
            isA<ArchiveValidationException>().having(
              (e) => e.code,
              'code',
              ArchiveValidationErrorCode.invalidJsonSchema,
            ),
          ),
        );
      }

      // Invalid editor_chords.json schema rejected.
      for (final badChords in ['{}', '[123]']) {
        final badChordsZip = zipFiles({
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["settings"]}',
          'data/editor_chords.json': badChords,
        });
        expect(
          () => codec.decode(badChordsZip),
          throwsA(
            isA<ArchiveValidationException>().having(
              (e) => e.code,
              'code',
              ArchiveValidationErrorCode.invalidJsonSchema,
            ),
          ),
        );
      }

      // Entry-count and uncompressed-byte limits enforced.
      final tightCountCodec = BandMoleArchiveCodec(maxEntryCount: 1);
      expect(
        () => tightCountCodec.decode(codec.encode(withChords)),
        throwsA(
          isA<ArchiveValidationException>().having(
            (e) => e.code,
            'code',
            ArchiveValidationErrorCode.corruptedZip,
          ),
        ),
      );
      final tightSizeCodec = BandMoleArchiveCodec(maxUncompressedBytes: 10);
      expect(
        () => tightSizeCodec.decode(codec.encode(withChords)),
        throwsA(
          isA<ArchiveValidationException>().having(
            (e) => e.code,
            'code',
            ArchiveValidationErrorCode.corruptedZip,
          ),
        ),
      );
    });

    test('BandMoleArchiveCodec handles directory entries, song byte cap, malformed schemas, and manifest edge cases', () {
      final codec = BandMoleArchiveCodec();

      // ZIP with explicit directory entry, blank editor chord, and invalid gig song path warning.
      ArchiveFile textEntry(String name, String text) {
        final data = utf8.encode(text);
        return ArchiveFile(name, data.length, data);
      }

      final dirArchive = Archive()
        ..addFile(ArchiveFile.noCompress('data/', 0, Uint8List(0))..isFile = false)
        ..addFile(
          textEntry(
            'manifest.json',
            '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["gigs","settings"]}',
          ),
        )
        ..addFile(
          textEntry(
            'data/gigs.json',
            jsonEncode([
              {
                'id': 'g1',
                'title': 'Show',
                'sets': [
                  {
                    'id': 's1',
                    'title': 'Set 1',
                    'songs': [
                      {'id': 'gs1', 'relativePath': '../bad.cho'},
                    ],
                  },
                ],
              },
            ]),
          ),
        )
        ..addFile(textEntry('data/editor_chords.json', '["   ","Gmaj7"]'))
        ..addFile(textEntry('data/settings.json', '{}'));
      final decodedDir = codec.decode(
        Uint8List.fromList(ZipEncoder().encode(dirArchive)),
      );
      expect(decodedDir.customEditorChords, ['Gmaj7']);
      expect(decodedDir.warnings, isNotEmpty);

      // Uncompressed byte limit hit specifically during song entry decoding.
      final songBundle = DataTransferBundle(
        manifest: DataTransferManifest(
          createdAt: DateTime.utc(2026, 12, 8),
          entityTypes: const [DataTransferCategory.songs],
        ),
        songs: [
          ExportableSongEntry(
            relativePath: 'sub/big.chopro',
            bytes: Uint8List.fromList(utf8.encode('A' * 300)),
          ),
        ],
      );
      expect(songBundle.songs.single.displayName, 'big.chopro');
      final songCapCodec = BandMoleArchiveCodec(maxUncompressedBytes: 220);
      expect(
        () => songCapCodec.decode(codec.encode(songBundle)),
        throwsA(
          isA<ArchiveValidationException>().having(
            (e) => e.code,
            'code',
            ArchiveValidationErrorCode.corruptedZip,
          ),
        ),
      );

      // Invalid JSON & schema variants across gigs, favorites, custom_directives, and settings.
      final badPayloads = <Map<String, String>>[
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["gigs"]}',
          'data/gigs.json': '{not-json',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["gigs"]}',
          'data/gigs.json': '{}',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["gigs"]}',
          'data/gigs.json': '[123]',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["gigs"]}',
          'data/gigs.json': '[{"id": 123}]',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["favorites"]}',
          'data/favorites.json': '{}',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["favorites"]}',
          'data/favorites.json': '[123]',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["favorites"]}',
          'data/favorites.json': '[{"id":"bad"}]',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["customDirectives"]}',
          'data/custom_directives.json': '{}',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["customDirectives"]}',
          'data/custom_directives.json': '[123]',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["customDirectives"]}',
          'data/custom_directives.json': '["bad name!"]',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["settings"]}',
          'data/settings.json': '[]',
        },
        {
          'manifest.json':
              '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-08T00:00:00Z","entityTypes":["settings"]}',
          'data/settings.json': '{"themeData": 123}',
        },
      ];

      for (final files in badPayloads) {
        final badArchive = Archive();
        files.forEach((name, content) {
          final bytes = utf8.encode(content);
          badArchive.addFile(ArchiveFile(name, bytes.length, bytes));
        });
        expect(
          () => codec.decode(Uint8List.fromList(ZipEncoder().encode(badArchive))),
          throwsA(isA<ArchiveValidationException>()),
        );
      }

      // DataTransferManifest.fromJson rejects non-int schemaVersion and non-string entityTypes.
      expect(
        () => DataTransferManifest.fromJson(const {
          'format': DataTransferManifest.expectedFormat,
          'schemaVersion': '2',
          'createdAt': '2026-12-08T00:00:00Z',
          'entityTypes': <Object?>[],
        }),
        throwsA(isA<ArchiveValidationException>()),
      );
      expect(
        () => DataTransferManifest.fromJson(const {
          'format': DataTransferManifest.expectedFormat,
          'schemaVersion': 2,
          'createdAt': '2026-12-08T00:00:00Z',
          'entityTypes': <Object?>[123],
        }),
        throwsA(isA<ArchiveValidationException>()),
      );

      // ArchivePathValidator rejects UNC paths and backslash traversal.
      expect(
        () => ArchivePathValidator.validateSongRelativePath(r'\\server\share\a.cho'),
        throwsA(isA<ArchiveValidationException>()),
      );
      expect(
        () => ArchivePathValidator.validateSongRelativePath(r'sub\..\..\escape.cho'),
        throwsA(isA<ArchiveValidationException>()),
      );
    });
  });
}
