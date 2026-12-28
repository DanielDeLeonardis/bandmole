import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:flutter/material.dart';

class ChordProOutlinePanel extends StatelessWidget {
  const ChordProOutlinePanel({
    super.key,
    required this.sections,
    required this.directives,
    required this.enabled,
    required this.l10n,
    required this.onMoveSection,
    required this.onJumpToLine,
    this.songSlices = const <ChordProSongSlice>[],
  });

  final List<ChordProSectionRange> sections;
  final List<ChordProEntry> directives;
  final List<ChordProSongSlice> songSlices;
  final bool enabled;
  final AppLocalizations l10n;
  final void Function(int oldIndex, int newIndex) onMoveSection;
  final ValueChanged<int> onJumpToLine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.account_tree_outlined,
              size: 16,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 6),
            Text(
              l10n.editorOutline,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (songSlices.length > 1) ...[
          const SizedBox(height: 6),
          Text(
            l10n.outlineSongsInFile,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            key: const ValueKey<String>('outline_song_slices'),
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final slice in songSlices)
                ActionChip(
                  key: ValueKey<String>('outline_song_${slice.index}'),
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '${slice.index + 1}. ${slice.title}',
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () => onJumpToLine(slice.startLine),
                ),
            ],
          ),
          const Divider(),
        ],
        Expanded(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            itemCount: sections.length,
            onReorderItem: onMoveSection,
            itemBuilder: (context, index) {
              final section = sections[index];
              final canMoveUp =
                  enabled &&
                  index > 0 &&
                  sections[index - 1].songIndex == section.songIndex;
              final canMoveDown =
                  enabled &&
                  index < sections.length - 1 &&
                  sections[index + 1].songIndex == section.songIndex;
              return ListTile(
                key: ValueKey<String>('section_$index'),
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: enabled
                    ? ReorderableDragStartListener(
                        index: index,
                        child: const Icon(Icons.drag_handle, size: 18),
                      )
                    : const Icon(Icons.segment, size: 18),
                title: Text(section.label, overflow: TextOverflow.ellipsis),
                subtitle: Text(l10n.editorLine(section.start + 1)),
                onTap: () => onJumpToLine(section.start),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: ValueKey<String>('section_up_$index'),
                      tooltip: l10n.editorMoveSectionUp,
                      icon: const Icon(Icons.arrow_upward, size: 16),
                      visualDensity: VisualDensity.compact,
                      onPressed: canMoveUp
                          ? () => onMoveSection(index, index - 1)
                          : null,
                    ),
                    IconButton(
                      key: ValueKey<String>('section_down_$index'),
                      tooltip: l10n.editorMoveSectionDown,
                      icon: const Icon(Icons.arrow_downward, size: 16),
                      visualDensity: VisualDensity.compact,
                      onPressed: canMoveDown
                          ? () => onMoveSection(index, index + 1)
                          : null,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const Divider(height: 12),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            l10n.editorDirectives,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: directives.length,
            itemBuilder: (context, index) {
              final entry = directives[index];
              return ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text(entry.name, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  entry.value ?? '',
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => onJumpToLine(entry.line),
              );
            },
          ),
        ),
      ],
    );
  }
}
