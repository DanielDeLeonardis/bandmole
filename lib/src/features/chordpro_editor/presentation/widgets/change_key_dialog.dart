import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_key_transposer.dart';
import 'package:flutter/material.dart';

/// Modal dialog allowing the user to pick a target song key (preserving Major
/// or Minor quality), inspect the exact semitone shift and chord transposition
/// count, and confirm permanent ChordPro source transposition.
class ChangeKeyDialog extends StatefulWidget {
  const ChangeKeyDialog({
    super.key,
    required this.document,
    required this.currentKey,
    required this.l10n,
    this.cursorOffset,
  });

  final ChordProDocument document;
  final ChordProKeySpec currentKey;
  final AppLocalizations l10n;
  final int? cursorOffset;

  @override
  State<ChangeKeyDialog> createState() => _ChangeKeyDialogState();
}

class _ChangeKeyDialogState extends State<ChangeKeyDialog> {
  late final List<String> _options;
  late String _selectedKey;

  @override
  void initState() {
    super.initState();
    final baseOptions = widget.currentKey.isMinor
        ? ChordProKeySpec.minorKeyOptions
        : ChordProKeySpec.majorKeyOptions;
    final current = widget.currentKey.canonicalName;
    _options = baseOptions.contains(current)
        ? baseOptions
        : <String>[current, ...baseOptions];
    _selectedKey = current;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = widget.l10n;
    final preview = widget.document.transposeToKey(
      targetKey: _selectedKey,
      cursorOffset: widget.cursorOffset,
    );
    final isSameCanonical = _selectedKey == widget.currentKey.canonicalName;
    final shiftText = preview.semitones > 0
        ? '+${preview.semitones}'
        : '${preview.semitones}';

    return AlertDialog(
      key: const ValueKey<String>('editor_change_key_dialog'),
      title: Text(l10n.editorChangeKeyTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  l10n.editorChangeKeyCurrentLabel(
                    widget.currentKey.canonicalName,
                  ),
                  key: const ValueKey<String>('change_key_current_label'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const ValueKey<String>('change_key_target_dropdown'),
                initialValue: _selectedKey,
                decoration: InputDecoration(
                  labelText: l10n.editorChangeKeyTargetLabel,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                items: _options
                    .map(
                      (option) => DropdownMenuItem<String>(
                        value: option,
                        child: Text(option),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedKey = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              Text(
                l10n.editorChangeKeySemitoneShift(shiftText),
                key: const ValueKey<String>('change_key_shift_label'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              if (preview.semitones == 0)
                Text(
                  l10n.editorChangeKeyNoShiftHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                l10n.editorChangeKeyPreviewSummary(
                  preview.toKey,
                  preview.transposedChordCount,
                  preview.transposedDefineCount,
                ),
                key: const ValueKey<String>('change_key_preview_summary'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey<String>('change_key_cancel_button'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey<String>('change_key_apply_button'),
          onPressed: isSameCanonical
              ? null
              : () => Navigator.of(context).pop(preview),
          child: Text(l10n.editorChangeKeyApply),
        ),
      ],
    );
  }
}
