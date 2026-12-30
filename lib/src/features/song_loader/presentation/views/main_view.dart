import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/core/providers/pdf_file_saver_provider.dart';
import 'package:bandmole/src/core/widgets/bandmole_splash_screen.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/text_compatibility_scanner.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_song_store_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart';
import 'package:bandmole/src/features/data_transfer/domain/bandmole_pdf_exporter.dart';
import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/song_transpose_provider.dart';

import 'package:bandmole/src/features/lyrics_scroller/presentation/views/song_view.dart';
import 'package:bandmole/src/features/metadata/presentation/views/metadata_review_view.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/app_themes_provider.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_path_utils.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_file_deleter_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_directory_picker_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_scanner_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_loader_controller.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/web_song_library_store_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/widgets/song_loader_effects_listener.dart';
import 'package:bandmole/src/navigation/app_routes.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:bandmole/src/features/song_discovery/presentation/views/song_discovery_view.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_group_utils.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gigs_controller.dart';
import 'package:bandmole/src/features/song_groups/presentation/song_group_error_localizer.dart';
import 'package:bandmole/src/features/song_groups/presentation/views/gigs_panel_view.dart';

typedef SongLibraryDirectoryPicker = Future<String?> Function();

class MainView extends ConsumerStatefulWidget {
  const MainView({super.key, this.directoryPicker});

  final SongLibraryDirectoryPicker? directoryPicker;

  @override
  ConsumerState<MainView> createState() => _MainViewState();
}

class _MainViewState extends ConsumerState<MainView>
    with TickerProviderStateMixin {
  static const _wideLayoutBreakpoint = 960.0;
  static const _rootDirPrefsKey = 'song_root_directory';
  static const _selectedSongPrefsKey = 'selected_song_path';
  static const _expandedFoldersPrefsKey = 'expanded_song_folders';

  String? _rootDir;
  String? _selectedSongPath;
  Song? _selectedSong;
  TextCompatibilityReport? _selectedSongCompatibilityReport;
  late final TabController _panelTabController;
  late final TabController _widePanelTabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _caseSensitiveSearch = false;
  final Set<String> _expandedFolders = <String>{};
  List<SongFile> _songs = const <SongFile>[];
  bool _isRootUnavailable = false;
  bool _isRefreshingSongs = false;
  bool _isWideLayout = false;

  AppLocalizations get _l10n =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      EnglishAppLocalizations();

  @override
  void initState() {
    super.initState();
    _panelTabController = TabController(length: 4, vsync: this);
    _widePanelTabController = TabController(length: 3, vsync: this);
    _loadPersistedState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(songChartsControllerProvider.notifier).initialize();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _panelTabController.dispose();
    _widePanelTabController.dispose();
    super.dispose();
  }

  Future<void> _openEditor({
    bool create = false,
    bool openCharacterCheckOnStart = false,
  }) async {
    final root = _rootDir;
    if (root == null) return;
    final savedFile = await context.pushNamed<SongFile>(
      AppRoutes.editor,
      extra: ChordProEditorRequest(
        rootDirectory: root,
        song: create ? null : _selectedSong,
        openCharacterCheckOnStart: openCharacterCheckOnStart,
      ),
    );
    if (!mounted || savedFile == null) return;
    await _refreshSongs();
    if (!mounted) return;
    await ref
        .read(gigsControllerProvider.notifier)
        .loadGigs(
          rootDirectory: root,
          availableRelativePaths: _songs.map(_relativeSongPath).toSet(),
        );
    if (mounted) _onSongTapped(savedFile);
  }

  Future<void> _openMetadataImport() async {
    final root = _rootDir;
    final song = _selectedSong;
    if (root == null ||
        song == null ||
        song.text == null ||
        !song.file.isChordPro) {
      return;
    }
    ScaffoldMessenger.of(context).clearSnackBars();
    final outcome = await context.pushNamed<MetadataReviewOutcome>(
      AppRoutes.metadata,
      extra: MetadataReviewRequest(
        chordProText: song.text!,
        filePath: song.file.namePath,
      ),
    );
    if (!mounted || outcome == null) return;

    final fileName = song.file.namePath
        .split(RegExp(r'[\\/]'))
        .last
        .replaceFirst(RegExp(r'\.[^.]+$'), '');
    try {
      final savedFile = await ref.read(chordProSongStoreProvider).save(
        rootDirectory: root,
        fileName: fileName,
        text: outcome.updatedChordProText,
        sourceFile: song.file,
        overwrite: true,
      );
      if (!mounted) return;
      final message = outcome.usedMusicBrainz
          ? '${_l10n.metadataAppliedMessage(outcome.appliedFieldCount)} ${_l10n.metadataAttribution}'
          : _l10n.metadataAppliedMessage(outcome.appliedFieldCount);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
      await _refreshSongs();
      if (mounted) _onSongTapped(savedFile);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(_l10n.editorSaveFailed(error.toString()))),
        );
    }
  }

  void _onSongLoaded(Song song) {
    if (song.text != null) {
      final speed = song.file.isChordPro
          ? ChordProDocument(song.text!).scrollSpeed
          : 5;
      ref.read(autoScrollableTextProvider.notifier).setScrollSpeed(speed);
    }
    final compatibilityReport = song.text == null
        ? null
        : TextCompatibilityScanner.scan(
            text: song.text!,
            rawBytes: song.rawBytes,
            isChordPro: song.file.isChordPro,
          );
    setState(() {
      _selectedSong = song;
      _selectedSongCompatibilityReport = compatibilityReport;
    });
    if (_isWideLayout) {
      _widePanelTabController.animateTo(0);
    } else {
      _panelTabController.animateTo(1);
    }
  }

  Future<void> _loadPersistedState() async {
    final settings = ref.read(appSettingsRepositoryProvider);
    final rawRootDir = await settings.getString(_rootDirPrefsKey);
    final rootDir =
        rawRootDir != null && rawRootDir.trim().isNotEmpty ? rawRootDir : null;
    final selectedSongPath = await settings.getString(_selectedSongPrefsKey);
    final expandedFolders =
        await settings.getStringList(_expandedFoldersPrefsKey) ??
        const <String>[];

    if (!mounted) {
      return;
    }

    setState(() {
      _rootDir = rootDir;
      _selectedSongPath = selectedSongPath;
      _expandedFolders.addAll(expandedFolders);
      _songs = const <SongFile>[];
      _isRootUnavailable = false;
    });
    await _refreshSongs();
  }

  Future<bool> _refreshSongs() async {
    final root = _rootDir;
    if (root == null) {
      return false;
    }
    try {
      final result = await ref.read(songLibraryScannerProvider).scan(root);
      if (mounted && root == _rootDir) {
        setState(() {
          _songs = result.songs;
          _isRootUnavailable = result.rootUnavailable;
        });
        if (result.warnings.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_l10n.libraryScanWarnings(result.warnings.length)),
            ),
          );
          return true;
        }
      }
      return false;
    } on PlatformException {
      if (mounted) {
        setState(() {
          _songs = const <SongFile>[];
          _isRootUnavailable = true;
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_l10n.libraryUnavailable)));
      }
      return true;
    }
  }

  Future<void> _handleManualRefreshLibrary() async {
    final root = _rootDir;
    if (root == null || _isRefreshingSongs) return;
    setState(() => _isRefreshingSongs = true);
    try {
      final hadWarningsOrError = await _refreshSongs();
      if (!mounted) return;
      final availableRelativePaths = _isRootUnavailable
          ? null
          : _songs.map(_relativeSongPath).toSet();
      await ref
          .read(gigsControllerProvider.notifier)
          .loadGigs(
            rootDirectory: root,
            availableRelativePaths: availableRelativePaths,
          );
      if (!mounted) return;
      final currentPath = _selectedSongPath;
      if (!_isRootUnavailable && currentPath != null) {
        final matching = _songs
            .where(
              (song) => SongGroupUtils.arePathsEqual(song.path, currentPath),
            )
            .firstOrNull;
        if (matching != null) {
          ref
              .read(songLoaderControllerProvider.notifier)
              .pickAndLoadSong(matching);
        } else {
          ref.read(songTransposeProvider.notifier).resetTranspose();
          setState(() {
            _selectedSongPath = null;
            _selectedSong = null;
            _selectedSongCompatibilityReport = null;
          });
          await _persistSelectedSong(null);
        }
      }
      if (!mounted) return;
      if (!_isRootUnavailable && !hadWarningsOrError) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(_l10n.songLibraryRefreshed(_songs.length)),
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshingSongs = false);
      }
    }
  }

  Future<void> _persistRootDir(String? rootDir) async {
    final settings = ref.read(appSettingsRepositoryProvider);
    if (rootDir == null) {
      await settings.remove(_rootDirPrefsKey);
      return;
    }
    await settings.setString(_rootDirPrefsKey, rootDir);
  }

  Future<void> _persistSelectedSong(String? path) async {
    final settings = ref.read(appSettingsRepositoryProvider);
    if (path == null) {
      await settings.remove(_selectedSongPrefsKey);
      return;
    }
    await settings.setString(_selectedSongPrefsKey, path);
  }

  Future<void> _persistExpandedFolders() async {
    final settings = ref.read(appSettingsRepositoryProvider);
    await settings.setStringList(
      _expandedFoldersPrefsKey,
      _expandedFolders.toList()..sort(),
    );
  }

  void _onFolderExpansionChanged(String path, bool expanded) {
    setState(() {
      if (expanded) {
        _expandedFolders.add(path);
      } else {
        _expandedFolders.remove(path);
      }
    });
    _persistExpandedFolders();
  }

  Future<void> _pickLibraryRoot() async {
    final String? path;
    try {
      path = await (widget.directoryPicker ?? _pickDirectoryDialog)();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(SnackBar(content: Text(_l10n.libraryUnavailable)));
      }
      return;
    }
    if (path == null) {
      return;
    }

    await _persistRootDir(path);
    if (!mounted) {
      return;
    }
    setState(() {
      _rootDir = path;
      _isRootUnavailable = false;
    });
    await _refreshSongs();
  }

  Future<String?> _pickDirectoryDialog() {
    return ref.read(songLibraryDirectoryPickerProvider)(
      title: _l10n.selectSongLibraryFolder,
      initialDirectory: _rootDir,
    );
  }

  void _onSongTapped(SongFile file, {bool fromGig = false}) {
    if (!fromGig && ref.read(gigsControllerProvider).isSetOpen) {
      return;
    }
    setState(() {
      _selectedSongPath = file.path;
    });
    if (!fromGig) {
      ref.read(gigsControllerProvider.notifier).clearActiveSong();
    }
    _persistSelectedSong(file.path);
    ref.read(songLoaderControllerProvider.notifier).pickAndLoadSong(file);
  }

  void _closeGigSet() {
    ref.read(gigsControllerProvider.notifier).closeSet();
    if (!_isWideLayout) {
      _panelTabController.animateTo(0);
    }
  }

  String _relativeSongPath(SongFile song) {
    return SongPathUtils.relativePath(
      song,
      _rootDir,
      caseInsensitive: !kIsWeb && defaultTargetPlatform == TargetPlatform.windows,
    );
  }

  _SongDirectoryNode _buildSongTree() {
    final root = _SongDirectoryNode(name: '', relativePath: '');
    for (final song in _songs) {
      final segments = _relativeSongPath(song)
          .split('/')
          .where((segment) => segment.isNotEmpty)
          .toList(growable: false);
      if (segments.isEmpty) {
        continue;
      }

      var parent = root;
      var relativeDirectory = '';
      for (final segment in segments.take(segments.length - 1)) {
        relativeDirectory = relativeDirectory.isEmpty
            ? segment
            : '$relativeDirectory/$segment';
        parent = parent.directories.putIfAbsent(
          segment,
          () => _SongDirectoryNode(
            name: segment,
            relativePath: relativeDirectory,
          ),
        );
      }
      parent.songs.add(song);
    }
    return root;
  }

  bool _matchesSearch(String name) {
    final query = _searchQuery.trim();
    if (query.isEmpty) {
      return true;
    }
    return _caseSensitiveSearch
        ? name.contains(query)
        : name.toLowerCase().contains(query.toLowerCase());
  }

  _FilteredSongDirectory? _filterSongDirectory(
    _SongDirectoryNode directory, {
    required bool inheritedMatch,
  }) {
    final queryActive = _searchQuery.trim().isNotEmpty;
    final directoryMatches = queryActive && _matchesSearch(directory.name);
    final includeAllChildren =
        inheritedMatch || !queryActive || directoryMatches;
    final matchingSongs = directory.songs
        .where(
          (song) =>
              includeAllChildren ||
              _matchesSearch(_relativeSongPath(song).split('/').last),
        )
        .toList(growable: false);
    final hasMatchingSong =
        queryActive &&
        directory.songs.any(
          (song) => _matchesSearch(_relativeSongPath(song).split('/').last),
        );
    final matchingDirectories = directory.directories.values
        .map(
          (child) =>
              _filterSongDirectory(child, inheritedMatch: includeAllChildren),
        )
        .whereType<_FilteredSongDirectory>()
        .toList(growable: false);

    if (queryActive &&
        !includeAllChildren &&
        !directoryMatches &&
        matchingSongs.isEmpty &&
        matchingDirectories.isEmpty) {
      return null;
    }

    final hasSearchMatch =
        directoryMatches ||
        hasMatchingSong ||
        matchingDirectories.any((child) => child.hasSearchMatch);

    return _FilteredSongDirectory(
      source: directory,
      songs: matchingSongs,
      directories: matchingDirectories,
      hasSearchMatch: hasSearchMatch,
      expandForSearch:
          queryActive &&
          (hasMatchingSong ||
              matchingDirectories.any((child) => child.hasSearchMatch)),
    );
  }

  Future<void> _addSongToCurrentSet(String relativePath) async {
    final gigsState = ref.read(gigsControllerProvider);
    final gig = gigsState.selectedGig;
    final set = gigsState.selectedSet;
    if (gig == null || set == null) return;

    try {
      await ref
          .read(gigsControllerProvider.notifier)
          .addSongToSet(
            gig.id,
            set.id,
            relativePath,
            rootDirectory: _rootDir,
            fileExistsCheck: _songExistsInLibrary,
          );
    } on SongGroupException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(songGroupErrorMessage(_l10n, e)),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  bool _songExistsInLibrary(String relativePath) {
    return _songs.any(
      (song) =>
          SongGroupUtils.arePathsEqual(_relativeSongPath(song), relativePath),
    );
  }

  SongFile _findSongFileByRelativePath(String relativePath) {
    final norm = SongGroupUtils.normalizePath(relativePath).toLowerCase();
    for (final song in _songs) {
      if (SongGroupUtils.normalizePath(_relativeSongPath(song)).toLowerCase() ==
          norm) {
        return song;
      }
    }
    final fullPath = _resolveFullPath(relativePath);
    return SongFile(path: fullPath, displayPath: relativePath);
  }

  String _resolveFullPath(String relativePath) {
    final root = _rootDir;
    if (root == null || root.isEmpty || root.startsWith('content://')) {
      return relativePath;
    }
    final isWindows =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
    final separator = isWindows ? '\\' : '/';
    final platformRel = isWindows
        ? relativePath.replaceAll('/', '\\')
        : relativePath.replaceAll('\\', '/');
    return root.endsWith('/') || root.endsWith('\\')
        ? '$root$platformRel'
        : '$root$separator$platformRel';
  }

  void _onSongSelectedFromGig(GigSong gigSong, int setIndex, int songIndex) {
    final songFile = _findSongFileByRelativePath(gigSong.relativePath);
    _onSongTapped(songFile, fromGig: true);
  }

  void _handleNextSongInGig() {
    final nextSong = ref
        .read(gigsControllerProvider.notifier)
        .navigateToNextSong();
    if (nextSong != null) {
      final state = ref.read(gigsControllerProvider);
      _onSongSelectedFromGig(
        nextSong,
        state.activeSetIndex ?? 0,
        state.activeSongIndex ?? 0,
      );
    }
  }

  void _handlePreviousSongInGig() {
    final prevSong = ref
        .read(gigsControllerProvider.notifier)
        .navigateToPreviousSong();
    if (prevSong != null) {
      final state = ref.read(gigsControllerProvider);
      _onSongSelectedFromGig(
        prevSong,
        state.activeSetIndex ?? 0,
        state.activeSongIndex ?? 0,
      );
    }
  }

  Widget _buildSongTile(SongFile file) {
    final isSelected = _selectedSongPath == file.path;
    final relativePath = _relativeSongPath(file);
    final gigsState = ref.watch(gigsControllerProvider);
    final selectedGig = gigsState.selectedGig;
    final setModeActive = gigsState.isSetOpen;

    final colorScheme = Theme.of(context).colorScheme;
    final tile = ListTile(
      key: ValueKey<String>('song:${file.path}'),
      contentPadding: const EdgeInsetsDirectional.only(start: 24, end: 8),
      enabled: !setModeActive,
      tileColor: isSelected ? colorScheme.secondaryContainer : null,
      leading: Icon(
        file.isChordPro ? Icons.music_note : Icons.text_snippet_outlined,
        color: isSelected ? colorScheme.onSecondaryContainer : null,
      ),
      title: Text(
        relativePath.split('/').last,
        style: isSelected
            ? TextStyle(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSecondaryContainer,
              )
            : null,
      ),
      trailing: !setModeActive
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selectedGig != null)
                  IconButton(
                    key: ValueKey<String>('add_song_btn_${file.path}'),
                    icon: const Icon(Icons.playlist_add),
                    visualDensity: VisualDensity.compact,
                    tooltip: _l10n.addToCurrentSet,
                    onPressed: () => _addSongToCurrentSet(relativePath),
                  ),
                IconButton(
                  key: ValueKey<String>('delete_song_btn_${file.path}'),
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
                  ),
                  visualDensity: VisualDensity.compact,
                  tooltip: _l10n.songDeleteTooltip,
                  onPressed: () => _confirmAndDeleteSong(file, relativePath),
                ),
              ],
            )
          : null,
      selected: isSelected,
      onTap: setModeActive ? null : () => _onSongTapped(file),
    );

    final feedback = Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(8),
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(
          relativePath.split('/').last,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
        ),
      ),
    );
    final isTouchPlatform =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (isTouchPlatform) {
      return LongPressDraggable<SongFile>(
        data: file,
        feedback: feedback,
        childWhenDragging: Opacity(opacity: 0.5, child: tile),
        child: tile,
      );
    }
    return Draggable<SongFile>(
      data: file,
      feedback: feedback,
      childWhenDragging: Opacity(opacity: 0.5, child: tile),
      child: tile,
    );
  }

  int _countFilteredSongs(_FilteredSongDirectory directory) {
    var count = directory.songs.length;
    for (final child in directory.directories) {
      count += _countFilteredSongs(child);
    }
    return count;
  }

  Widget _buildDirectoryTile(_FilteredSongDirectory directory) {
    final path = directory.source.relativePath;
    final totalCount = _countFilteredSongs(directory);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final children = <Widget>[
      ...directory.directories.map(_buildDirectoryTile),
      ...directory.songs.map(_buildSongTile),
    ];

    return ExpansionTile(
      key: PageStorageKey<String>('folder:$path:${directory.expandForSearch}'),
      shape: const Border(),
      collapsedShape: const Border(),
      initiallyExpanded:
          directory.expandForSearch || _expandedFolders.contains(path),
      onExpansionChanged: (expanded) =>
          _onFolderExpansionChanged(path, expanded),
      leading: Icon(Icons.folder_outlined, color: cs.primary),
      title: Row(
        children: [
          Expanded(
            child: Text(
              directory.source.name,
              key: ValueKey<String>('folder-title:$path'),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$totalCount',
            style: theme.textTheme.labelSmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
      children: children,
    );
  }

  Widget _buildSearchField() {
    final l10n = _l10n;
    final caseButtonIcon = const Text(
      'aA',
      style: TextStyle(fontWeight: FontWeight.w600),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: TextField(
                controller: _searchController,
                onChanged: (query) => setState(() => _searchQuery = query),
                decoration: InputDecoration(
                  hintText: l10n.searchSongsAndFolders,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.clearSearch,
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  isDense: true,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          _caseSensitiveSearch
              ? IconButton.filledTonal(
                  tooltip: l10n.caseSensitiveSearchOn,
                  isSelected: true,
                  icon: caseButtonIcon,
                  onPressed: () => setState(() => _caseSensitiveSearch = false),
                )
              : IconButton(
                  tooltip: l10n.caseSensitiveSearchOff,
                  isSelected: false,
                  icon: caseButtonIcon,
                  onPressed: () => setState(() => _caseSensitiveSearch = true),
                ),
        ],
      ),
    );
  }

  Widget _buildSongPanel() {
    final l10n = _l10n;
    final selectedSong = _selectedSong;
    if (selectedSong == null || selectedSong.text == null) {
      final theme = Theme.of(context);
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BandMoleBrandBadge(size: 52, useDefaultImageKey: false),
              const SizedBox(height: 14),
              Text(
                l10n.selectSongToView,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final gigsState = ref.watch(gigsControllerProvider);
    final selectedGig = gigsState.selectedGig;
    final activeSetIndex = gigsState.activeSetIndex;
    final activeSet =
        selectedGig != null &&
            activeSetIndex != null &&
            activeSetIndex >= 0 &&
            activeSetIndex < selectedGig.sets.length
        ? selectedGig.sets[activeSetIndex]
        : null;
    final activeSongIndex = gigsState.activeSongIndex;
    final hasActiveGigSong =
        selectedGig != null &&
        activeSet != null &&
        activeSongIndex != null &&
        activeSongIndex >= 0 &&
        activeSongIndex < activeSet.songs.length;
    final setModeActive = gigsState.isSetOpen;
    final gigInfo = hasActiveGigSong && setModeActive
        ? '${selectedGig.title} \u2022 ${activeSet.title} \u2022 ${activeSongIndex + 1}/${activeSet.songs.length}'
        : null;

    final songView = SongView(
      key: const ValueKey<String>('song_view_active'),
      text: selectedSong.text!,
      rootDirectory: _rootDir,
      canTranspose: selectedSong.canTranspose,
      embedded: true,
      onPreviousSong: setModeActive && hasActiveGigSong
          ? _handlePreviousSongInGig
          : null,
      onNextSong: setModeActive && hasActiveGigSong
          ? _handleNextSongInGig
          : null,
      canGoPrevious: setModeActive && gigsState.canNavigatePrevious,
      canGoNext: setModeActive && gigsState.canNavigateNext,
      gigInfo: gigInfo,
      showGigNavigation: setModeActive && hasActiveGigSong,
      gigSongPosition: setModeActive && hasActiveGigSong
          ? activeSongIndex + 1
          : null,
      gigSongTotal: setModeActive && hasActiveGigSong
          ? activeSet.songs.length
          : null,
    );

    final compatibilityReport = _selectedSongCompatibilityReport;
    final showCompatibilityBanner =
        !setModeActive &&
        _rootDir != null &&
        (selectedSong.isMalformed ||
            (compatibilityReport?.hasBlockingOrSyntaxIssues ?? false));
    if (!showCompatibilityBanner) {
      return songView;
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final rawIssueCount = compatibilityReport?.issues.length ?? 0;
    final issueCount = rawIssueCount > 0 ? rawIssueCount : 1;
    return Column(
      children: [
        Container(
          key: const ValueKey<String>('main_character_compatibility_banner'),
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selectedSong.isMalformed
                ? colorScheme.errorContainer
                : colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    selectedSong.isMalformed
                        ? Icons.error_outline
                        : Icons.warning_amber_outlined,
                    size: 18,
                    color: selectedSong.isMalformed
                        ? colorScheme.onErrorContainer
                        : colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      l10n.charCheckBannerSummary(issueCount),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: selectedSong.isMalformed
                            ? colorScheme.onErrorContainer
                            : colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              FilledButton.tonal(
                key: const ValueKey<String>('main_inspect_characters_button'),
                onPressed: () => _openEditor(openCharacterCheckOnStart: true),
                child: Text(l10n.charCheckInspectAndFix),
              ),
            ],
          ),
        ),
        Expanded(child: songView),
      ],
    );
  }

  Widget _buildGigsPanel() {
    return GigsPanelView(
      librarySongs: _songs,
      rootDirectory: _rootDir,
      selectedLibrarySong: _songs
          .where((song) => song.path == _selectedSongPath)
          .firstOrNull,
      onSongSelected: _onSongSelectedFromGig,
    );
  }

  Widget _buildChartsPanel() {
    final song = _selectedSong;
    String? activeSongKey;
    if (song != null && song.file.isChordPro && song.text != null) {
      final transpose = ref.watch(songTransposeProvider);
      activeSongKey = SongFormatter.parse(
        song.text!,
        transposeSemitones: transpose,
      ).key;
    }
    return ChartsPanelView(activeSongKey: activeSongKey);
  }

  List<String> _existingSubfolders() {
    final folders = <String>{};
    for (final song in _songs) {
      final rel = _relativeSongPath(song);
      final slash = rel.lastIndexOf('/');
      if (slash > 0) {
        final dir = rel.substring(0, slash);
        folders.add(dir);
      }
    }
    return folders.toList()..sort();
  }

  Future<void> _openSongDiscovery() async {
    final request = SongDiscoveryRequest(
      rootDirectory: _isRootUnavailable ? null : _rootDir,
      existingSubfolders: _existingSubfolders(),
    );
    final outcome = await context.pushNamed<SongDiscoveryOutcome>(
      AppRoutes.discover,
      extra: request,
    );
    if (!mounted || outcome == null) return;
    await _refreshAfterDataImport();
    if (!mounted) return;
    final matching = _songs
        .where((s) => s.path == outcome.importedFile.path)
        .firstOrNull;
    final target = matching ?? outcome.importedFile;
    final relPath = _relativeSongPath(target);
    final segments = relPath.split('/').where((s) => s.isNotEmpty).toList();
    final expandedChanged = <String>[];
    if (segments.length > 1) {
      var prefix = '';
      for (final seg in segments.take(segments.length - 1)) {
        prefix = prefix.isEmpty ? seg : '$prefix/$seg';
        if (_expandedFolders.add(prefix)) {
          expandedChanged.add(prefix);
        }
      }
    }
    setState(() => _selectedSongPath = target.path);
    await _persistSelectedSong(target.path);
    if (expandedChanged.isNotEmpty) {
      await _persistExpandedFolders();
    }
    if (!mounted) return;
    if (_isWideLayout) {
      _widePanelTabController.animateTo(0);
    } else {
      _panelTabController.animateTo(1);
    }
    await ref.read(songLoaderControllerProvider.notifier).pickAndLoadSong(target);
    if (!mounted) return;
    final loaded = ref.read(songLoaderControllerProvider).asData?.value;
    if (loaded != null) {
      setState(() => _selectedSong = loaded);
    }
    if (outcome.action == SongDiscoveryFollowUp.openEditor) {
      await _openEditor();
    }
  }

  Future<void> _confirmAndDeleteSong(SongFile file, String relativePath) async {
    final root = _rootDir;
    if (root == null) return;
    final l10n = _l10n;
    final displayName = relativePath.split('/').last;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey<String>('delete_song_confirm_dialog'),
        title: Text(l10n.songDeleteDialogTitle),
        content: Text(l10n.songDeleteDialogMessage(displayName)),
        actions: [
          TextButton(
            key: const ValueKey<String>('delete_song_cancel_button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey<String>('delete_song_confirm_button'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.songDeleteConfirmAction),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await ref
          .read(songFileDeleterProvider)
          .deleteSong(rootDirectory: root, file: file);
      if (!mounted) return;
      final selectedIsDeleted =
          _selectedSongPath != null &&
          SongGroupUtils.arePathsEqual(_selectedSongPath!, file.path);
      if (selectedIsDeleted) {
        ref.read(songTransposeProvider.notifier).resetTranspose();
        setState(() {
          _selectedSongPath = null;
          _selectedSong = null;
          _selectedSongCompatibilityReport = null;
        });
        await _persistSelectedSong(null);
      }
      await _refreshSongs();
      if (!mounted) return;
      await ref
          .read(gigsControllerProvider.notifier)
          .loadGigs(
            rootDirectory: root,
            availableRelativePaths: _songs.map(_relativeSongPath).toSet(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(l10n.songDeletedMessage(displayName))));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(l10n.songDeleteFailed(error.toString()))),
        );
    }
  }

  Future<void> _exportActiveSongPdf() async {
    final song = _selectedSong;
    if (song == null || song.text == null) return;
    final l10n = _l10n;
    try {
      final transpose = ref.read(songTransposeProvider);
      final chartsState = ref.read(songChartsControllerProvider);
      final baseName = song.file.namePath
          .replaceAll('\\', '/')
          .split('/')
          .last
          .replaceFirst(RegExp(r'\.[^.]+$'), '');
      final pdfBytes = BandMolePdfExporter.exportSong(
        rawText: song.text!,
        fallbackTitle: baseName,
        transposeSemitones: song.canTranspose ? transpose : 0,
        leftHanded: chartsState.leftHanded,
        activeInstrument: chartsState.instrument.id,
      );
      final safeName = baseName
          .trim()
          .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]+'), '_')
          .replaceAll(RegExp(r'\s+'), '_');
      final result = await ref
          .read(pdfFileSaverProvider)
          .savePdf(
            bytes: pdfBytes,
            suggestedFileName: '${safeName.isEmpty ? 'song' : safeName}.pdf',
            dialogTitle: l10n.pdfExportSongAction,
          );
      if (!mounted || result == null) return;
      final message = result.isWebDownload
          ? l10n.pdfExportWebSuccess(result.fileName)
          : l10n.pdfExportSuccess(result.savedPath ?? result.fileName);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(l10n.pdfExportFailed(error.toString()))),
        );
    }
  }

  Future<void> _refreshAfterDataImport() async {
    await _refreshSongs();
    if (!mounted) return;
    final root = _rootDir;
    await ref
        .read(gigsControllerProvider.notifier)
        .loadGigs(
          rootDirectory: root,
          availableRelativePaths: root == null
              ? null
              : _songs.map(_relativeSongPath).toSet(),
        );
    if (!mounted) return;
    final currentPath = _selectedSongPath;
    if (currentPath != null) {
      final matching = _songs
          .where((song) => song.path == currentPath)
          .firstOrNull;
      if (matching != null) {
        ref.read(songLoaderControllerProvider.notifier).pickAndLoadSong(matching);
      }
    }
  }

  String _displayRootFolderName(String rootDir) {
    final trimmed = rootDir.replaceAll(RegExp(r'[\\/]+$'), '');
    if (trimmed.isEmpty) return rootDir;
    final segments = trimmed.split(RegExp(r'[\\/]'));
    return segments.last.isNotEmpty ? segments.last : trimmed;
  }

  PreferredSizeWidget _buildTopToolbar({
    required BuildContext context,
    required AppLocalizations l10n,
    required bool setModeActive,
    required bool isDarkMode,
    required bool isCompactToolbar,
    required bool showActiveSongPill,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canCreateSong = !setModeActive && _rootDir != null;
    final canEditSong =
        !setModeActive && _rootDir != null && _selectedSong?.text != null;
    final canImportMetadata =
        canEditSong && _selectedSong?.file.isChordPro == true;
    final editTooltip = _selectedSong?.file.isChordPro == true
        ? l10n.editorEditSong
        : l10n.editorConvertSong;

    final isVeryNarrow = MediaQuery.sizeOf(context).width < 380;
    final closeSetButton = isVeryNarrow
        ? Tooltip(
            message: l10n.closeSet,
            child: FilledButton.tonal(
              key: const ValueKey<String>('close_gig_set_button'),
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.errorContainer,
                foregroundColor: colorScheme.onErrorContainer,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(40, 36),
              ),
              onPressed: _closeGigSet,
              child: const Icon(Icons.close, size: 18),
            ),
          )
        : FilledButton.tonalIcon(
            key: const ValueKey<String>('close_gig_set_button'),
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.errorContainer,
              foregroundColor: colorScheme.onErrorContainer,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: _closeGigSet,
            icon: const Icon(Icons.close, size: 18),
            label: Text(l10n.closeSet),
          );

    final themeToggleButton = IconButton(
      key: const ValueKey<String>('toolbar_theme_toggle_button'),
      tooltip: isDarkMode ? l10n.switchToLightMode : l10n.switchToDarkMode,
      icon: Icon(
        isDarkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      ),
      onPressed: () {
        ref.read(appThemeProvider.notifier).toggleTheme();
      },
    );

    final activeSongLabel = showActiveSongPill && _selectedSong != null
        ? _relativeSongPath(_selectedSong!.file)
              .split('/')
              .last
              .replaceFirst(RegExp(r'\.[^.]+$'), '')
        : null;

    return AppBar(
      key: const ValueKey<String>('main_top_toolbar'),
      automaticallyImplyLeading: false,
      titleSpacing: 12,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BandMoleBrandBadge(size: 28),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              l10n.appTitle,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          if (showActiveSongPill &&
              activeSongLabel != null &&
              activeSongLabel.isNotEmpty) ...[
            const SizedBox(width: 12),
            Flexible(
              child: Container(
                key: const ValueKey<String>('toolbar_active_song_pill'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.music_note_rounded,
                      size: 14,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        activeSongLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (!isCompactToolbar) ...[
          IconButton(
            key: const ValueKey<String>('toolbar_choose_folder_button'),
            tooltip: l10n.chooseSongLibraryFolder,
            icon: const Icon(Icons.folder_open_outlined),
            onPressed: setModeActive ? null : _pickLibraryRoot,
          ),
          IconButton(
            key: const ValueKey<String>('toolbar_discover_songs_button'),
            tooltip: l10n.discoverMenuLabel,
            icon: const Icon(Icons.travel_explore_outlined),
            onPressed: setModeActive ? null : _openSongDiscovery,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 14),
            child: VerticalDivider(
              width: 1,
              color: colorScheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          IconButton(
            key: const ValueKey<String>('new_chordpro_button'),
            tooltip: l10n.editorNewSong,
            icon: const Icon(Icons.note_add_outlined),
            onPressed: canCreateSong ? () => _openEditor(create: true) : null,
          ),
          IconButton(
            key: const ValueKey<String>('edit_chordpro_button'),
            tooltip: editTooltip,
            icon: const Icon(Icons.edit_note),
            onPressed: canEditSong ? _openEditor : null,
          ),
          IconButton(
            key: const ValueKey<String>('main_open_metadata'),
            tooltip: l10n.metadataOpenAction,
            icon: const Icon(Icons.manage_search),
            onPressed: canImportMetadata ? _openMetadataImport : null,
          ),
          IconButton(
            key: const ValueKey<String>('toolbar_export_pdf_button'),
            tooltip: l10n.pdfExportSongAction,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _selectedSong?.text != null
                ? _exportActiveSongPdf
                : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 14),
            child: VerticalDivider(
              width: 1,
              color: colorScheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          if (setModeActive) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: closeSetButton,
            ),
          ],
          IconButton(
            key: const ValueKey<String>('toolbar_backup_button'),
            tooltip: l10n.dataTransferTitle,
            icon: const Icon(Icons.import_export),
            onPressed: setModeActive
                ? null
                : () {
                    context.pushNamed(AppRoutes.dataTransfer);
                  },
          ),
          themeToggleButton,
          IconButton(
            key: const ValueKey<String>('toolbar_preferences_button'),
            tooltip: l10n.preferences,
            icon: const Icon(Icons.settings_outlined),
            onPressed: setModeActive
                ? null
                : () {
                    context.pushNamed(AppRoutes.preferences);
                  },
          ),
        ] else ...[
          if (setModeActive) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: closeSetButton,
            ),
          ],
          themeToggleButton,
          PopupMenuButton<String>(
            key: const ValueKey<String>('main_toolbar_overflow_menu'),
            tooltip: l10n.moreActions,
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              switch (value) {
                case 'folder':
                  _pickLibraryRoot();
                case 'new':
                  _openEditor(create: true);
                case 'edit':
                  _openEditor();
                case 'metadata':
                  _openMetadataImport();
                case 'export_pdf':
                  _exportActiveSongPdf();
                case 'discover':
                  _openSongDiscovery();
                case 'backup':
                  context.pushNamed(AppRoutes.dataTransfer);
                case 'preferences':
                  context.pushNamed(AppRoutes.preferences);
              }
            },
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'folder',
                enabled: !setModeActive,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.folder_open_outlined),
                  title: Text(l10n.chooseSongLibraryFolder),
                ),
              ),
              PopupMenuItem<String>(
                value: 'new',
                enabled: canCreateSong,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.note_add_outlined),
                  title: Text(l10n.editorNewSong),
                ),
              ),
              PopupMenuItem<String>(
                value: 'edit',
                enabled: canEditSong,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.edit_note),
                  title: Text(editTooltip),
                ),
              ),
              PopupMenuItem<String>(
                value: 'metadata',
                enabled: canImportMetadata,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.manage_search),
                  title: Text(l10n.metadataOpenAction),
                ),
              ),
              PopupMenuItem<String>(
                value: 'export_pdf',
                enabled: _selectedSong?.text != null,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: Text(l10n.pdfExportSongAction),
                ),
              ),
              PopupMenuItem<String>(
                value: 'discover',
                enabled: !setModeActive,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.travel_explore_outlined),
                  title: Text(l10n.discoverMenuLabel),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: 'backup',
                enabled: !setModeActive,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.import_export),
                  title: Text(l10n.dataTransferTitle),
                ),
              ),
              PopupMenuItem<String>(
                value: 'preferences',
                enabled: !setModeActive,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.settings_outlined),
                  title: Text(l10n.preferences),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(
          height: 1,
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataTransferImportRevisionProvider, (previous, next) {
      if (previous != null && next != previous) {
        _refreshAfterDataImport();
      }
    });
    final l10n = _l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final themeState = ref.watch(appThemeProvider);
    final isDarkMode =
        (themeState.value?.brightness ?? theme.brightness) == Brightness.dark;
    final setModeActive = ref.watch(gigsControllerProvider).isSetOpen;
    final songTree = _buildSongTree();
    final filteredTree = _filterSongDirectory(songTree, inheritedMatch: false);
    final treeEntries = filteredTree == null
        ? const <Widget>[]
        : <Widget>[
            ...filteredTree.directories.map(_buildDirectoryTile),
            ...filteredTree.songs.map(_buildSongTile),
          ];

    return LayoutBuilder(
      builder: (context, outerConstraints) {
        _isWideLayout = outerConstraints.maxWidth >= _wideLayoutBreakpoint;
        final isCompactToolbar = outerConstraints.maxWidth < 680;
        final songList = treeEntries.isEmpty
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_rootDir == null)
                        const BandMoleBrandBadge(
                          size: 52,
                          useDefaultImageKey: false,
                        )
                      else
                        Icon(
                          _isRootUnavailable
                              ? Icons.folder_off_outlined
                              : Icons.search_off_outlined,
                          size: 36,
                          color: _isRootUnavailable
                              ? colorScheme.error
                              : colorScheme.onSurfaceVariant.withValues(
                                  alpha: 0.65,
                                ),
                        ),
                      const SizedBox(height: 10),
                      Text(
                        _rootDir == null
                            ? l10n.noLibraryEmptyGuidance
                            : _isRootUnavailable
                            ? l10n.libraryUnavailable
                            : _songs.isNotEmpty &&
                                  _searchQuery.trim().isNotEmpty
                            ? l10n.noMatchingSongsOrFolders
                            : l10n.noSongsFound,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (_rootDir == null || _isRootUnavailable) ...[
                        const SizedBox(height: 12),
                        if (isCompactToolbar)
                          Tooltip(
                            message: l10n.chooseSongLibraryFolder,
                            child: FilledButton.tonalIcon(
                              key: const ValueKey<String>(
                                'empty_choose_folder_button',
                              ),
                              onPressed: setModeActive
                                  ? null
                                  : _pickLibraryRoot,
                              icon: const Icon(Icons.folder_open_outlined),
                              label: Text(l10n.chooseSongLibraryFolder),
                            ),
                          )
                        else
                          FilledButton.tonalIcon(
                            key: const ValueKey<String>(
                              'empty_choose_folder_button',
                            ),
                            onPressed: setModeActive ? null : _pickLibraryRoot,
                            icon: const Icon(Icons.folder_open_outlined),
                            label: Text(l10n.chooseSongLibraryFolder),
                          ),
                      ],
                    ],
                  ),
                ),
              )
            : ListView(children: treeEntries);

        final libraryPanel = Card(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: Row(
                  children: [
                    Icon(
                      _isRootUnavailable
                          ? Icons.folder_off_outlined
                          : Icons.folder_outlined,
                      size: 18,
                      color: _isRootUnavailable
                          ? colorScheme.error
                          : colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Tooltip(
                        message: _rootDir ?? l10n.noLibrarySelected,
                        child: Text(
                          _rootDir == null
                              ? l10n.noLibrarySelected
                              : _displayRootFolderName(_rootDir!),
                          key: const ValueKey<String>('songs_panel_root_label'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    ),
                    if (_rootDir != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          l10n.songCount(_songs.length),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        key: const ValueKey<String>(
                          'songs_panel_refresh_button',
                        ),
                        tooltip: l10n.refreshSongLibrary,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        padding: const EdgeInsets.all(4),
                        onPressed: setModeActive || _isRefreshingSongs
                            ? null
                            : _handleManualRefreshLibrary,
                        icon: _isRefreshingSongs
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh, size: 18),
                      ),
                      if (kIsWeb &&
                          !_isRootUnavailable &&
                          !ref.watch(webSongLibraryStoreProvider).canWriteThrough) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message: l10n.webSessionOnlyLibraryHint,
                          child: Icon(
                            Icons.info_outline,
                            key: const ValueKey<String>(
                              'web_session_only_library_indicator',
                            ),
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              _buildSearchField(),
              Expanded(child: songList),
            ],
          ),
        );

        final interactiveLibraryPanel = ExcludeFocus(
          excluding: setModeActive,
          child: Opacity(
            opacity: setModeActive ? 0.55 : 1,
            child: AbsorbPointer(
              key: const ValueKey<String>('song_library_guard'),
              absorbing: setModeActive,
              child: libraryPanel,
            ),
          ),
        );

        return Scaffold(
          appBar: _buildTopToolbar(
            context: context,
            l10n: l10n,
            setModeActive: setModeActive,
            isDarkMode: isDarkMode,
            isCompactToolbar: isCompactToolbar,
            showActiveSongPill: outerConstraints.maxWidth >= 1100,
          ),
          body: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(10.0),
              child: Column(
                children: [
                  SongLoaderEffectsListener(onSongLoaded: _onSongLoaded),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        if (_isWideLayout) {
                          final libraryWidth = (constraints.maxWidth * 0.34)
                              .clamp(300.0, 380.0);
                          return Row(
                            children: [
                              SizedBox(
                                width: libraryWidth,
                                child: interactiveLibraryPanel,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  children: [
                                    ExcludeFocus(
                                      excluding: setModeActive,
                                      child: AbsorbPointer(
                                        key: const ValueKey<String>(
                                          'panel_tabs_guard',
                                        ),
                                        absorbing: setModeActive,
                                        child: TabBar(
                                          controller: _widePanelTabController,
                                          tabs: [
                                            Tab(
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Icons.music_note_outlined,
                                                    size: 16,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Flexible(
                                                    child: Text(
                                                      l10n.songTab,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Tab(
                                              key: const ValueKey<String>(
                                                'gigs_tab',
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Icons.queue_music_outlined,
                                                    size: 16,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Flexible(
                                                    child: Text(
                                                      l10n.gigsTab,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Tab(
                                              key: const ValueKey<String>(
                                                'charts_tab',
                                              ),
                                              child: Tooltip(
                                                message: l10n.chartsTab,
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons.piano_outlined,
                                                      size: 16,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Flexible(
                                                      child: Text(
                                                        l10n.chartsTab,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: TabBarView(
                                        controller: _widePanelTabController,
                                        physics: setModeActive
                                            ? const NeverScrollableScrollPhysics()
                                            : null,
                                        children: [
                                          _buildSongPanel(),
                                          _buildGigsPanel(),
                                          _buildChartsPanel(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        }

                        return Column(
                          children: [
                            ExcludeFocus(
                              excluding: setModeActive,
                              child: AbsorbPointer(
                                key: const ValueKey<String>('panel_tabs_guard'),
                                absorbing: setModeActive,
                                child: TabBar(
                                  controller: _panelTabController,
                                  isScrollable: true,
                                  tabAlignment: TabAlignment.start,
                                  labelPadding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  tabs: [
                                    Tab(text: l10n.songsTab),
                                    Tab(text: l10n.songTab),
                                    Tab(
                                      key: const ValueKey<String>('gigs_tab'),
                                      text: l10n.gigsTab,
                                    ),
                                    Tab(
                                      key: const ValueKey<String>('charts_tab'),
                                      text: l10n.chartsTab,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              child: TabBarView(
                                controller: _panelTabController,
                                physics: setModeActive
                                    ? const NeverScrollableScrollPhysics()
                                    : null,
                                children: [
                                  interactiveLibraryPanel,
                                  _buildSongPanel(),
                                  _buildGigsPanel(),
                                  _buildChartsPanel(),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SongDirectoryNode {
  _SongDirectoryNode({required this.name, required this.relativePath});

  final String name;
  final String relativePath;
  final Map<String, _SongDirectoryNode> directories = {};
  final List<SongFile> songs = [];
}

class _FilteredSongDirectory {
  const _FilteredSongDirectory({
    required this.source,
    required this.songs,
    required this.directories,
    required this.hasSearchMatch,
    required this.expandForSearch,
  });

  final _SongDirectoryNode source;
  final List<SongFile> songs;
  final List<_FilteredSongDirectory> directories;
  final bool hasSearchMatch;
  final bool expandForSearch;
}
