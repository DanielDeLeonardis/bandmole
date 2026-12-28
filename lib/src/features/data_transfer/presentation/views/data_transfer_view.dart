import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/data_transfer/presentation/data_transfer_l10n.dart';
import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/data_transfer/presentation/widgets/conflict_resolution_dialog.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_preferences_provider.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/app_themes_provider.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/pedal_bindings_provider.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/instrument_l10n.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gigs_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DataTransferView extends ConsumerStatefulWidget {
  const DataTransferView({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  ConsumerState<DataTransferView> createState() => _DataTransferViewState();
}

class _DataTransferViewState extends ConsumerState<DataTransferView>
    with SingleTickerProviderStateMixin {
  static const String _rootDirPrefsKey = 'song_root_directory';

  late final TabController _tabController;
  String? _rootDirectory;

  bool _loadingExport = true;
  bool _exporting = false;
  DataTransferBundle? _exportSnapshot;
  DataTransferSelection _exportSelection = const DataTransferSelection();
  String? _exportStatusMessage;
  bool _exportStatusIsError = false;

  bool _importing = false;
  String? _loadedArchiveName;
  DataTransferBundle? _importBundle;
  DataTransferSelection _importSelection = const DataTransferSelection();
  String? _importErrorMessage;
  ImportSummary? _importSummary;

  AppLocalizations get _l10n =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      EnglishAppLocalizations();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    _loadExportData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadExportData() async {
    setState(() {
      _loadingExport = true;
      _exportStatusMessage = null;
      _exportStatusIsError = false;
    });
    try {
      final rootDir = await ref
          .read(appSettingsRepositoryProvider)
          .getString(_rootDirPrefsKey);
      final snapshot = await ref
          .read(dataTransferServiceProvider)
          .loadExportSnapshot(rootDirectory: rootDir);
      if (!mounted) return;
      setState(() {
        _rootDirectory = rootDir;
        _exportSnapshot = snapshot;
        _exportSelection = snapshot.selectAll();
        _loadingExport = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingExport = false;
        _exportStatusMessage = _l10n.dataTransferExportFailed(error.toString());
        _exportStatusIsError = true;
      });
    }
  }

  Future<void> _runExport() async {
    final snapshot = _exportSnapshot;
    if (snapshot == null || _exportSelection.isEmpty || _exporting) return;
    setState(() {
      _exporting = true;
      _exportStatusMessage = null;
      _exportStatusIsError = false;
    });
    try {
      final savedPath = await ref
          .read(dataTransferServiceProvider)
          .exportSelectionToFile(
            snapshot: snapshot,
            selection: _exportSelection,
            dialogTitle: _l10n.dataTransferExportDialogTitle,
          );
      if (!mounted) return;
      setState(() {
        _exporting = false;
        if (savedPath != null) {
          _exportStatusMessage = _l10n.dataTransferExportSuccess(savedPath);
          _exportStatusIsError = false;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _exportStatusMessage = _l10n.dataTransferExportFailed(error.toString());
        _exportStatusIsError = true;
      });
    }
  }

  Future<void> _pickImportArchive() async {
    if (_importing) return;
    setState(() {
      _importErrorMessage = null;
      _importSummary = null;
    });
    try {
      final result = await ref
          .read(dataTransferServiceProvider)
          .pickAndInspectArchive(rootDirectory: _rootDirectory);
      if (!mounted || result == null) return;
      setState(() {
        _loadedArchiveName = result.fileName;
        _importBundle = result.bundle;
        _importSelection = result.bundle.selectAll();
      });
    } on ArchiveValidationException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadedArchiveName = null;
        _importBundle = null;
        _importSelection = const DataTransferSelection();
        _importErrorMessage = _l10n.dataTransferArchiveInvalid(
          DataTransferL10n.validationErrorMessage(error, _l10n),
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadedArchiveName = null;
        _importBundle = null;
        _importSelection = const DataTransferSelection();
        _importErrorMessage = _l10n.dataTransferArchiveInvalid(
          error.toString(),
        );
      });
    }
  }

  Future<ConflictDecision> _promptConflict(ImportConflict conflict) async {
    final l10n = _l10n;
    final choice = await showDialog<ConflictDecision>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ConflictResolutionDialog(conflict: conflict, l10n: l10n),
    );
    return choice ?? ConflictDecision.cancel;
  }

  Future<void> _runImport() async {
    final bundle = _importBundle;
    if (bundle == null || _importSelection.isEmpty || _importing) return;
    setState(() {
      _importing = true;
      _importErrorMessage = null;
      _importSummary = null;
    });
    try {
      final summary = await ref
          .read(dataTransferServiceProvider)
          .executeImport(
            bundle: bundle,
            selection: _importSelection,
            resolveConflict: _promptConflict,
            rootDirectory: _rootDirectory,
          );
      if (!mounted) return;
      if (!summary.cancelled) {
        ref.invalidate(appThemeProvider);
        ref.invalidate(metadataPreferencesControllerProvider);
        ref.invalidate(autoScrollableTextProvider);
        ref.invalidate(pedalBindingsProvider);
        await ref.read(songChartsControllerProvider.notifier).initialize();
        await ref
            .read(gigsControllerProvider.notifier)
            .loadGigs(rootDirectory: _rootDirectory);
        ref.read(dataTransferImportRevisionProvider.notifier).bump();
        await _loadExportData();
      }
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importSummary = summary;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importErrorMessage = _l10n.dataTransferImportFailed(error.toString());
      });
    }
  }

  String _categoryTitle(DataTransferCategory category) {
    final l10n = _l10n;
    switch (category) {
      case DataTransferCategory.gigs:
        return l10n.dataTransferCategoryGigs;
      case DataTransferCategory.favorites:
        return l10n.dataTransferCategoryFavorites;
      case DataTransferCategory.customTunings:
        return l10n.dataTransferCategoryCustomTunings;
      case DataTransferCategory.customLicks:
        return l10n.dataTransferCategoryCustomLicks;
      case DataTransferCategory.customDirectives:
        return l10n.dataTransferCategoryDirectives;
      case DataTransferCategory.customDiscoverySources:
        return l10n.dataTransferCategoryDiscoverySources;
      case DataTransferCategory.settings:
        return l10n.dataTransferCategorySettings;
      case DataTransferCategory.songs:
        return l10n.dataTransferCategorySongs;
    }
  }

  List<({String key, String label, String? subtitle})> _itemsForCategory(
    DataTransferCategory category,
    DataTransferBundle bundle,
  ) {
    final l10n = _l10n;
    switch (category) {
      case DataTransferCategory.gigs:
        return bundle.gigs
            .map(
              (gig) => (
                key: gig.id,
                label: gig.title,
                subtitle: l10n.dataTransferSetCount(gig.sets.length),
              ),
            )
            .toList(growable: false);
      case DataTransferCategory.favorites:
        return bundle.favorites
            .map(
              (chart) => (
                key: DataTransferBundle.favoriteKey(chart),
                label:
                    '${chart.chordName} (${localizedInstrumentName(l10n, chart.instrument)})',
                subtitle: chart.voicingName,
              ),
            )
            .toList(growable: false);
      case DataTransferCategory.customTunings:
        return bundle.customTunings
            .map((tuning) {
              final instrument = ChordInstrument.tryFromId(tuning.instrumentId);
              final instrumentLabel = instrument != null
                  ? localizedInstrumentName(l10n, instrument)
                  : tuning.instrumentId;
              return (
                key: tuning.id,
                label: '${tuning.name} ($instrumentLabel)',
                subtitle: tuning.displayNotesWithOctaves,
              );
            })
            .toList(growable: false);
      case DataTransferCategory.customLicks:
        return bundle.customLicks
            .map(
              (lick) => (
                key: lick.id,
                label: lick.title,
                subtitle: '${lick.defaultKey} • ${lick.tempoBpm} BPM',
              ),
            )
            .toList(growable: false);
      case DataTransferCategory.customDirectives:
        return bundle.customDirectives
            .map((name) => (key: name, label: '{$name}', subtitle: null))
            .toList(growable: false);
      case DataTransferCategory.customDiscoverySources:
        return bundle.customDiscoverySources
            .map(
              (source) => (
                key: source.id,
                label: source.name,
                subtitle: source.url,
              ),
            )
            .toList(growable: false);
      case DataTransferCategory.settings:
        return <({String key, String label, String? subtitle})>[
          ...bundle.settings.entries.map(
            (entry) => (
              key: entry.key,
              label: DataTransferL10n.settingLabel(entry.key, l10n),
              subtitle: DataTransferL10n.settingValueSummary(
                entry.key,
                entry.value,
                l10n,
              ),
            ),
          ),
          if (bundle.customEditorChords.isNotEmpty)
            (
              key: DataTransferBundle.customEditorChordsSettingKey,
              label: DataTransferL10n.settingLabel(
                DataTransferBundle.customEditorChordsSettingKey,
                l10n,
              ),
              subtitle: bundle.customEditorChords.join(', '),
            ),
        ];
      case DataTransferCategory.songs:
        return bundle.songs
            .map(
              (song) => (
                key: song.relativePath,
                label: song.relativePath,
                subtitle: l10n.dataTransferByteCount(song.bytes.length),
              ),
            )
            .toList(growable: false);
    }
  }

  bool _isItemSelected(
    DataTransferSelection selection,
    DataTransferCategory category,
    String key,
  ) {
    switch (category) {
      case DataTransferCategory.gigs:
        return selection.gigIds.contains(key);
      case DataTransferCategory.favorites:
        return selection.favoriteKeys.contains(key);
      case DataTransferCategory.customTunings:
        return selection.customTuningIds.contains(key);
      case DataTransferCategory.customLicks:
        return selection.customLickIds.contains(key);
      case DataTransferCategory.customDirectives:
        return selection.customDirectives.contains(key);
      case DataTransferCategory.customDiscoverySources:
        return selection.customDiscoverySourceIds.contains(key);
      case DataTransferCategory.settings:
        return selection.settingKeys.contains(key);
      case DataTransferCategory.songs:
        return selection.songRelativePaths.contains(key);
    }
  }

  Widget _buildSelectionTree({
    required String prefix,
    required DataTransferBundle bundle,
    required DataTransferSelection selection,
    required ValueChanged<DataTransferSelection> onChanged,
  }) {
    final l10n = _l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              key: ValueKey<String>('${prefix}_select_all'),
              onPressed: () => onChanged(bundle.selectAll()),
              child: Text(l10n.dataTransferSelectAll),
            ),
            TextButton(
              key: ValueKey<String>('${prefix}_clear_all'),
              onPressed: () => onChanged(const DataTransferSelection()),
              child: Text(l10n.dataTransferClearAll),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...DataTransferCategory.values.map((category) {
          final items = _itemsForCategory(category, bundle);
          final triState = selection.triStateForCategory(category, bundle);
          final selectedCount = selection.selectedCountForCategory(category);
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ExpansionTile(
              key: ValueKey<String>('${prefix}_category_tile_${category.id}'),
              shape: const Border(),
              collapsedShape: const Border(),
              leading: Checkbox(
                key: ValueKey<String>(
                  '${prefix}_category_checkbox_${category.id}',
                ),
                tristate: true,
                value: triState,
                onChanged: items.isEmpty
                    ? null
                    : (value) {
                        final selectAll = value ?? false;
                        onChanged(
                          selection.toggleCategory(category, bundle, selectAll),
                        );
                      },
              ),
              title: Text(
                '${_categoryTitle(category)} ($selectedCount/${items.length})',
              ),
              children: items.isEmpty
                  ? <Widget>[
                      ListTile(
                        dense: true,
                        title: Text(l10n.dataTransferNoItems),
                      ),
                    ]
                  : items
                        .map(
                          (item) => CheckboxListTile(
                            key: ValueKey<String>(
                              '${prefix}_item_${category.id}_${item.key}',
                            ),
                            dense: true,
                            value: _isItemSelected(
                              selection,
                              category,
                              item.key,
                            ),
                            title: Text(item.label),
                            subtitle: item.subtitle == null
                                ? null
                                : Text(
                                    item.subtitle!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                            onChanged: (checked) => onChanged(
                              selection.toggleItem(
                                category,
                                item.key,
                                checked == true,
                              ),
                            ),
                          ),
                        )
                        .toList(growable: false),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildExportTab() {
    final l10n = _l10n;
    final theme = Theme.of(context);
    if (_loadingExport) {
      return const Center(child: CircularProgressIndicator());
    }
    final snapshot = _exportSnapshot;
    final selectedCount = _exportSelection.totalSelectedCount;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (_rootDirectory == null || _rootDirectory!.trim().isEmpty)
                Card(
                  color: theme.colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(l10n.dataTransferNoLibraryWarning),
                  ),
                ),
              if (_exporting) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(
                  key: ValueKey<String>('data_transfer_export_progress'),
                ),
              ],
              if (_exportStatusMessage != null)
                Card(
                  key: const ValueKey<String>('data_transfer_export_status'),
                  color: _exportStatusIsError
                      ? theme.colorScheme.errorContainer
                      : theme.colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      _exportStatusMessage!,
                      style: TextStyle(
                        color: _exportStatusIsError
                            ? theme.colorScheme.onErrorContainer
                            : theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              if (snapshot != null)
                _buildSelectionTree(
                  prefix: 'export',
                  bundle: snapshot,
                  selection: _exportSelection,
                  onChanged: (next) => setState(() => _exportSelection = next),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  l10n.dataTransferSelectedSummary(selectedCount),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                FilledButton.icon(
                  key: const ValueKey<String>('data_transfer_export_button'),
                  onPressed: _exporting || _exportSelection.isEmpty
                      ? null
                      : _runExport,
                  icon: const Icon(Icons.archive_outlined),
                  label: Text(l10n.dataTransferExportButton),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImportTab() {
    final l10n = _l10n;
    final theme = Theme.of(context);
    final bundle = _importBundle;
    final summary = _importSummary;
    final selectedCount = _importSelection.totalSelectedCount;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (_rootDirectory == null || _rootDirectory!.trim().isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    color: theme.colorScheme.secondaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(l10n.dataTransferNoLibraryWarning),
                    ),
                  ),
                ),
              if (bundle == null)
                Card(
                  key: const ValueKey<String>('data_transfer_import_hero'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 28,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.folder_zip_outlined,
                          size: 44,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.dataTransferImportHeroTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.dataTransferImportHeroSubtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.tonalIcon(
                          key: const ValueKey<String>(
                            'data_transfer_pick_archive_button',
                          ),
                          onPressed: _importing ? null : _pickImportArchive,
                          icon: const Icon(Icons.folder_zip_outlined),
                          label: Text(l10n.dataTransferPickArchiveButton),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.tonalIcon(
                    key: const ValueKey<String>(
                      'data_transfer_pick_archive_button',
                    ),
                    onPressed: _importing ? null : _pickImportArchive,
                    icon: const Icon(Icons.folder_zip_outlined),
                    label: Text(l10n.dataTransferPickArchiveButton),
                  ),
                ),
              if (_importing) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ],
              if (_importErrorMessage != null) ...[
                const SizedBox(height: 10),
                Card(
                  key: const ValueKey<String>('data_transfer_archive_error'),
                  color: theme.colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      _importErrorMessage!,
                      style: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              ],
              if (summary != null) ...[
                const SizedBox(height: 10),
                Card(
                  key: const ValueKey<String>('data_transfer_import_summary'),
                  color: theme.colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary.cancelled
                              ? l10n.dataTransferImportCancelled
                              : l10n.dataTransferSummaryTitle,
                          style: theme.textTheme.titleSmall,
                        ),
                        if (!summary.cancelled) ...[
                          const SizedBox(height: 4),
                          Text(
                            l10n.dataTransferSummaryCounts(
                              summary.importedCount,
                              summary.overwrittenCount,
                              summary.skippedCount,
                            ),
                          ),
                          if (summary.identicalSongsSkipped > 0) ...[
                            const SizedBox(height: 4),
                            Text(
                              l10n.dataTransferSummaryIdenticalSongs(
                                summary.identicalSongsSkipped,
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              if (bundle != null) ...[
                const SizedBox(height: 10),
                Text(
                  l10n.dataTransferArchiveLoaded(
                    _loadedArchiveName ?? 'backup.zip',
                    bundle.manifest.schemaVersion,
                  ),
                  style: theme.textTheme.titleSmall,
                ),
                if (bundle.warnings.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Card(
                    key: const ValueKey<String>('data_transfer_warnings_card'),
                    color: theme.colorScheme.secondaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.dataTransferWarningsHeading(
                              bundle.warnings.length,
                            ),
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          ...bundle.warnings.map(
                            (warning) => Text('• $warning'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                _buildSelectionTree(
                  prefix: 'import',
                  bundle: bundle,
                  selection: _importSelection,
                  onChanged: (next) => setState(() => _importSelection = next),
                ),
              ],
            ],
          ),
        ),
        if (bundle != null) ...[
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Text(
                    l10n.dataTransferSelectedSummary(selectedCount),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  FilledButton.icon(
                    key: const ValueKey<String>('data_transfer_import_button'),
                    onPressed: _importing || _importSelection.isEmpty
                        ? null
                        : _runImport,
                    icon: const Icon(Icons.unarchive_outlined),
                    label: Text(l10n.dataTransferImportButton),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final isBusy = _exporting || _importing;
    return PopScope(
      canPop: !isBusy,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (!isBusy) {
              Navigator.of(context).pop();
            }
          },
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              title: Text(l10n.dataTransferTitle),
              bottom: TabBar(
                controller: _tabController,
                tabs: [
                  Tab(
                    key: const ValueKey<String>('data_transfer_export_tab'),
                    text: l10n.dataTransferExportTab,
                  ),
                  Tab(
                    key: const ValueKey<String>('data_transfer_import_tab'),
                    text: l10n.dataTransferImportTab,
                  ),
                ],
              ),
            ),
            body: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: TabBarView(
                    controller: _tabController,
                    children: [_buildExportTab(), _buildImportTab()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
