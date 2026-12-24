import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';

/// Reference dialog explaining the technique characters that appear after fret
/// numbers in Guitar Licks TAB (such as `15p`, `7/`, `8r`, `5h`, `7b`, `9\`,
/// `5~`) as well as open strings (`0`) and simultaneous notes (`+`).
class LickTabHelpDialog extends StatelessWidget {
  const LickTabHelpDialog({super.key, required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final entries = <_TabTechniqueHelpEntry>[
      _TabTechniqueHelpEntry(
        id: 'h',
        symbol: 'h',
        title: l10n.licksTabHelpHammerOnTitle,
        example: '5h--7',
        description: l10n.licksTabHelpHammerOnDesc,
      ),
      _TabTechniqueHelpEntry(
        id: 'p',
        symbol: 'p',
        title: l10n.licksTabHelpPullOffTitle,
        example: '15p--12',
        description: l10n.licksTabHelpPullOffDesc,
      ),
      _TabTechniqueHelpEntry(
        id: 'b',
        symbol: 'b',
        title: l10n.licksTabHelpBendTitle,
        example: '7b',
        description: l10n.licksTabHelpBendDesc,
      ),
      _TabTechniqueHelpEntry(
        id: 'r',
        symbol: 'r',
        title: l10n.licksTabHelpReleaseTitle,
        example: '8r',
        description: l10n.licksTabHelpReleaseDesc,
      ),
      _TabTechniqueHelpEntry(
        id: 'slide_up',
        symbol: '/',
        title: l10n.licksTabHelpSlideUpTitle,
        example: '7/--9',
        description: l10n.licksTabHelpSlideUpDesc,
      ),
      _TabTechniqueHelpEntry(
        id: 'slide_down',
        symbol: r'\',
        title: l10n.licksTabHelpSlideDownTitle,
        example: r'9\--7',
        description: l10n.licksTabHelpSlideDownDesc,
      ),
      _TabTechniqueHelpEntry(
        id: 'vibrato',
        symbol: '~',
        title: l10n.licksTabHelpVibratoTitle,
        example: '5~',
        description: l10n.licksTabHelpVibratoDesc,
      ),
      _TabTechniqueHelpEntry(
        id: 'open',
        symbol: '0',
        title: l10n.licksTabHelpOpenStringTitle,
        example: '0',
        description: l10n.licksTabHelpOpenStringDesc,
      ),
      _TabTechniqueHelpEntry(
        id: 'double_stop',
        symbol: '+',
        title: l10n.licksTabHelpDoubleStopTitle,
        example: '3:5+2:5',
        description: l10n.licksTabHelpDoubleStopDesc,
      ),
    ];

    return Dialog(
      key: const ValueKey<String>('lick_tab_help_dialog'),
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.licksTabHelpTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey<String>('lick_tab_help_close'),
                    tooltip: l10n.chartsClose,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                l10n.licksTabHelpIntro,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return Container(
                      key: ValueKey<String>('lick_tab_help_item_${entry.id}'),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLowest,
                        border: Border.all(color: cs.outlineVariant),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: cs.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              entry.symbol,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontFamily: 'Consolas',
                                fontWeight: FontWeight.w700,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      entry.title,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: cs.secondaryContainer,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${l10n.licksTabHelpExampleLabel}: ${entry.example}',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              fontFamily: 'Consolas',
                                              fontWeight: FontWeight.w600,
                                              color: cs.onSecondaryContainer,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  entry.description,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton(
                  key: const ValueKey<String>('lick_tab_help_done'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.chartsClose),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabTechniqueHelpEntry {
  const _TabTechniqueHelpEntry({
    required this.id,
    required this.symbol,
    required this.title,
    required this.example,
    required this.description,
  });

  final String id;
  final String symbol;
  final String title;
  final String example;
  final String description;
}
