import 'dart:async';
import 'dart:convert';

import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/src/features/data_transfer/domain/bandmole_archive_codec.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/data_transfer/presentation/data_transfer_l10n.dart';
import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/data_transfer/presentation/views/data_transfer_view.dart';
import 'package:bandmole/src/features/data_transfer/presentation/widgets/conflict_resolution_dialog.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/metadata/data/shared_preferences_metadata_preferences_repository.dart';
import 'package:bandmole/src/features/preferences/data/preference_service.dart';
import 'package:bandmole/src/features/preferences/presentation/views/preferences_view.dart';
import 'package:bandmole/src/features/song_charts/domain/built_in_chord_library.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gig_repository_provider.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gigs_controller.dart';
import 'package:bandmole/src/navigation/app_router.dart';
import 'package:bandmole/src/navigation/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../helpers/test_app.dart';

class _FakeFileGateway implements DataTransferFileGateway {
  Uint8List? exportedBytes;
  ({String fileName, Uint8List bytes})? archiveToPick;
  final Map<String, Uint8List> songs = <String, Uint8List>{};
  bool throwOnReadLibrary = false;
  bool throwOnSave = false;
  bool throwOnPick = false;
  bool throwOnStage = false;

  @override
  Future<({String fileName, Uint8List bytes})?> pickArchiveBytes() async {
    if (throwOnPick) throw StateError('pick failed');
    return archiveToPick;
  }

  @override
  Future<List<ExportableSongEntry>> readLibrarySongs(
    String rootDirectory,
  ) async {
    if (throwOnReadLibrary) throw StateError('scan failed');
    return songs.entries
        .map(
          (entry) => ExportableSongEntry(
            relativePath: entry.key,
            bytes: entry.value,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<Uint8List?> readLocalSongBytes({
    required String rootDirectory,
    required String relativePath,
  }) async => songs[relativePath];

  @override
  Future<String?> saveArchiveBytes({
    required String suggestedFileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) async {
    if (throwOnSave) throw StateError('save failed');
    exportedBytes = bytes;
    return '/exports/$suggestedFileName';
  }

  @override
  Future<StagedSongImport> stageSongWrites({
    required String rootDirectory,
    required List<ExportableSongEntry> songsToWrite,
  }) async {
    if (throwOnStage) throw StateError('stage failed');
    return _MemoryStagedImport(songs, songsToWrite);
  }
}

class _MemoryStagedImport implements StagedSongImport {
  _MemoryStagedImport(this.target, this.writes);

  final Map<String, Uint8List> target;
  final List<ExportableSongEntry> writes;

  @override
  Future<void> commit() async {
    for (final song in writes) {
      target[song.relativePath] = song.bytes;
    }
  }

  @override
  Future<void> rollback() async {}
}

class _MemoryGigRepo implements GigRepository {
  final Map<String, Gig> gigs = <String, Gig>{};

  @override
  Future<void> deleteGig(String gigId) async => gigs.remove(gigId);

  @override
  Future<List<Gig>> loadGigs() async => List<Gig>.unmodifiable(gigs.values);

  @override
  Future<void> saveGig(Gig gig) async => gigs[gig.id] = gig;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'song_root_directory': '/songs',
      themePreferenceKey: 'blueDark',
    });
  });

  testWidgets('DataTransferView exports selected objects, validates invalid ZIP, and resolves import conflicts via dialog', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final gateway = _FakeFileGateway();
    gateway.songs['rock/song.chopro'] = Uint8List.fromList(
      utf8.encode('{title: Local Song}'),
    );
    final gigRepo = _MemoryGigRepo();
    await gigRepo.saveGig(
      Gig(
        id: 'g1',
        title: 'Main Gig',
        venue: 'Local Venue',
        sets: [SongSet(id: 's1', title: 'Set 1')],
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataTransferFileGatewayProvider.overrideWithValue(gateway),
          gigRepositoryProvider.overrideWithValue(gigRepo),
        ],
        child: buildLocalizedMaterialApp(home: const DataTransferView()),
      ),
    );
    await tester.pumpAndSettle();

    // Toggle category & export selected items to ZIP.
    await tester.tap(
      find.byKey(const ValueKey<String>('data_transfer_export_button')),
    );
    await tester.pumpAndSettle();

    expect(gateway.exportedBytes, isNotNull);
    expect(
      find.byKey(const ValueKey<String>('data_transfer_export_status')),
      findsOneWidget,
    );

    // Switch to Import tab and test invalid archive error.
    await tester.tap(
      find.byKey(const ValueKey<String>('data_transfer_import_tab')),
    );
    await tester.pumpAndSettle();

    gateway.archiveToPick = (
      fileName: 'corrupt.zip',
      bytes: Uint8List.fromList(utf8.encode('corrupt')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('data_transfer_pick_archive_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('data_transfer_archive_error')),
      findsOneWidget,
    );

    // Pick a valid archive containing conflicting gig + conflicting song + new song.
    final incomingArchive = BandMoleArchiveCodec().encode(
      DataTransferBundle(
        manifest: DataTransferManifest(
          createdAt: DateTime.utc(2026, 12, 4),
          entityTypes: const [
            DataTransferCategory.gigs,
            DataTransferCategory.songs,
          ],
        ),
        gigs: [
          Gig(
            id: 'g-in',
            title: 'Main Gig',
            venue: 'Imported Venue',
            sets: [SongSet(id: 's-in', title: 'Set 1')],
          ),
        ],
        songs: [
          ExportableSongEntry(
            relativePath: 'rock/song.chopro',
            bytes: Uint8List.fromList(utf8.encode('{title: Imported Song}')),
          ),
          ExportableSongEntry(
            relativePath: 'new.chopro',
            bytes: Uint8List.fromList(utf8.encode('{title: New Song}')),
          ),
        ],
      ),
    );
    gateway.archiveToPick = (fileName: 'backup.zip', bytes: incomingArchive);
    await tester.tap(
      find.byKey(const ValueKey<String>('data_transfer_pick_archive_button')),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Loaded backup.zip'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('data_transfer_import_button')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // First conflict (Main Gig) -> choose Skip.
    expect(
      find.byKey(const ValueKey<String>('data_transfer_conflict_dialog')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('conflict_skip_button')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // Second conflict (rock/song.chopro) -> choose Overwrite.
    expect(
      find.byKey(const ValueKey<String>('data_transfer_conflict_dialog')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('conflict_overwrite_button')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('data_transfer_import_summary')),
      findsOneWidget,
    );
    expect(find.textContaining('Imported: 1'), findsOneWidget);
    expect(find.textContaining('Overwritten: 1'), findsOneWidget);
    expect(find.textContaining('Skipped: 1'), findsOneWidget);
    expect((await gigRepo.loadGigs()).single.venue, 'Local Venue');
    expect(utf8.decode(gateway.songs['rock/song.chopro']!), '{title: Imported Song}');
    expect(utf8.decode(gateway.songs['new.chopro']!), '{title: New Song}');
  });

  testWidgets('PreferenceView opens DataTransferView and /data-transfer route resolves', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = container.read(appRouterProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    router.pushNamed(AppRoutes.preferences);
    await tester.pumpAndSettle();
    expect(find.byType(PreferenceView), findsOneWidget);

    final openDataTransferFinder = find.byKey(
      const ValueKey<String>('pref_open_data_transfer'),
    );
    await tester.scrollUntilVisible(openDataTransferFinder, 300);
    await tester.ensureVisible(openDataTransferFinder);
    await tester.pumpAndSettle();
    await tester.tap(openDataTransferFinder);
    await tester.pumpAndSettle();
    expect(find.byType(DataTransferView), findsOneWidget);

    // Escape key pops DataTransferView back to PreferencesView, and Esc pops PreferencesView back to MainView.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(DataTransferView), findsNothing);
    expect(find.byType(PreferenceView), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(PreferenceView), findsNothing);
  });

  test('DataTransferL10n localizes setting labels, values, conflict summaries, and validation codes', () {
    final l10n = EnglishAppLocalizations();
    expect(
      DataTransferL10n.settingLabel(themePreferenceKey, l10n),
      'Appearance theme',
    );
    expect(
      DataTransferL10n.settingLabel(SongChartsController.instrumentPrefKey, l10n),
      'Active chart instrument',
    );
    expect(
      DataTransferL10n.settingLabel(SongChartsController.leftHandedPrefKey, l10n),
      'Left-handed chord diagrams',
    );
    expect(
      DataTransferL10n.settingLabel(
        AutoScrollableTextNotifier.defaultFontSizeSettingKey,
        l10n,
      ),
      'Default lyrics font size',
    );
    expect(
      DataTransferL10n.settingLabel(
        SqliteChordProPreferencesRepository.hintDismissedKey,
        l10n,
      ),
      'ChordPro editor hint dismissed',
    );
    expect(
      DataTransferL10n.settingLabel(
        SharedPreferencesMetadataPreferencesRepository.storageKey,
        l10n,
      ),
      'Metadata lookup preferences',
    );
    expect(
      DataTransferL10n.settingLabel(
        DataTransferBundle.customEditorChordsSettingKey,
        l10n,
      ),
      'Custom editor chord palette',
    );
    expect(DataTransferL10n.settingLabel('custom_unknown', l10n), 'custom_unknown');

    expect(
      DataTransferL10n.settingValueSummary(themePreferenceKey, 'greenLight', l10n),
      'Light',
    );
    expect(
      DataTransferL10n.settingValueSummary(themePreferenceKey, 'greenDark', l10n),
      'Dark',
    );
    expect(
      DataTransferL10n.settingValueSummary(themePreferenceKey, 'blueLight', l10n),
      'Light',
    );
    expect(
      DataTransferL10n.settingValueSummary(themePreferenceKey, 'blueDark', l10n),
      'Dark',
    );
    expect(
      DataTransferL10n.settingValueSummary(themePreferenceKey, 'light', l10n),
      'Light',
    );
    expect(
      DataTransferL10n.settingValueSummary(themePreferenceKey, 'dark', l10n),
      'Dark',
    );
    expect(
      DataTransferL10n.settingValueSummary(themePreferenceKey, 'other', l10n),
      'other',
    );
    expect(
      DataTransferL10n.settingValueSummary(
        SongChartsController.instrumentPrefKey,
        'guitar',
        l10n,
      ),
      'Guitar',
    );
    expect(
      DataTransferL10n.settingValueSummary(
        SongChartsController.instrumentPrefKey,
        'bass',
        l10n,
      ),
      'Bass Guitar',
    );
    expect(
      DataTransferL10n.settingValueSummary(
        SongChartsController.instrumentPrefKey,
        'ukulele',
        l10n,
      ),
      'Ukulele',
    );
    expect(
      DataTransferL10n.settingValueSummary(
        SongChartsController.instrumentPrefKey,
        'banjo',
        l10n,
      ),
      'banjo',
    );
    expect(
      DataTransferL10n.settingValueSummary(
        SongChartsController.leftHandedPrefKey,
        'true',
        l10n,
      ),
      'Enabled',
    );
    expect(
      DataTransferL10n.settingValueSummary(
        SqliteChordProPreferencesRepository.hintDismissedKey,
        'false',
        l10n,
      ),
      'Disabled',
    );
    expect(
      DataTransferL10n.settingValueSummary(
        SharedPreferencesMetadataPreferencesRepository.storageKey,
        '{}',
        l10n,
      ),
      'Custom configuration',
    );

    final settingConflict = const ImportConflict(
      category: DataTransferCategory.settings,
      conflictKey: themePreferenceKey,
      displayLabel: themePreferenceKey,
      existingSummary: 'blueDark',
      incomingSummary: 'greenLight',
    );
    expect(DataTransferL10n.conflictLabel(settingConflict, l10n), 'Appearance theme');
    expect(DataTransferL10n.conflictExistingSummary(settingConflict, l10n), 'Dark');
    expect(DataTransferL10n.conflictIncomingSummary(settingConflict, l10n), 'Light');

    final gigConflict = const ImportConflict(
      category: DataTransferCategory.gigs,
      conflictKey: 'gig',
      displayLabel: 'Gig',
      existingSummary: '1 set(s)',
      incomingSummary: '2 set(s)',
      existingCount: 1,
      incomingCount: 2,
    );
    expect(DataTransferL10n.conflictExistingSummary(gigConflict, l10n), '1 set');
    expect(DataTransferL10n.conflictIncomingSummary(gigConflict, l10n), '2 sets');

    final songConflict = const ImportConflict(
      category: DataTransferCategory.songs,
      conflictKey: 'a.chopro',
      displayLabel: 'a.chopro',
      existingSummary: '10 bytes',
      incomingSummary: '20 bytes',
      existingBytes: 10,
      incomingBytes: 20,
    );
    expect(DataTransferL10n.conflictExistingSummary(songConflict, l10n), '10 bytes');
    expect(DataTransferL10n.conflictIncomingSummary(songConflict, l10n), '20 bytes');

    for (final code in ArchiveValidationErrorCode.values) {
      expect(
        DataTransferL10n.validationErrorMessage(
          ArchiveValidationException(code, 'raw'),
          l10n,
        ),
        isNotEmpty,
      );
    }
  });

  testWidgets('ConflictResolutionDialog returns all 5 conflict decisions', (tester) async {
    final decisions = <ConflictDecision?>[];
    final conflict = const ImportConflict(
      category: DataTransferCategory.gigs,
      conflictKey: 'gig 1',
      displayLabel: 'Gig 1',
      existingSummary: 'Local',
      incomingSummary: 'Archive',
    );
    final buttonKeys = <String, ConflictDecision>{
      'conflict_cancel_button': ConflictDecision.cancel,
      'conflict_skip_all_button': ConflictDecision.skipAll,
      'conflict_overwrite_all_button': ConflictDecision.overwriteAll,
      'conflict_skip_button': ConflictDecision.skip,
      'conflict_overwrite_button': ConflictDecision.overwrite,
    };

    for (final entry in buttonKeys.entries) {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                final res = await showDialog<ConflictDecision>(
                  context: context,
                  builder: (_) => ConflictResolutionDialog(
                    conflict: conflict,
                    l10n: EnglishAppLocalizations(),
                  ),
                );
                decisions.add(res);
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey<String>(entry.key)));
      await tester.pumpAndSettle();
      expect(decisions.last, entry.value);
    }
  });

  testWidgets('DataTransferView covers selection controls, warnings card, errors, and import cancellation', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Empty root dir triggers no-library warning card.
    SharedPreferences.setMockInitialValues({themePreferenceKey: 'blueDark'});
    final gateway = _FakeFileGateway();
    final gigRepo = _MemoryGigRepo();
    await gigRepo.saveGig(
      Gig(
        id: 'g1',
        title: 'Main Gig',
        sets: [SongSet(id: 's1', title: 'Set 1')],
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataTransferFileGatewayProvider.overrideWithValue(gateway),
          gigRepositoryProvider.overrideWithValue(gigRepo),
        ],
        child: buildLocalizedMaterialApp(home: const DataTransferView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('No song library folder'), findsOneWidget);

    // Clear all, Select all, toggle category checkbox, expand & toggle individual item.
    await tester.tap(find.byKey(const ValueKey<String>('export_clear_all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('export_select_all')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('export_category_checkbox_gigs')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('export_category_tile_gigs')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('export_item_gigs_g1')),
    );
    await tester.pumpAndSettle();

    // Export error surfaces error status card.
    gateway.throwOnSave = true;
    await tester.tap(
      find.byKey(const ValueKey<String>('data_transfer_export_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('data_transfer_export_status')),
      findsOneWidget,
    );
    gateway.throwOnSave = false;

    // Switch to Import tab -> unexpected pick exception surfaces error card.
    await tester.tap(
      find.byKey(const ValueKey<String>('data_transfer_import_tab')),
    );
    await tester.pumpAndSettle();
    gateway.throwOnPick = true;
    await tester.tap(
      find.byKey(const ValueKey<String>('data_transfer_pick_archive_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('data_transfer_archive_error')),
      findsOneWidget,
    );
    gateway.throwOnPick = false;

    // Load an archive containing all 5 categories + a broken gig song warning.
    final chartC = const BuiltInChordLibrary()
        .lookup(ParsedChord.tryParse('C')!, ChordInstrument.guitar)
        .first;
    final archiveWithWarnings = BandMoleArchiveCodec().encode(
      DataTransferBundle(
        manifest: DataTransferManifest(
          createdAt: DateTime.utc(2026, 12, 4),
          entityTypes: DataTransferCategory.values,
        ),
        gigs: [
          Gig(
            id: 'g-in',
            title: 'Main Gig',
            sets: [
              SongSet(
                id: 's1',
                title: 'Set 1',
                songs: [
                  GigSong(
                    id: 'gs1',
                    relativePath: 'missing/song.chopro',
                  ),
                ],
              ),
            ],
          ),
        ],
        favorites: [chartC],
        customDirectives: const ['x_capo'],
        settings: const {themePreferenceKey: 'redLight'},
        songs: [
          ExportableSongEntry(
            relativePath: 'a.chopro',
            bytes: Uint8List.fromList(utf8.encode('{title: A}')),
          ),
        ],
      ),
    );
    gateway.archiveToPick = (
      fileName: 'warnings.zip',
      bytes: archiveWithWarnings,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('data_transfer_pick_archive_button')),
    );
    await tester.pumpAndSettle();

    // Warnings card is displayed for broken song link.
    expect(
      find.byKey(const ValueKey<String>('data_transfer_warnings_card')),
      findsOneWidget,
    );

    // Expand favorites & directives & settings tiles in import tree so item builders run.
    final importListScrollable = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    for (final cat in [
      DataTransferCategory.favorites.id,
      DataTransferCategory.customDirectives.id,
      DataTransferCategory.settings.id,
    ]) {
      final tile = find.byKey(ValueKey<String>('import_category_tile_$cat'));
      await tester.scrollUntilVisible(
        tile,
        200,
        scrollable: importListScrollable,
      );
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }

    // Start import and cancel on conflict dialog -> cancelled summary shown.
    final importBtn = find.byKey(
      const ValueKey<String>('data_transfer_import_button'),
    );
    await tester.scrollUntilVisible(
      importBtn,
      200,
      scrollable: importListScrollable,
    );
    await tester.ensureVisible(importBtn);
    await tester.tap(importBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.byKey(const ValueKey<String>('data_transfer_conflict_dialog')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('conflict_cancel_button')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Import cancelled'), findsOneWidget);

    // Start import with stage error -> import failed error card shown.
    gateway.throwOnStage = true;
    await tester.drag(importListScrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.ensureVisible(importBtn);
    await tester.tap(importBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(
      find.byKey(const ValueKey<String>('conflict_overwrite_all_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('data_transfer_archive_error')),
      findsOneWidget,
    );
  });

  testWidgets('DataTransferView bumps import revision, reloads GigsController, and displays localized setting labels', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    SharedPreferences.setMockInitialValues({
      'song_root_directory': '/songs',
      themePreferenceKey: 'blueDark',
    });
    final gateway = _FakeFileGateway();
    final gigRepo = _MemoryGigRepo();
    final container = ProviderContainer(
      overrides: [
        dataTransferFileGatewayProvider.overrideWithValue(gateway),
        gigRepositoryProvider.overrideWithValue(gigRepo),
      ],
    );
    addTearDown(container.dispose);

    final archive = BandMoleArchiveCodec().encode(
      DataTransferBundle(
        manifest: DataTransferManifest(
          createdAt: DateTime.utc(2026, 12, 8),
          entityTypes: const [
            DataTransferCategory.gigs,
            DataTransferCategory.settings,
          ],
        ),
        gigs: [
          Gig(
            id: 'imported-gig-1',
            title: 'Restored Gig',
            sets: [SongSet(id: 's1', title: 'Set 1')],
          ),
        ],
        customEditorChords: const ['Cmaj9'],
        settings: const {
          themePreferenceKey: 'greenDark',
          AutoScrollableTextNotifier.defaultFontSizeSettingKey: '24.0',
        },
      ),
    );
    gateway.archiveToPick = (fileName: 'restore.zip', bytes: archive);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: buildLocalizedMaterialApp(
          home: const DataTransferView(initialTabIndex: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(container.read(dataTransferImportRevisionProvider), 0);

    await tester.tap(
      find.byKey(const ValueKey<String>('data_transfer_pick_archive_button')),
    );
    await tester.pumpAndSettle();

    // Expand settings tile and verify human-readable localized setting names (not raw DB keys).
    final settingsTile = find.byKey(
      const ValueKey<String>('import_category_tile_settings'),
    );
    await tester.tap(settingsTile);
    await tester.pumpAndSettle();
    expect(find.text('Appearance theme'), findsOneWidget);
    expect(find.text('Custom editor chord palette'), findsOneWidget);
    expect(find.text(themePreferenceKey), findsNothing);

    final importBtn = find.byKey(
      const ValueKey<String>('data_transfer_import_button'),
    );
    await tester.scrollUntilVisible(
      importBtn,
      200,
      scrollable: find
          .ancestor(of: settingsTile, matching: find.byType(Scrollable))
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(importBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(
      find.byKey(const ValueKey<String>('conflict_overwrite_all_button')),
    );
    await tester.pumpAndSettle();

    expect(container.read(dataTransferImportRevisionProvider), 1);
    expect(
      container.read(gigsControllerProvider).gigs.map((g) => g.title),
      contains('Restored Gig'),
    );
  });

  testWidgets(
    'DataTransferView surfaces snapshot/export/pick/import errors, export progress, identical-song summary, and import checkbox toggles',
    (tester) async {
      // 1. Failing loadExportSnapshot shows error card.
      await tester.pumpWidget(
        buildTestApp(
          overrides: [
            gigRepositoryProvider.overrideWithValue(_ThrowingGigRepo()),
            dataTransferFileGatewayProvider.overrideWithValue(
              _FakeFileGateway(),
            ),
          ],
          home: const DataTransferView(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('disk offline'), findsOneWidget);

      // 2. In-flight export shows progress indicator; throwing save displays export error status.
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1000, 1200));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      final saveCompleter = Completer<String?>();
      final slowGateway = _SlowSaveGateway(saveCompleter);
      await tester.pumpWidget(
        buildTestApp(
          overrides: [
            dataTransferFileGatewayProvider.overrideWithValue(slowGateway),
          ],
          home: const DataTransferView(),
        ),
      );
      await tester.pumpAndSettle();

      final exportBtn = find.byKey(
        const ValueKey<String>('data_transfer_export_button'),
      );
      await tester.ensureVisible(exportBtn);
      await tester.tap(exportBtn);
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('data_transfer_export_progress')),
        findsOneWidget,
      );
      saveCompleter.completeError(StateError('export disk full'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('data_transfer_export_status')),
        findsOneWidget,
      );
      expect(find.textContaining('export disk full'), findsOneWidget);

      // 3. Import tab: pick cancelled (null), invalid archive error, generic pick error,
      // identical-songs-skipped summary, checkbox toggle, and executeImport failure.
      SharedPreferences.setMockInitialValues({'song_root_directory': '/songs'});
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      final importGateway = _FakeFileGateway();
      await tester.pumpWidget(
        buildTestApp(
          overrides: [
            dataTransferFileGatewayProvider.overrideWithValue(importGateway),
          ],
          home: const DataTransferView(initialTabIndex: 1),
        ),
      );
      await tester.pumpAndSettle();

      // Cancel pick (returns null) -> stays clean.
      await tester.tap(
        find.byKey(const ValueKey<String>('data_transfer_pick_archive_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('data_transfer_import_button')),
        findsNothing,
      );

      // Corrupt ZIP -> ArchiveValidationException surfaced.
      importGateway.archiveToPick = (
        fileName: 'corrupt.zip',
        bytes: Uint8List.fromList([1, 2, 3, 4]),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('data_transfer_pick_archive_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('data_transfer_archive_error')),
        findsOneWidget,
      );

      // Generic error from picker.
      importGateway.throwOnPick = true;
      await tester.tap(
        find.byKey(const ValueKey<String>('data_transfer_pick_archive_button')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('pick failed'), findsOneWidget);
      importGateway.throwOnPick = false;

      // Valid archive with identical local song -> toggle category checkbox, import, verify identical-songs notice.
      SharedPreferences.setMockInitialValues({'song_root_directory': '/songs'});
      final songBytes = Uint8List.fromList(utf8.encode('{title: Same}\n[C]Hi'));
      importGateway.songs['same.chopro'] = songBytes;
      importGateway.archiveToPick = (
        fileName: 'identical.zip',
        bytes: BandMoleArchiveCodec().encode(
          DataTransferBundle(
            manifest: DataTransferManifest(
              createdAt: DateTime.utc(2026, 12, 10),
              entityTypes: const [
                DataTransferCategory.songs,
                DataTransferCategory.customDirectives,
              ],
            ),
            customDirectives: const ['x_note'],
            songs: [
              ExportableSongEntry(relativePath: 'same.chopro', bytes: songBytes),
            ],
          ),
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('data_transfer_pick_archive_button')),
      );
      await tester.pumpAndSettle();

      final dirTile = find.byKey(
        const ValueKey<String>('import_category_tile_customDirectives'),
      );
      final dirCheckbox = find.descendant(
        of: dirTile,
        matching: find.byType(Checkbox),
      );
      await tester.tap(dirCheckbox);
      await tester.pumpAndSettle();
      await tester.tap(dirCheckbox);
      await tester.pumpAndSettle();

      final importButton = find.byKey(
        const ValueKey<String>('data_transfer_import_button'),
      );
      await tester.ensureVisible(importButton);
      await tester.pumpAndSettle();
      await tester.tap(importButton);
      await tester.pumpAndSettle();
      final summaryFinder = find.byKey(
        const ValueKey<String>('data_transfer_import_summary'),
      );
      await tester.ensureVisible(summaryFinder);
      await tester.pumpAndSettle();
      expect(summaryFinder, findsOneWidget);
      expect(
        find.textContaining('Identical local songs retained'),
        findsOneWidget,
      );

      // Failing stageSongWrites surfaces import error card.
      importGateway.songs.clear();
      importGateway.throwOnStage = true;
      await tester.ensureVisible(importButton);
      await tester.pumpAndSettle();
      await tester.tap(importButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('stage failed'), findsOneWidget);
    },
  );
}

class _ThrowingGigRepo implements GigRepository {
  @override
  Future<List<Gig>> loadGigs() async => throw StateError('disk offline');

  @override
  Future<void> saveGig(Gig gig) async {}

  @override
  Future<void> deleteGig(String gigId) async {}
}

class _SlowSaveGateway extends _FakeFileGateway {
  _SlowSaveGateway(this.saveCompleter);

  final Completer<String?> saveCompleter;

  @override
  Future<String?> saveArchiveBytes({
    required String suggestedFileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) {
    return saveCompleter.future;
  }
}
