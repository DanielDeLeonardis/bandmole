import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/data_transfer/presentation/data_transfer_l10n.dart';
import 'package:flutter/material.dart';

class ConflictResolutionDialog extends StatelessWidget {
  const ConflictResolutionDialog({
    super.key,
    required this.conflict,
    required this.l10n,
  });

  final ImportConflict conflict;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = DataTransferL10n.conflictLabel(conflict, l10n);
    final existingSummary = DataTransferL10n.conflictExistingSummary(
      conflict,
      l10n,
    );
    final incomingSummary = DataTransferL10n.conflictIncomingSummary(
      conflict,
      l10n,
    );
    return AlertDialog(
      key: const ValueKey<String>('data_transfer_conflict_dialog'),
      icon: Icon(
        Icons.warning_amber_rounded,
        color: theme.colorScheme.error,
        size: 32,
      ),
      title: Text(l10n.dataTransferConflictTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.dataTransferConflictBody(label)),
          const SizedBox(height: 12),
          Text(
            l10n.dataTransferConflictExisting(existingSummary),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.dataTransferConflictIncoming(incomingSummary),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey<String>('conflict_cancel_button'),
          onPressed: () => Navigator.of(context).pop(ConflictDecision.cancel),
          child: Text(l10n.cancel),
        ),
        TextButton(
          key: const ValueKey<String>('conflict_skip_all_button'),
          onPressed: () => Navigator.of(context).pop(ConflictDecision.skipAll),
          child: Text(l10n.dataTransferActionSkipAll),
        ),
        TextButton(
          key: const ValueKey<String>('conflict_overwrite_all_button'),
          onPressed: () =>
              Navigator.of(context).pop(ConflictDecision.overwriteAll),
          child: Text(l10n.dataTransferActionOverwriteAll),
        ),
        OutlinedButton(
          key: const ValueKey<String>('conflict_skip_button'),
          onPressed: () => Navigator.of(context).pop(ConflictDecision.skip),
          child: Text(l10n.dataTransferActionSkip),
        ),
        FilledButton(
          key: const ValueKey<String>('conflict_overwrite_button'),
          onPressed: () =>
              Navigator.of(context).pop(ConflictDecision.overwrite),
          child: Text(l10n.dataTransferActionOverwrite),
        ),
      ],
    );
  }
}
