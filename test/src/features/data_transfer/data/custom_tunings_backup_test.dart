import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/data/sqlite_app_settings_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/data_transfer/data/data_transfer_service.dart';
import 'package:bandmole/src/features/data_transfer/domain/bandmole_archive_codec.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/data_transfer/presentation/data_transfer_l10n.dart';
import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/data_transfer/presentation/views/data_transfer_view.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_chord_chart_favorites_repository.dart';
import 'package:bandmole/src/features/song_charts/data/sqlite_instrument_tuning_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/instrument_tuning_repository_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_groups/data/shared_preferences_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/data/sqlite_gig_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../../helpers/test_app.dart';

class _NoopStagedImport implements StagedSongImport {
  @override
  Future<void> commit() async {}
  @override
  Future<void> rollback() async {}
}

class _NoopFileGateway implements DataTransferFileGateway {
  @override
  Future<({String fileName, Uint8List bytes})?> pickArchiveBytes() async =>
      null;
  @override
  Future<List<ExportableSongEntry>> readLibrarySongs(
    String rootDirectory,
  ) async => const <ExportableSongEntry>[];
  @override
  Future<Uint8List?> readLocalSongBytes({
    required String rootDirectory,
    required String relativePath,
  }) async => null;
  @override
  Future<String?> saveArchiveBytes({
    required String suggestedFileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) async => suggestedFileName;
  @override
  Future<StagedSongImport> stageSongWrites({
    required String rootDirectory,
    required List<ExportableSongEntry> songsToWrite,
  }) async => _NoopStagedImport();
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  const sampleCustom = InstrumentTuning(
    id: 'custom_open_b',
    instrumentId: 'guitar',
    name: 'Open B',
    openStringMidi: <int>[35, 42, 47, 54, 59, 63],
    openStringNames: <String>['B', 'F#', 'B', 'F#', 'B', 'D#'],
    isCustom: true,
  );

  test('Backup archive v3 round-trips custom tunings, migrates v2, and rejects malformed custom_tunings payloads', () {
    final codec = BandMoleArchiveCodec();
    final bundle = DataTransferBundle(
      manifest: DataTransferManifest(
        createdAt: DateTime.utc(2026, 12, 21),
        entityTypes: const [DataTransferCategory.customTunings],
      ),
      customTunings: const [sampleCustom],
    );
    final decoded = codec.decode(codec.encode(bundle));
    expect(
      decoded.manifest.schemaVersion,
      DataTransferManifest.currentSchemaVersion,
    );
    expect(decoded.customTunings, [sampleCustom]);

    // v2 archive without custom_tunings.json migrates seamlessly to v3
    Uint8List zipFiles(Map<String, String> files) {
      final archive = Archive();
      for (final entry in files.entries) {
        final bytes = utf8.encode(entry.value);
        archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
      }
      return Uint8List.fromList(ZipEncoder().encode(archive));
    }

    final v2Bytes = zipFiles({
      'manifest.json':
          '{"format":"bandmole-backup","schemaVersion":2,"createdAt":"2026-12-20T00:00:00Z","entityTypes":["settings"]}',
      'data/settings.json': '{"song_charts_selected_instrument":"guitar"}',
    });
    final migrated = codec.decode(v2Bytes);
    expect(
      migrated.manifest.schemaVersion,
      DataTransferManifest.currentSchemaVersion,
    );
    expect(migrated.customTunings, isEmpty);

    // Declared customTunings without file fails
    final missingFile = zipFiles({
      'manifest.json':
          '{"format":"bandmole-backup","schemaVersion":3,"createdAt":"2026-12-21T00:00:00Z","entityTypes":["customTunings"]}',
    });
    expect(
      () => codec.decode(missingFile),
      throwsA(
        isA<ArchiveValidationException>().having(
          (e) => e.code,
          'code',
          ArchiveValidationErrorCode.invalidJsonSchema,
        ),
      ),
    );

    // Invalid JSON array / object / bad string count / keyboard / unknown instrument / out-of-range MIDI rejected (TD-20)
    for (final badPayload in const [
      '{}',
      '[42]',
      '[{"id":"bad","instrumentId":"guitar","name":"Bad","openStringMidi":[40,45],"openStringNames":["E","A"]}]',
      '[{"id":"bad_piano","instrumentId":"piano","name":"Bad Piano","openStringMidi":[40,45,50,55],"openStringNames":["E","A","D","G"]}]',
      '[{"id":"bad_inst","instrumentId":"kazoo","name":"Bad Inst","openStringMidi":[40,45,50,55],"openStringNames":["E","A","D","G"]}]',
      '[{"id":"bad_midi","instrumentId":"guitar","name":"Bad Midi","openStringMidi":[5,45,50,55],"openStringNames":["E","A","D","G"]}]',
    ]) {
      final badZip = zipFiles({
        'manifest.json':
            '{"format":"bandmole-backup","schemaVersion":3,"createdAt":"2026-12-21T00:00:00Z","entityTypes":["customTunings"]}',
        'data/custom_tunings.json': badPayload,
      });
      expect(
        () => codec.decode(badZip),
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

  test('DataTransferService exports, imports, resolves conflicts, and rolls back custom tunings in SQLite and fallback', () async {
    final dir = await Directory.systemTemp.createTemp('bandmole_dt_tunings');
    addTearDown(() => dir.deleteSync(recursive: true));
    final db = BandMoleDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: () async => '${dir.path}${Platform.pathSeparator}bm.db',
    );
    addTearDown(db.close);

    final settings = SqliteAppSettingsRepository(
      openDatabase: () => db.database,
    );
    final tuningRepo = SqliteInstrumentTuningRepository.shared(
      openDatabase: () => db.database,
    );
    final service = DataTransferService(
      gigRepository: SqliteGigRepository.shared(
        openDatabase: () => db.database,
      ),
      favoritesRepository: SqliteChordChartFavoritesRepository.shared(
        openDatabase: () => db.database,
      ),
      tuningRepository: tuningRepo,
      chordProPreferencesRepository: SqliteChordProPreferencesRepository.shared(
        openDatabase: () => db.database,
        settingsRepository: settings,
      ),
      appSettingsRepository: settings,
      fileGateway: _NoopFileGateway(),
      unifiedDatabase: db,
    );

    await tuningRepo.saveCustomTuning(sampleCustom);
    await settings.setString(
      SongChartsController.selectedTuningsPrefKey,
      '{"guitar":"custom_open_b"}',
    );

    final snapshot = await service.loadExportSnapshot();
    expect(snapshot.customTunings, [sampleCustom]);
    expect(
      snapshot.settings[SongChartsController.selectedTuningsPrefKey],
      '{"guitar":"custom_open_b"}',
    );

    final zipBytes = service.encodeSelectedBundle(
      snapshot,
      snapshot.selectAll(),
    );
    final bundle = service.inspectArchiveBytes(zipBytes);

    // 1. Identical custom tuning skipped silently
    final sameSummary = await service.executeImport(
      bundle: bundle,
      selection: bundle.selectAll(),
      resolveConflict: (_) async => ConflictDecision.overwrite,
    );
    expect(sameSummary.skippedCount, greaterThanOrEqualTo(1));

    // 2. Delete locally, then import fresh
    await tuningRepo.deleteCustomTuning(sampleCustom.id);
    expect(await tuningRepo.loadCustomTunings(), isEmpty);
    final imported = await service.executeImport(
      bundle: bundle,
      selection: bundle.selectAll(),
      resolveConflict: (_) async => ConflictDecision.overwrite,
    );
    expect(imported.importedCount, greaterThanOrEqualTo(1));
    expect(await tuningRepo.loadCustomTunings(), [sampleCustom]);

    // 3. Differing custom tuning: Cancel, Skip, Overwrite
    final modified = sampleCustom.copyWith(name: 'Open B Alt');
    final modifiedBundle = DataTransferBundle(
      manifest: bundle.manifest,
      customTunings: [modified],
    );
    final cancelled = await service.executeImport(
      bundle: modifiedBundle,
      selection: modifiedBundle.selectAll(),
      resolveConflict: (_) async => ConflictDecision.cancel,
    );
    expect(cancelled.cancelled, isTrue);

    final skipped = await service.executeImport(
      bundle: modifiedBundle,
      selection: modifiedBundle.selectAll(),
      resolveConflict: (_) async => ConflictDecision.skip,
    );
    expect(skipped.skippedCount, 1);
    expect((await tuningRepo.loadCustomTunings()).single.name, 'Open B');

    final overwritten = await service.executeImport(
      bundle: modifiedBundle,
      selection: modifiedBundle.selectAll(),
      resolveConflict: (_) async => ConflictDecision.overwrite,
    );
    expect(overwritten.overwrittenCount, 1);
    expect((await tuningRepo.loadCustomTunings()).single.name, 'Open B Alt');

    // 4. Fallback SharedPreferences repository commit & rollback
    final spSettings = SharedPreferencesAppSettingsRepository();
    final spTuningRepo = SharedPreferencesInstrumentTuningRepository();
    final spService = DataTransferService(
      gigRepository: SharedPreferencesGigRepository(spSettings),
      favoritesRepository: SharedPreferencesChordChartFavoritesRepository(),
      tuningRepository: spTuningRepo,
      chordProPreferencesRepository: SharedPreferencesChordProPreferencesRepository(),
      appSettingsRepository: spSettings,
      fileGateway: _NoopFileGateway(),
    );
    await spService.executeImport(
      bundle: bundle,
      selection: bundle.selectAll(),
      resolveConflict: (_) async => ConflictDecision.overwrite,
    );
    expect(await spTuningRepo.loadCustomTunings(), [sampleCustom]);

    await expectLater(
      () => spService.executeImport(
        bundle: modifiedBundle,
        selection: modifiedBundle.selectAll(),
        resolveConflict: (_) async => ConflictDecision.overwrite,
        onBeforeCommit: () async => throw StateError('boom'),
      ),
      throwsStateError,
    );
    expect((await spTuningRepo.loadCustomTunings()).single.name, 'Open B');
  });

  testWidgets('DataTransferView & DataTransferL10n display Custom Tunings and all 12 instruments', (tester) async {
    final l10n = EnglishAppLocalizations();
    expect(
      DataTransferL10n.settingLabel(
        SongChartsController.selectedTuningsPrefKey,
        l10n,
      ),
      l10n.dataTransferSettingSelectedTunings,
    );
    expect(
      DataTransferL10n.settingValueSummary(
        SongChartsController.selectedTuningsPrefKey,
        '{"guitar":"drop_d"}',
        l10n,
      ),
      l10n.dataTransferValueCustomConfig,
    );
    for (final instrument in ChordInstrument.values) {
      expect(
        DataTransferL10n.settingValueSummary(
          SongChartsController.instrumentPrefKey,
          instrument.id,
          l10n,
        ),
        isNotEmpty,
      );
    }

    expect(
      DataTransferL10n.conflictLabel(
        const ImportConflict(
          category: DataTransferCategory.customTunings,
          conflictKey: 'custom_1',
          displayLabel: 'My Tuning (baritone_ukulele)',
          existingSummary: 'D3 G3 B3 E4',
          incomingSummary: 'C3 G3 B3 E4',
        ),
        l10n,
      ),
      'My Tuning (Baritone Ukulele)',
    );
    expect(
      DataTransferL10n.conflictLabel(
        const ImportConflict(
          category: DataTransferCategory.favorites,
          conflictKey: 'fav_1',
          displayLabel: 'Cm7 (guitar7)',
          existingSummary: 'Barre',
          incomingSummary: 'Open',
        ),
        l10n,
      ),
      'Cm7 (Guitar (7-string))',
    );

    final tuningRepo = SharedPreferencesInstrumentTuningRepository();
    await tuningRepo.saveCustomTuning(sampleCustom);

    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          instrumentTuningRepositoryProvider.overrideWithValue(tuningRepo),
          dataTransferFileGatewayProvider.overrideWithValue(_NoopFileGateway()),
        ],
        home: const DataTransferView(),
      ),
    );
    await tester.pumpAndSettle();

    final tile = find.byKey(
      const ValueKey<String>('export_category_tile_customTunings'),
    );
    expect(tile, findsOneWidget);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Open B (Guitar)'), findsOneWidget);
  });
}
