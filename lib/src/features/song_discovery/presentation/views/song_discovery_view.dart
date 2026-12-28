import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/theme/app_typography.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/song_text_renderer.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_service.dart';
import 'package:bandmole/src/features/song_discovery/presentation/providers/discovery_providers.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Optional route payload passing the active library root and existing
/// subfolders from [MainView] into `/discover`.
class SongDiscoveryRequest {
  const SongDiscoveryRequest({
    this.rootDirectory,
    this.existingSubfolders = const <String>[],
  });

  final String? rootDirectory;
  final List<String> existingSubfolders;
}

/// Optional follow-up action chosen after importing a song on `/discover`.
enum SongDiscoveryFollowUp { openSong, openEditor }

/// Outcome returned when closing `/discover` after importing a song.
class SongDiscoveryOutcome {
  const SongDiscoveryOutcome({
    required this.importedFile,
    required this.action,
  });

  final SongFile importedFile;
  final SongDiscoveryFollowUp action;
}

enum _OverwriteChoice { overwrite, rename, cancel }

class SongDiscoveryView extends ConsumerStatefulWidget {
  const SongDiscoveryView({
    super.key,
    this.request = const SongDiscoveryRequest(),
  });

  final SongDiscoveryRequest request;

  @override
  ConsumerState<SongDiscoveryView> createState() => _SongDiscoveryViewState();
}

class _SongDiscoveryViewState extends ConsumerState<SongDiscoveryView> {
  static const String _rootFolderSentinel = '__root__';
  static const String _newFolderSentinel = '__new__';

  final TextEditingController _keywordController = TextEditingController();
  final TextEditingController _artistController = TextEditingController();
  final TextEditingController _fileNameController = TextEditingController();
  final TextEditingController _newSubfolderController = TextEditingController();
  final FocusNode _keywordFocusNode = FocusNode();
  final FocusNode _fileNameFocusNode = FocusNode();

  String _selectedInstrument = 'any';
  DiscoverySourceType? _sourceFilter;
  String _selectedSubfolder = _rootFolderSentinel;

  bool _searching = false;
  bool _hasSearched = false;
  bool _loadingPreview = false;
  bool _importing = false;
  bool _showRawPreview = false;
  bool _cleanPortability = true;
  bool _usedOfflineCache = false;
  bool _corsBlocked = false;
  bool _didImport = false;
  int _searchRequestId = 0;
  int _previewRequestId = 0;

  final Set<String> _createdSubfolders = <String>{};
  String? _cachedFormattedText;
  String? _cachedFormattedInstrument;
  SongFormattingResult? _cachedFormattedSong;

  List<DiscoveryCandidate> _candidates = const <DiscoveryCandidate>[];
  List<String> _warnings = const <String>[];
  DiscoveryCandidate? _selectedCandidate;
  DiscoveryPreviewContent? _preview;
  String? _searchError;
  String? _previewError;
  String? _importError;
  SongFile? _lastImportedFile;

  AppLocalizations get _l10n =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      EnglishAppLocalizations();

  @override
  void dispose() {
    _keywordController.dispose();
    _artistController.dispose();
    _fileNameController.dispose();
    _newSubfolderController.dispose();
    _keywordFocusNode.dispose();
    _fileNameFocusNode.dispose();
    super.dispose();
  }

  Future<void> _runSearch({bool forceRefresh = false}) async {
    final requestId = ++_searchRequestId;
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final result = await ref
          .read(discoveryServiceProvider)
          .search(
            DiscoverySearchQuery(
              keyword: _keywordController.text,
              artist: _artistController.text,
              instrument: _selectedInstrument,
              sourceFilter: _sourceFilter,
            ),
            forceRefresh: forceRefresh,
          );
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _searching = false;
        _hasSearched = true;
        _candidates = result.candidates;
        _warnings = result.warnings;
        _usedOfflineCache = result.usedOfflineCache;
        _corsBlocked = result.corsBlocked;
      });
    } catch (error) {
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _searching = false;
        _hasSearched = true;
        _searchError = _localizedErrorMessage(_l10n, error);
      });
    }
  }

  String _localizedErrorMessage(AppLocalizations l10n, Object error) {
    if (error is DiscoveryException) {
      switch (error.code) {
        case DiscoveryErrorCode.networkError:
          return l10n.discoverErrorNetwork;
        case DiscoveryErrorCode.rateLimited:
          return l10n.discoverErrorRateLimited;
        case DiscoveryErrorCode.notFound:
          return l10n.discoverErrorNotFound;
        case DiscoveryErrorCode.corsBlocked:
          return l10n.discoverErrorCors;
        case DiscoveryErrorCode.invalidPayload:
          return l10n.discoverErrorInvalidPayload;
        case DiscoveryErrorCode.invalidUrl:
          return l10n.discoverErrorInvalidUrl;
        case DiscoveryErrorCode.fileTooLarge:
          return l10n.discoverErrorFileTooLarge;
      }
    }
    return l10n.discoverErrorGeneric(error.toString());
  }

  SongFormattingResult _formattedSongFor(String text, String instrumentId) {
    if (_cachedFormattedSong != null &&
        _cachedFormattedText == text &&
        _cachedFormattedInstrument == instrumentId) {
      return _cachedFormattedSong!;
    }
    final parsed = SongFormatter.parse(text, activeInstrument: instrumentId);
    _cachedFormattedText = text;
    _cachedFormattedInstrument = instrumentId;
    _cachedFormattedSong = parsed;
    return parsed;
  }

  void _clearPreviewAndReturn() {
    _previewRequestId++;
    setState(() {
      _loadingPreview = false;
      _preview = null;
      _previewError = null;
      _selectedCandidate = null;
      _importError = null;
      _lastImportedFile = null;
    });
  }

  Future<void> _selectCandidate(DiscoveryCandidate candidate) async {
    final requestId = ++_previewRequestId;
    setState(() {
      _selectedCandidate = candidate;
      _loadingPreview = true;
      _preview = null;
      _previewError = null;
      _importError = null;
      _lastImportedFile = null;
      _fileNameController.text = DiscoveryService.suggestFileName(candidate);
    });
    try {
      final preview = await ref
          .read(discoveryServiceProvider)
          .loadPreview(candidate);
      if (!mounted || requestId != _previewRequestId) return;
      setState(() {
        _loadingPreview = false;
        _preview = preview;
        _cleanPortability = preview.hasPortabilityIssues;
      });
    } catch (error) {
      if (!mounted || requestId != _previewRequestId) return;
      setState(() {
        _loadingPreview = false;
        _previewError = _localizedErrorMessage(_l10n, error);
      });
    }
  }

  Future<void> _openImportUrlDialog() async {
    final l10n = _l10n;
    final submitted = await showDialog<String>(
      context: context,
      builder: (_) => _ImportUrlDialog(l10n: l10n),
    );
    if (!mounted || submitted == null || submitted.isEmpty) return;

    final requestId = ++_previewRequestId;
    setState(() {
      _selectedCandidate = null;
      _loadingPreview = true;
      _preview = null;
      _previewError = null;
      _importError = null;
      _lastImportedFile = null;
    });
    try {
      final preview = await ref
          .read(discoveryServiceProvider)
          .loadDirectUrlPreview(submitted);
      if (!mounted || requestId != _previewRequestId) return;
      setState(() {
        _loadingPreview = false;
        _selectedCandidate = preview.candidate;
        _preview = preview;
        _cleanPortability = preview.hasPortabilityIssues;
        _fileNameController.text = DiscoveryService.suggestFileName(
          preview.candidate,
        );
      });
    } catch (error) {
      if (!mounted || requestId != _previewRequestId) return;
      setState(() {
        _loadingPreview = false;
        _previewError = _localizedErrorMessage(_l10n, error);
      });
    }
  }

  Future<void> _importPreview({bool overwrite = false}) async {
    final preview = _preview;
    final rootDir = widget.request.rootDirectory;
    if (preview == null || rootDir == null || _importing) return;

    final subfolder = _selectedSubfolder == _rootFolderSentinel
        ? ''
        : (_selectedSubfolder == _newFolderSentinel
              ? _newSubfolderController.text
              : _selectedSubfolder);

    setState(() {
      _importing = true;
      _importError = null;
    });

    try {
      final saved = await ref
          .read(discoveryServiceProvider)
          .importSong(
            rootDirectory: rootDir,
            subfolder: subfolder,
            fileName: _fileNameController.text,
            preview: preview,
            applyPortabilityCleanup: _cleanPortability,
            overwrite: overwrite,
          );
      if (!mounted) return;
      final normalizedCreated = subfolder.trim().isEmpty
          ? ''
          : DiscoveryService.normalizeSubfolder(subfolder);
      setState(() {
        _importing = false;
        _didImport = true;
        _lastImportedFile = saved;
        if (normalizedCreated.isNotEmpty) {
          _createdSubfolders.add(normalizedCreated);
          _selectedSubfolder = normalizedCreated;
        }
      });
    } on ChordProSaveException catch (error) {
      if (!mounted) return;
      if (error.code == ChordProSaveErrorCode.fileAlreadyExists && !overwrite) {
        setState(() => _importing = false);
        final l10n = _l10n;
        final choice = await showDialog<_OverwriteChoice>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            key: const ValueKey<String>('discover_overwrite_dialog'),
            title: Text(l10n.discoverOverwriteTitle),
            content: Text(
              l10n.discoverOverwriteMessage(
                error.targetPath ?? _fileNameController.text,
              ),
            ),
            actions: [
              TextButton(
                key: const ValueKey<String>('discover_overwrite_cancel'),
                onPressed: () =>
                    Navigator.of(dialogContext).pop(_OverwriteChoice.cancel),
                child: Text(l10n.cancel),
              ),
              OutlinedButton(
                key: const ValueKey<String>('discover_overwrite_rename'),
                onPressed: () =>
                    Navigator.of(dialogContext).pop(_OverwriteChoice.rename),
                child: Text(l10n.discoverRenameAction),
              ),
              FilledButton(
                key: const ValueKey<String>('discover_overwrite_confirm'),
                onPressed: () =>
                    Navigator.of(dialogContext).pop(_OverwriteChoice.overwrite),
                child: Text(l10n.discoverOverwriteAction),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (choice == _OverwriteChoice.overwrite) {
          await _importPreview(overwrite: true);
        } else if (choice == _OverwriteChoice.rename) {
          _fileNameFocusNode.requestFocus();
        }
        return;
      }
      setState(() {
        _importing = false;
        _importError = _l10n.discoverImportFailed(error.toString());
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importError = _l10n.discoverImportFailed(error.toString());
      });
    }
  }

  Future<void> _copyUrl(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(_l10n.discoverCopiedSourceUrl)));
  }

  String _instrumentLabel(AppLocalizations l10n, String id) {
    switch (id) {
      case 'guitar':
        return l10n.chartsInstrumentGuitar;
      case 'ukulele':
        return l10n.chartsInstrumentUkulele;
      case 'baritone':
        return l10n.chartsInstrumentBaritoneUkulele;
      case 'bass':
        return l10n.chartsInstrumentBass;
      case 'mandolin':
        return l10n.chartsInstrumentMandolin;
      case 'banjo':
        return l10n.chartsInstrumentBanjo5;
      default:
        return l10n.discoverInstrumentAny;
    }
  }

  String _sourceLabel(AppLocalizations l10n, DiscoverySourceType? type) {
    switch (type) {
      case null:
        return l10n.discoverSourceAll;
      case DiscoverySourceType.ozbcoz:
        return l10n.discoverSourceOzbcoz;
      case DiscoverySourceType.github:
        return l10n.discoverSourceGithub;
      case DiscoverySourceType.custom:
        return l10n.discoverSourceCustom;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final chartsState = ref.watch(songChartsControllerProvider);
    final availableFolders =
        <String>{
          ...widget.request.existingSubfolders.where((f) => f.trim().isNotEmpty),
          ..._createdSubfolders,
        }.toList()..sort();

    return PopScope<SongDiscoveryOutcome>(
      canPop: !_importing,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && _didImport && result == null) {
          ref.read(dataTransferImportRevisionProvider.notifier).bump();
        }
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (!_importing) {
              Navigator.of(context).maybePop();
            }
          },
          const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
            _keywordFocusNode.requestFocus();
          },
          const SingleActivator(LogicalKeyboardKey.keyF, meta: true): () {
            _keywordFocusNode.requestFocus();
          },
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
          appBar: AppBar(
            title: Text(l10n.discoverTitle),
            actions: [
              TextButton.icon(
                key: const ValueKey<String>('discover_import_url_button'),
                onPressed: _openImportUrlDialog,
                icon: const Icon(Icons.link, size: 18),
                label: Text(l10n.discoverImportUrlAction),
              ),
              IconButton(
                key: const ValueKey<String>('discover_refresh_button'),
                tooltip: l10n.discoverRefreshTooltip,
                icon: const Icon(Icons.refresh),
                onPressed: _searching
                    ? null
                    : () => _runSearch(forceRefresh: true),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 960;
                final showNarrowPreview =
                    !isWide &&
                    (_loadingPreview ||
                        _preview != null ||
                        _previewError != null);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!showNarrowPreview) _buildSearchBar(l10n, theme, cs),
                    if (_usedOfflineCache || _corsBlocked || _warnings.isNotEmpty)
                      _buildStatusBanners(l10n, theme, cs),
                    if (_searchError != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                        child: Text(
                          _searchError!,
                          key: const ValueKey<String>('discover_search_error'),
                          style: TextStyle(color: cs.error),
                        ),
                      ),
                    Expanded(
                      child: isWide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(
                                  width: (constraints.maxWidth * 0.38).clamp(
                                    320.0,
                                    480.0,
                                  ),
                                  child: _buildCandidateList(l10n, theme, cs),
                                ),
                                VerticalDivider(
                                  width: 1,
                                  color: cs.outlineVariant,
                                ),
                                Expanded(
                                  child: _buildPreviewAndImportPane(
                                    l10n: l10n,
                                    theme: theme,
                                    cs: cs,
                                    chartsState: chartsState,
                                    availableFolders: availableFolders,
                                    showBackButton: false,
                                  ),
                                ),
                              ],
                            )
                          : (showNarrowPreview
                                ? _buildPreviewAndImportPane(
                                    l10n: l10n,
                                    theme: theme,
                                    cs: cs,
                                    chartsState: chartsState,
                                    availableFolders: availableFolders,
                                    showBackButton: true,
                                  )
                                : _buildCandidateList(l10n, theme, cs)),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildSearchBar(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme cs,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 240,
            child: TextField(
              key: const ValueKey<String>('discover_keyword_input'),
              controller: _keywordController,
              focusNode: _keywordFocusNode,
              onSubmitted: (_) => _runSearch(),
              decoration: InputDecoration(
                hintText: l10n.discoverKeywordHint,
                prefixIcon: const Icon(Icons.search, size: 18),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          SizedBox(
            width: 190,
            child: TextField(
              key: const ValueKey<String>('discover_artist_input'),
              controller: _artistController,
              onSubmitted: (_) => _runSearch(),
              decoration: InputDecoration(
                hintText: l10n.discoverArtistHint,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          SizedBox(
            width: 170,
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: l10n.discoverInstrumentLabel,
                border: const OutlineInputBorder(),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  key: const ValueKey<String>('discover_instrument_dropdown'),
                  value: _selectedInstrument,
                  isDense: true,
                  isExpanded: true,
                  items: DiscoveryService.supportedInstruments
                      .map(
                        (id) => DropdownMenuItem<String>(
                          value: id,
                          child: Text(
                            _instrumentLabel(l10n, id),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    if (value != null && value != _selectedInstrument) {
                      setState(() => _selectedInstrument = value);
                      if (_hasSearched) {
                        _runSearch();
                      }
                    }
                  },
                ),
              ),
            ),
          ),
          SizedBox(
            width: 195,
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: l10n.discoverSourceLabel,
                border: const OutlineInputBorder(),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<DiscoverySourceType?>(
                  key: const ValueKey<String>('discover_source_dropdown'),
                  value: _sourceFilter,
                  isDense: true,
                  isExpanded: true,
                  items: <DropdownMenuItem<DiscoverySourceType?>>[
                    DropdownMenuItem<DiscoverySourceType?>(
                      value: null,
                      child: Text(
                        _sourceLabel(l10n, null),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    for (final type in DiscoverySourceType.values)
                      DropdownMenuItem<DiscoverySourceType?>(
                        value: type,
                        child: Text(
                          _sourceLabel(l10n, type),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != _sourceFilter) {
                      setState(() => _sourceFilter = value);
                      if (_hasSearched) {
                        _runSearch();
                      }
                    }
                  },
                ),
              ),
            ),
          ),
          FilledButton.icon(
            key: const ValueKey<String>('discover_search_button'),
            onPressed: _searching ? null : () => _runSearch(),
            icon: _searching
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.travel_explore, size: 18),
            label: Text(l10n.discoverSearchAction),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanners(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme cs,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_usedOfflineCache)
            Container(
              key: const ValueKey<String>('discover_offline_banner'),
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.cloud_off_outlined,
                    size: 16,
                    color: cs.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.discoverOfflineCacheNotice,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_corsBlocked || (kIsWeb && _warnings.isNotEmpty))
            Container(
              key: const ValueKey<String>('discover_cors_banner'),
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: cs.tertiaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: cs.onTertiaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.discoverWebCorsNotice,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onTertiaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_warnings.isNotEmpty)
            Text(
              _warnings.join(' · '),
              key: const ValueKey<String>('discover_warnings_text'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCandidateList(
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme cs,
  ) {
    if (!_hasSearched && !_searching) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.discoverEmptyPrompt,
            key: const ValueKey<String>('discover_empty_prompt'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    if (_candidates.isEmpty && !_searching) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.discoverNoResults,
            key: const ValueKey<String>('discover_no_results'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
          child: Text(
            l10n.discoverCandidatesCount(_candidates.length),
            key: const ValueKey<String>('discover_candidates_count'),
            style: theme.textTheme.labelMedium?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            itemCount: _candidates.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final item = _candidates[index];
              final selected = _selectedCandidate?.id == item.id;
              return Card(
                key: ValueKey<String>('discover_candidate_$index'),
                color: selected ? cs.primaryContainer : null,
                child: ListTile(
                  dense: true,
                  title: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.artist.isNotEmpty)
                        Text(
                          item.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _Badge(label: item.sourceName),
                          _Badge(
                            label: _instrumentLabel(l10n, item.instrument),
                          ),
                          _Badge(label: item.format),
                        ],
                      ),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () => _selectCandidate(item),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewAndImportPane({
    required AppLocalizations l10n,
    required ThemeData theme,
    required ColorScheme cs,
    required SongChartsState chartsState,
    required List<String> availableFolders,
    required bool showBackButton,
  }) {
    if (_loadingPreview) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_previewError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _previewError!,
                key: const ValueKey<String>('discover_preview_error'),
                style: TextStyle(color: cs.error),
                textAlign: TextAlign.center,
              ),
              if (showBackButton) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _clearPreviewAndReturn,
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: Text(l10n.discoverBackToResults),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final preview = _preview;
    if (preview == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.discoverSelectCandidatePrompt,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final effectiveText = preview.textForImport(
      applyCleanup: _cleanPortability,
    );
    final formatted = _formattedSongFor(
      effectiveText,
      chartsState.instrument.id,
    );
    final hasRoot = widget.request.rootDirectory != null;

    return ListView(
      key: const ValueKey<String>('discover_preview_pane'),
      padding: const EdgeInsets.all(12),
      children: [
        if (showBackButton) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const ValueKey<String>('discover_back_to_results'),
              onPressed: _clearPreviewAndReturn,
              icon: const Icon(Icons.arrow_back, size: 18),
              label: Text(l10n.discoverBackToResults),
            ),
          ),
          const SizedBox(height: 4),
        ],
        // Attribution + Preview mode toggle
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  preview.candidate.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  l10n.discoverSourceAttribution(preview.candidate.sourceName),
                  key: const ValueKey<String>('discover_attribution_text'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                if (preview.candidate.licenseNote != null)
                  Text(
                    preview.candidate.licenseNote!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceChip(
                  key: const ValueKey<String>('discover_preview_formatted'),
                  label: Text(l10n.discoverPreviewFormatted),
                  selected: !_showRawPreview,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _showRawPreview = false),
                ),
                ChoiceChip(
                  key: const ValueKey<String>('discover_preview_raw'),
                  label: Text(l10n.discoverPreviewRaw),
                  selected: _showRawPreview,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _showRawPreview = true),
                ),
                IconButton(
                  key: const ValueKey<String>('discover_copy_url_button'),
                  tooltip: l10n.discoverCopySourceUrl,
                  icon: const Icon(Icons.copy, size: 18),
                  onPressed: () => _copyUrl(
                    preview.candidate.pageUrl ?? preview.candidate.downloadUrl,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Phase 1 character portability hygiene check
        if (preview.hasPortabilityIssues) ...[
          Card(
            key: const ValueKey<String>('discover_hygiene_card'),
            color: cs.secondaryContainer,
            child: CheckboxListTile(
              key: const ValueKey<String>('discover_clean_checkbox'),
              dense: true,
              value: _cleanPortability,
              onChanged: (value) =>
                  setState(() => _cleanPortability = value ?? true),
              title: Text(l10n.discoverCleanOnImport),
              subtitle: Text(
                l10n.discoverPortabilityIssuesFound(
                  preview.compatibilityReport.issues.length,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],

        // Import controls card
        Card(
          key: const ValueKey<String>('discover_import_card'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!hasRoot)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      l10n.discoverNoLibraryNotice,
                      key: const ValueKey<String>('discover_no_library_notice'),
                      style: TextStyle(color: cs.error),
                    ),
                  ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width: 240,
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: l10n.discoverDestinationFolder,
                          border: const OutlineInputBorder(),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            key: const ValueKey<String>(
                              'discover_folder_dropdown',
                            ),
                            value:
                                _selectedSubfolder == _rootFolderSentinel ||
                                    _selectedSubfolder == _newFolderSentinel ||
                                    availableFolders.contains(
                                      _selectedSubfolder,
                                    )
                                ? _selectedSubfolder
                                : _rootFolderSentinel,
                            isDense: true,
                            isExpanded: true,
                            items: <DropdownMenuItem<String>>[
                              DropdownMenuItem<String>(
                                value: _rootFolderSentinel,
                                child: Text(
                                  l10n.discoverLibraryRootOption,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              for (final folder in availableFolders)
                                DropdownMenuItem<String>(
                                  value: folder,
                                  child: Text(
                                    folder,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              DropdownMenuItem<String>(
                                value: _newFolderSentinel,
                                child: Text(
                                  l10n.discoverNewSubfolderOption,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _selectedSubfolder = value);
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                    if (_selectedSubfolder == _newFolderSentinel)
                      SizedBox(
                        width: 220,
                        child: TextField(
                          key: const ValueKey<String>(
                            'discover_new_subfolder_input',
                          ),
                          controller: _newSubfolderController,
                          decoration: InputDecoration(
                            labelText: l10n.discoverNewSubfolderLabel,
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    SizedBox(
                      width: 260,
                      child: TextField(
                        key: const ValueKey<String>('discover_filename_input'),
                        controller: _fileNameController,
                        focusNode: _fileNameFocusNode,
                        decoration: InputDecoration(
                          labelText: l10n.discoverFilenameLabel,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_importError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _importError!,
                    key: const ValueKey<String>('discover_import_error'),
                    style: TextStyle(color: cs.error),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      key: const ValueKey<String>('discover_import_button'),
                      onPressed: (!hasRoot || _importing)
                          ? null
                          : () => _importPreview(),
                      icon: _importing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_done, size: 18),
                      label: Text(l10n.discoverImportButton),
                    ),
                    if (_lastImportedFile != null) ...[
                      Text(
                        l10n.discoverImportSuccess(
                          _lastImportedFile!.namePath,
                        ),
                        key: const ValueKey<String>('discover_import_success'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      OutlinedButton.icon(
                        key: const ValueKey<String>('discover_open_song_button'),
                        onPressed: () => Navigator.of(context).pop(
                          SongDiscoveryOutcome(
                            importedFile: _lastImportedFile!,
                            action: SongDiscoveryFollowUp.openSong,
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow, size: 18),
                        label: Text(l10n.discoverOpenSongAction),
                      ),
                      OutlinedButton.icon(
                        key: const ValueKey<String>(
                          'discover_open_editor_button',
                        ),
                        onPressed: () => Navigator.of(context).pop(
                          SongDiscoveryOutcome(
                            importedFile: _lastImportedFile!,
                            action: SongDiscoveryFollowUp.openEditor,
                          ),
                        ),
                        icon: const Icon(Icons.edit_note, size: 18),
                        label: Text(l10n.discoverOpenEditorAction),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Formatted or Raw ChordPro Preview
        Card(
          key: const ValueKey<String>('discover_song_preview_card'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _showRawPreview
                ? SelectableText(
                    effectiveText,
                    key: const ValueKey<String>('discover_raw_preview_text'),
                    style: AppTypography.monospaceStyle(fontSize: 13),
                  )
                : SongTextRenderer(
                    song: formatted,
                    fontSize: 15,
                    leftHanded: chartsState.leftHanded,
                    allowMultiColumnLayout: false,
                  ),
          ),
        ),
      ],
    );
  }
}

class _ImportUrlDialog extends StatefulWidget {
  const _ImportUrlDialog({required this.l10n});

  final AppLocalizations l10n;

  @override
  State<_ImportUrlDialog> createState() => _ImportUrlDialogState();
}

class _ImportUrlDialogState extends State<_ImportUrlDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return AlertDialog(
      key: const ValueKey<String>('discover_import_url_dialog'),
      title: Text(l10n.discoverImportUrlDialogTitle),
      content: TextField(
        key: const ValueKey<String>('discover_import_url_input'),
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          hintText: l10n.discoverImportUrlHint,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey<String>('discover_import_url_confirm'),
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(l10n.discoverFetchAction),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: cs.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
