import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/providers/pdf_file_saver_provider.dart';
import 'package:bandmole/src/features/data_transfer/domain/bandmole_pdf_exporter.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_group_utils.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gigs_controller.dart';
import 'package:bandmole/src/features/song_groups/presentation/song_group_error_localizer.dart';
import 'package:bandmole/src/features/song_groups/presentation/widgets/gig_delete_dialog.dart';
import 'package:bandmole/src/features/song_groups/presentation/widgets/gig_editor_dialog.dart';
import 'package:bandmole/src/features/song_groups/presentation/widgets/set_editor_dialog.dart';
import 'package:bandmole/src/features/song_groups/presentation/widgets/song_relink_dialog.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_path_utils.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_repository_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef OnSongSelectedFromGig = void Function(
  GigSong song,
  int setIndex,
  int songIndex,
);

class GigsPanelView extends ConsumerStatefulWidget {
  final List<SongFile> librarySongs;
  final String? rootDirectory;
  final SongFile? selectedLibrarySong;
  final OnSongSelectedFromGig? onSongSelected;

  const GigsPanelView({
    super.key,
    this.librarySongs = const <SongFile>[],
    this.rootDirectory,
    this.selectedLibrarySong,
    this.onSongSelected,
  });

  @override
  ConsumerState<GigsPanelView> createState() => _GigsPanelViewState();
}

class _GigsPanelViewState extends ConsumerState<GigsPanelView> {
  AppLocalizations get _l10n =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      EnglishAppLocalizations();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(gigsControllerProvider.notifier)
          .loadGigs(
            rootDirectory: widget.rootDirectory,
            availableRelativePaths: _availableRelativePaths,
          );
    });
  }

  @override
  void didUpdateWidget(covariant GigsPanelView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rootDirectory != widget.rootDirectory ||
        oldWidget.librarySongs != widget.librarySongs) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(gigsControllerProvider.notifier)
            .loadGigs(
              rootDirectory: widget.rootDirectory,
              availableRelativePaths: _availableRelativePaths,
            );
      });
    }
  }

  Set<String> get _availableRelativePaths =>
      widget.librarySongs.map(_relativeSongPath).toSet();

  String _relativeSongPath(SongFile song) =>
      SongPathUtils.relativePath(song, widget.rootDirectory);

  bool _songExistsInLibrary(String relativePath) {
    return widget.librarySongs.any(
      (song) =>
          SongGroupUtils.arePathsEqual(_relativeSongPath(song), relativePath),
    );
  }

  void _showErrorSnackBar(SongGroupException exception) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(songGroupErrorMessage(_l10n, exception)),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _createGig() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const GigEditorDialog(),
    );

    if (!mounted || result == null) return;
    try {
      await ref
          .read(gigsControllerProvider.notifier)
          .createGig(
            title: result['title'] as String,
            date: result['date'] as DateTime?,
            venue: result['venue'] as String?,
            notes: result['notes'] as String?,
            startTime: result['startTime'] as String?,
          );
    } on SongGroupException catch (e) {
      _showErrorSnackBar(e);
    }
  }

  Future<void> _editGig(Gig gig) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => GigEditorDialog(existingGig: gig),
    );

    if (!mounted || result == null) return;
    try {
      final updated = gig.copyWith(
        title: result['title'] as String,
        date: result['date'] as DateTime?,
        venue: result['venue'] as String?,
        notes: result['notes'] as String?,
        startTime: result['startTime'] as String?,
        clearDate: result['date'] == null,
        clearVenue: result['venue'] == null,
        clearNotes: result['notes'] == null,
        clearStartTime: result['startTime'] == null,
      );
      await ref.read(gigsControllerProvider.notifier).updateGig(updated);
    } on SongGroupException catch (e) {
      _showErrorSnackBar(e);
    }
  }

  Future<void> _deleteGig(Gig gig) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => GigDeleteDialog(gig: gig),
    );

    if (!mounted || confirmed != true) return;
    await ref.read(gigsControllerProvider.notifier).deleteGig(gig.id);
  }

  Future<void> _exportGigPdf(Gig gig) async {
    final l10n = _l10n;
    final repo = ref.read(songRepositoryProvider);
    final contents = <String, String>{};
    for (final set in gig.sets) {
      for (final gigSong in set.songs) {
        final match = widget.librarySongs
            .where(
              (f) => SongGroupUtils.arePathsEqual(
                _relativeSongPath(f),
                gigSong.relativePath,
              ),
            )
            .firstOrNull;
        if (match == null) continue;
        try {
          final loaded = await repo.loadSong(match);
          if (loaded.text != null) {
            contents[gigSong.relativePath] = loaded.text!;
          }
        } catch (_) {}
      }
    }

    if (!mounted) return;
    if (contents.isEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(l10n.pdfExportNoSongsInGig)));
      return;
    }

    try {
      final chartsState = ref.read(songChartsControllerProvider);
      final pdfBytes = BandMolePdfExporter.exportGigSetlist(
        gig: gig,
        songContentsByRelativePath: contents,
        leftHanded: chartsState.leftHanded,
        activeInstrument: chartsState.instrument.id,
      );
      final safeName = gig.title
          .trim()
          .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]+'), '_')
          .replaceAll(RegExp(r'\s+'), '_');
      final result = await ref
          .read(pdfFileSaverProvider)
          .savePdf(
            bytes: pdfBytes,
            suggestedFileName:
                '${safeName.isEmpty ? 'bandmole_setlist' : safeName}.pdf',
            dialogTitle: l10n.pdfExportGigAction,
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

  Future<void> _addSet(Gig gig) async {
    final title = await showDialog<String>(
      context: context,
      builder: (context) => SetEditorDialog(
        otherSetTitles: gig.sets.map((s) => s.title).toList(),
      ),
    );

    if (!mounted || title == null) return;
    try {
      await ref.read(gigsControllerProvider.notifier).addSet(gig.id, title);
    } on SongGroupException catch (e) {
      _showErrorSnackBar(e);
    }
  }

  Future<void> _renameSet(Gig gig, SongSet set) async {
    final otherTitles = gig.sets
        .where((s) => s.id != set.id)
        .map((s) => s.title)
        .toList();

    final title = await showDialog<String>(
      context: context,
      builder: (context) =>
          SetEditorDialog(existingSet: set, otherSetTitles: otherTitles),
    );

    if (!mounted || title == null) return;
    try {
      await ref
          .read(gigsControllerProvider.notifier)
          .renameSet(gig.id, set.id, title);
    } on SongGroupException catch (e) {
      _showErrorSnackBar(e);
    }
  }

  Future<void> _deleteSet(Gig gig, SongSet set) async {
    try {
      await ref.read(gigsControllerProvider.notifier).deleteSet(gig.id, set.id);
    } on SongGroupException catch (e) {
      _showErrorSnackBar(e);
    }
  }

  Future<void> _addSongToSet(Gig gig, SongSet set, String relativePath) async {
    try {
      await ref
          .read(gigsControllerProvider.notifier)
          .addSongToSet(
            gig.id,
            set.id,
            relativePath,
            rootDirectory: widget.rootDirectory,
            fileExistsCheck: _songExistsInLibrary,
          );
    } on SongGroupException catch (e) {
      _showErrorSnackBar(e);
    }
  }

  Future<void> _relinkSong(Gig gig, SongSet set, GigSong song) async {
    final newPath = await showDialog<String>(
      context: context,
      builder: (context) => SongRelinkDialog(
        song: song,
        availableSongs: widget.librarySongs,
        rootDirectory: widget.rootDirectory,
      ),
    );

    if (!mounted || newPath == null) return;
    try {
      await ref
          .read(gigsControllerProvider.notifier)
          .relinkSong(
            gig.id,
            set.id,
            song.id,
            newPath,
            rootDirectory: widget.rootDirectory,
            fileExistsCheck: _songExistsInLibrary,
          );
    } on SongGroupException catch (e) {
      _showErrorSnackBar(e);
    }
  }

  Widget _buildGigSelector(GigsState state) {
    final l10n = _l10n;
    final selectedGig = state.selectedGig;
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.8),
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const ValueKey<String>('gig_selector_dropdown'),
                isExpanded: true,
                value: selectedGig?.id,
                hint: Text(l10n.selectGig),
                items: state.gigs.map((gig) {
                  return DropdownMenuItem<String>(
                    value: gig.id,
                    child: Text(gig.title, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (id) {
                  ref.read(gigsControllerProvider.notifier).selectGig(id);
                },
              ),
            ),
          ),
        ),
        IconButton(
          key: const ValueKey<String>('create_gig_button'),
          icon: const Icon(Icons.add),
          tooltip: l10n.createGig,
          onPressed: _createGig,
        ),
        if (selectedGig != null) ...[
          IconButton(
            key: const ValueKey<String>('gig_export_pdf_button'),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: l10n.pdfExportGigAction,
            onPressed: () => _exportGigPdf(selectedGig),
          ),
          IconButton(
            key: const ValueKey<String>('edit_gig_button'),
            icon: const Icon(Icons.edit),
            tooltip: l10n.editGig,
            onPressed: () => _editGig(selectedGig),
          ),
          IconButton(
            key: const ValueKey<String>('delete_gig_button'),
            icon: const Icon(Icons.delete),
            tooltip: l10n.deleteGig,
            onPressed: () => _deleteGig(selectedGig),
          ),
        ],
      ],
    );
  }

  Widget _buildGigSummary(Gig gig) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final totalSongs = gig.sets.fold<int>(0, (sum, s) => sum + s.songs.length);
    final chips = <Widget>[
      if (gig.date != null)
        _summaryBadge(
          context,
          Icons.calendar_today_outlined,
          '${gig.date!.year}-${gig.date!.month.toString().padLeft(2, '0')}-${gig.date!.day.toString().padLeft(2, '0')}',
        ),
      if (gig.startTime != null && gig.startTime!.isNotEmpty)
        _summaryBadge(context, Icons.schedule_outlined, gig.startTime!),
      if (gig.venue != null && gig.venue!.isNotEmpty)
        _summaryBadge(context, Icons.place_outlined, gig.venue!),
      _summaryBadge(
        context,
        Icons.queue_music_outlined,
        _l10n.songCount(totalSongs),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 8, runSpacing: 4, children: chips),
          if (gig.notes != null && gig.notes!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              gig.notes!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryBadge(BuildContext context, IconData icon, String label) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: cs.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: cs.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildSongTile(
    Gig gig,
    SongSet set,
    int setIndex,
    GigSong song,
    int songIndex,
  ) {
    final l10n = _l10n;
    final isBroken = song.isBroken;
    final state = ref.watch(gigsControllerProvider);
    final isCurrentPlaying =
        state.selectedGigId == gig.id &&
        state.activeSetIndex == setIndex &&
        state.activeSongIndex == songIndex;

    final songName = song.displayName;

    Widget titleWidget = Text(
      songName,
      style: TextStyle(
        color: isBroken
            ? Theme.of(context).colorScheme.error
            : (isCurrentPlaying ? Theme.of(context).colorScheme.primary : null),
        fontWeight: isCurrentPlaying ? FontWeight.bold : FontWeight.normal,
      ),
    );

    if (isBroken) {
      final tooltipMessage =
          song.brokenReason ?? l10n.brokenSongTooltip(song.relativePath);
      titleWidget = Tooltip(
        key: ValueKey<String>('broken_tooltip_${song.id}'),
        message: tooltipMessage,
        child: Row(
          children: [
            Icon(
              Icons.error_outline,
              color: Theme.of(context).colorScheme.error,
              size: 18,
            ),
            const SizedBox(width: 6),
            Expanded(child: titleWidget),
          ],
        ),
      );
    }

    final isCompactWidth = MediaQuery.sizeOf(context).width < 420;
    final Widget trailingWidget = isCompactWidth
        ? PopupMenuButton<String>(
            key: ValueKey<String>('gig_song_menu_${song.id}'),
            onSelected: (action) {
              if (action == 'up') {
                ref
                    .read(gigsControllerProvider.notifier)
                    .moveSong(gig.id, set.id, songIndex, -1);
              } else if (action == 'down') {
                ref
                    .read(gigsControllerProvider.notifier)
                    .moveSong(gig.id, set.id, songIndex, 1);
              } else if (action == 'relink') {
                _relinkSong(gig, set, song);
              } else if (action == 'remove') {
                ref
                    .read(gigsControllerProvider.notifier)
                    .removeSongFromSet(gig.id, set.id, song.id);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                value: 'up',
                enabled: songIndex > 0,
                child: Text(l10n.moveSongUp),
              ),
              PopupMenuItem<String>(
                value: 'down',
                enabled: songIndex < set.songs.length - 1,
                child: Text(l10n.moveSongDown),
              ),
              if (isBroken)
                PopupMenuItem<String>(
                  value: 'relink',
                  child: Text(l10n.relinkSong),
                ),
              PopupMenuItem<String>(
                value: 'remove',
                child: Text(l10n.removeSong),
              ),
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_upward, size: 16),
                tooltip: l10n.moveSongUp,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                onPressed: songIndex > 0
                    ? () => ref
                          .read(gigsControllerProvider.notifier)
                          .moveSong(gig.id, set.id, songIndex, -1)
                    : null,
              ),
              IconButton(
                icon: const Icon(Icons.arrow_downward, size: 16),
                tooltip: l10n.moveSongDown,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                onPressed: songIndex < set.songs.length - 1
                    ? () => ref
                          .read(gigsControllerProvider.notifier)
                          .moveSong(gig.id, set.id, songIndex, 1)
                    : null,
              ),
              if (isBroken)
                IconButton(
                  icon: const Icon(Icons.link, size: 18),
                  tooltip: l10n.relinkSong,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  onPressed: () => _relinkSong(gig, set, song),
                ),
              IconButton(
                icon: const Icon(Icons.close, size: 16),
                tooltip: l10n.removeSong,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                onPressed: () => ref
                    .read(gigsControllerProvider.notifier)
                    .removeSongFromSet(gig.id, set.id, song.id),
              ),
            ],
          );

    final cs = Theme.of(context).colorScheme;
    return ListTile(
      key: ValueKey<String>('gig_song_${song.id}'),
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      tileColor: isCurrentPlaying
          ? cs.primaryContainer.withValues(alpha: 0.45)
          : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      title: titleWidget,
      subtitle: isBroken
          ? Text(song.relativePath, style: const TextStyle(fontSize: 11))
          : null,
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isCurrentPlaying
                ? Icons.play_arrow_rounded
                : Icons.drag_indicator,
            size: 16,
            color: isCurrentPlaying
                ? cs.primary
                : cs.onSurfaceVariant.withValues(alpha: 0.55),
          ),
          const SizedBox(width: 2),
          Text(
            '${songIndex + 1}.',
            style: TextStyle(
              fontSize: 12,
              fontWeight: isCurrentPlaying ? FontWeight.w700 : FontWeight.w500,
              color: isCurrentPlaying ? cs.primary : null,
            ),
          ),
        ],
      ),
      trailing: trailingWidget,
      onTap: () {
        ref
            .read(gigsControllerProvider.notifier)
            .selectSong(setIndex, songIndex);
        widget.onSongSelected?.call(song, setIndex, songIndex);
      },
    );
  }

  Widget _buildSetCard(Gig gig, SongSet set, int setIndex) {
    final l10n = _l10n;
    final setNumber = setIndex + 1;
    final state = ref.watch(gigsControllerProvider);
    final isSelectedSet = state.selectedSetId == set.id;

    return DragTarget<SongFile>(
      onWillAcceptWithDetails: (details) => true,
      onAcceptWithDetails: (details) {
        final relPath = _relativeSongPath(details.data);
        _addSongToSet(gig, set, relPath);
      },
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;

        return Card(
          key: ValueKey<String>('set_card_${set.id}'),
          margin: const EdgeInsets.symmetric(vertical: 6),
          color: isSelectedSet
              ? Theme.of(context).colorScheme.primaryContainer
                    .withValues(alpha: 0.16)
              : (isHovered
                    ? Theme.of(context).colorScheme.primaryContainer
                          .withValues(alpha: 0.5)
                    : null),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        key: ValueKey<String>('select_set_${set.id}'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => ref
                            .read(gigsControllerProvider.notifier)
                            .selectSet(set.id),
                        child: Text(
                          '${l10n.setNumber(setNumber)}: ${set.title}',
                          style: TextStyle(
                            fontWeight: isSelectedSet
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    if (MediaQuery.sizeOf(context).width < 420)
                      PopupMenuButton<String>(
                        key: ValueKey<String>('set_menu_${set.id}'),
                        onSelected: (action) {
                          if (action == 'up') {
                            ref
                                .read(gigsControllerProvider.notifier)
                                .reorderSets(gig.id, setIndex, setIndex - 1);
                          } else if (action == 'down') {
                            ref
                                .read(gigsControllerProvider.notifier)
                                .reorderSets(gig.id, setIndex, setIndex + 2);
                          } else if (action == 'rename') {
                            _renameSet(gig, set);
                          } else if (action == 'delete') {
                            _deleteSet(gig, set);
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem<String>(
                            value: 'up',
                            enabled: setIndex > 0,
                            child: Text(l10n.moveSetUp),
                          ),
                          PopupMenuItem<String>(
                            value: 'down',
                            enabled: setIndex < gig.sets.length - 1,
                            child: Text(l10n.moveSetDown),
                          ),
                          PopupMenuItem<String>(
                            value: 'rename',
                            child: Text(l10n.renameSet),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete',
                            enabled: gig.sets.length > 1,
                            child: Text(l10n.deleteSet),
                          ),
                        ],
                      )
                    else ...[
                      IconButton(
                        icon: const Icon(Icons.arrow_upward, size: 18),
                        tooltip: l10n.moveSetUp,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        onPressed: setIndex > 0
                            ? () => ref
                                  .read(gigsControllerProvider.notifier)
                                  .reorderSets(gig.id, setIndex, setIndex - 1)
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.arrow_downward, size: 18),
                        tooltip: l10n.moveSetDown,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        onPressed: setIndex < gig.sets.length - 1
                            ? () => ref
                                  .read(gigsControllerProvider.notifier)
                                  .reorderSets(gig.id, setIndex, setIndex + 2)
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit, size: 18),
                        tooltip: l10n.renameSet,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        onPressed: () => _renameSet(gig, set),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, size: 18),
                        tooltip: l10n.deleteSet,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        onPressed: gig.sets.length > 1
                            ? () => _deleteSet(gig, set)
                            : null,
                      ),
                    ],
                  ],
                ),
                if (widget.selectedLibrarySong != null &&
                    (isSelectedSet || gig.sets.length == 1))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(
                        '${l10n.addToSet}: ${_relativeSongPath(widget.selectedLibrarySong!).split(RegExp(r"[\\/]+")).last}',
                        style: const TextStyle(fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: () {
                        final relPath = _relativeSongPath(
                          widget.selectedLibrarySong!,
                        );
                        _addSongToSet(gig, set, relPath);
                      },
                    ),
                  ),
                if (set.songs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12.0),
                    child: Center(
                      child: Text(
                        l10n.emptySetDropSongsHere,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  )
                else
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    primary: false,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: set.songs.length,
                    onReorderItem: (oldIndex, newIndex) => ref
                        .read(gigsControllerProvider.notifier)
                        .reorderSongsInSet(gig.id, set.id, oldIndex, newIndex),
                    itemBuilder: (context, index) {
                      final isTouchPlatform =
                          !kIsWeb &&
                          (defaultTargetPlatform == TargetPlatform.android ||
                              defaultTargetPlatform == TargetPlatform.iOS);
                      final tile = _buildSongTile(
                        gig,
                        set,
                        setIndex,
                        set.songs[index],
                        index,
                      );
                      final key = ValueKey<String>(
                        'song_drag_${set.songs[index].id}',
                      );
                      return isTouchPlatform
                          ? ReorderableDelayedDragStartListener(
                              key: key,
                              index: index,
                              child: tile,
                            )
                          : ReorderableDragStartListener(
                              key: key,
                              index: index,
                              child: tile,
                            );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final state = ref.watch(gigsControllerProvider);
    final selectedGig = state.selectedGig;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildGigSelector(state),
            const Divider(),
            if (selectedGig == null)
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.queue_music_outlined,
                          size: 42,
                          color: Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          state.gigs.isEmpty
                              ? l10n.gigsEmptyTitle
                              : l10n.selectGig,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                          textAlign: TextAlign.center,
                        ),
                        if (state.gigs.isEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            l10n.gigsEmptySubtitle,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton.tonalIcon(
                            key: const ValueKey<String>(
                              'empty_create_gig_button',
                            ),
                            onPressed: _createGig,
                            icon: const Icon(Icons.add, size: 18),
                            label: Text(l10n.createGig),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              )
            else ...[
              _buildGigSummary(selectedGig),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.sets,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  TextButton.icon(
                    key: const ValueKey<String>('add_set_button'),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(l10n.addSet),
                    onPressed: () => _addSet(selectedGig),
                  ),
                ],
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: selectedGig.sets.length,
                  itemBuilder: (context, index) {
                    final set = selectedGig.sets[index];
                    return _buildSetCard(selectedGig, set, index);
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
