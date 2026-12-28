import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_relink_matcher.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_path_utils.dart';
import 'package:flutter/material.dart';

class SongRelinkDialog extends StatefulWidget {
  final GigSong song;
  final List<SongFile> availableSongs;
  final String? rootDirectory;

  const SongRelinkDialog({
    super.key,
    required this.song,
    this.availableSongs = const <SongFile>[],
    this.rootDirectory,
  });

  @override
  State<SongRelinkDialog> createState() => _SongRelinkDialogState();
}

class _SongRelinkDialogState extends State<SongRelinkDialog> {
  late final TextEditingController _pathController;
  final TextEditingController _libraryFilterController =
      TextEditingController();
  late final List<SongRelinkSuggestion> _suggestions;
  String? _selectedRelativePath;

  AppLocalizations get _l10n =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      EnglishAppLocalizations();

  @override
  void initState() {
    super.initState();
    _suggestions = SongRelinkMatcher.suggest(
      brokenRelativePath: widget.song.relativePath,
      availableSongs: widget.availableSongs,
      rootDirectory: widget.rootDirectory,
    );
    final autoPick = SongRelinkMatcher.singleHighConfidenceMatch(_suggestions);
    final initialPath = autoPick?.relativePath ?? widget.song.relativePath;
    _selectedRelativePath = autoPick?.relativePath;
    _pathController = TextEditingController(text: initialPath);
  }

  String _reasonLabel(AppLocalizations l10n, SongRelinkMatchReason reason) {
    switch (reason) {
      case SongRelinkMatchReason.movedToAnotherFolder:
        return l10n.relinkReasonMoved;
      case SongRelinkMatchReason.convertedExtension:
        return l10n.relinkReasonConverted;
      case SongRelinkMatchReason.similarFilename:
        return l10n.relinkReasonSimilar;
    }
  }

  @override
  void dispose() {
    _pathController.dispose();
    _libraryFilterController.dispose();
    super.dispose();
  }

  String _relativeSongPath(SongFile song) =>
      SongPathUtils.relativePath(song, widget.rootDirectory);

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final cs = Theme.of(context).colorScheme;
    final filterQuery = _libraryFilterController.text.trim().toLowerCase();
    final available = filterQuery.isEmpty
        ? widget.availableSongs
        : widget.availableSongs
              .where(
                (item) => _relativeSongPath(
                  item,
                ).toLowerCase().contains(filterQuery),
              )
              .toList(growable: false);

    final listHeight = (MediaQuery.sizeOf(context).height * 0.28).clamp(
      96.0,
      200.0,
    );

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      title: Text(l10n.relinkSong),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.relinkBrokenLinkLabel(widget.song.relativePath),
              style: TextStyle(color: cs.error, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _pathController,
              decoration: InputDecoration(
                labelText: l10n.relinkTargetPathLabel,
                border: const OutlineInputBorder(),
              ),
              onChanged: (val) => setState(() => _selectedRelativePath = val),
            ),
            if (_suggestions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                l10n.relinkSuggestedHeading,
                key: const ValueKey<String>('relink_suggested_heading'),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < _suggestions.length; i++)
                Card(
                  margin: const EdgeInsets.only(bottom: 4),
                  color: _pathController.text == _suggestions[i].relativePath
                      ? cs.primaryContainer
                      : null,
                  child: ListTile(
                    key: ValueKey<String>('relink_suggestion_$i'),
                    dense: true,
                    title: Text(
                      _suggestions[i].relativePath,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(_reasonLabel(l10n, _suggestions[i].reason)),
                    trailing: Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(l10n.relinkMatchScore(_suggestions[i].score)),
                    ),
                    onTap: () {
                      setState(() {
                        _selectedRelativePath = _suggestions[i].relativePath;
                        _pathController.text = _suggestions[i].relativePath;
                      });
                    },
                  ),
                ),
            ],
            if (widget.availableSongs.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                _suggestions.isNotEmpty
                    ? l10n.relinkAllLibraryHeading
                    : l10n.relinkSelectFromLibrary,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (widget.availableSongs.length > 5) ...[
                const SizedBox(height: 6),
                TextField(
                  key: const ValueKey<String>('relink_library_filter'),
                  controller: _libraryFilterController,
                  decoration: InputDecoration(
                    hintText: l10n.relinkSearchLibraryHint,
                    prefixIcon: const Icon(Icons.search, size: 18),
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              const SizedBox(height: 6),
              SizedBox(
                height: listHeight,
                width: double.maxFinite,
                child: Material(
                  color: cs.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: cs.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListView.builder(
                    itemCount: available.length,
                    itemBuilder: (context, index) {
                      final item = available[index];
                      final relPath = _relativeSongPath(item);
                      final isSelected =
                          _selectedRelativePath == relPath ||
                          _pathController.text == relPath;
                      return ListTile(
                        dense: true,
                        selected: isSelected,
                        title: Text(item.namePath.split(RegExp(r'[\\/]+')).last),
                        subtitle: Text(relPath),
                        onTap: () {
                          setState(() {
                            _selectedRelativePath = relPath;
                            _pathController.text = relPath;
                          });
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            final path = _pathController.text.trim();
            if (path.isNotEmpty) {
              Navigator.of(context).pop(path);
            }
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
