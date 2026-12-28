import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/preferences/domain/pedal_bindings.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/pedal_bindings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Non-scrollable settings card inside [PreferenceView] for configuring
/// Bluetooth HID stage foot-pedal key bindings.
class PedalPreferencesCard extends ConsumerWidget {
  const PedalPreferencesCard({super.key, required this.l10n});

  final AppLocalizations l10n;

  String _actionLabel(PedalAction action) {
    switch (action) {
      case PedalAction.toggleScroll:
        return l10n.pedalActionToggleScroll;
      case PedalAction.scrollPageDown:
        return l10n.pedalActionPageDown;
      case PedalAction.scrollPageUp:
        return l10n.pedalActionPageUp;
      case PedalAction.nextSong:
        return l10n.pedalActionNextSong;
      case PedalAction.previousSong:
        return l10n.pedalActionPreviousSong;
    }
  }

  String _keyLabel(PedalKeyOption option) =>
      option == PedalKeyOption.none ? l10n.pedalKeyNone : option.label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final bindings = ref.watch(pedalBindingsProvider);
    final controller = ref.read(pedalBindingsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.pedalPrefsHeading,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          key: const ValueKey<String>('pref_pedal_card'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  key: const ValueKey<String>('pref_pedal_enable_switch'),
                  secondary: const Icon(Icons.bluetooth_connected_outlined),
                  title: Text(l10n.pedalPrefsEnableTitle),
                  subtitle: Text(l10n.pedalPrefsEnableSubtitle),
                  value: bindings.enabled,
                  onChanged: controller.setEnabled,
                ),
                if (bindings.enabled) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${l10n.pedalPrefsPresetsLabel}:',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        ActionChip(
                          key: const ValueKey<String>(
                            'pref_pedal_preset_airturn',
                          ),
                          label: Text(l10n.pedalPresetAirTurn),
                          onPressed: () => controller.applyPreset(
                            PedalBindings.airTurnPageFlip(enabled: true),
                          ),
                        ),
                        ActionChip(
                          key: const ValueKey<String>('pref_pedal_preset_arrows'),
                          label: Text(l10n.pedalPresetSetlistArrows),
                          onPressed: () => controller.applyPreset(
                            PedalBindings.setlistArrows(enabled: true),
                          ),
                        ),
                        TextButton(
                          key: const ValueKey<String>('pref_pedal_preset_reset'),
                          onPressed: controller.resetDefaults,
                          child: Text(l10n.pedalPresetReset),
                        ),
                      ],
                    ),
                  ),
                  for (final action in PedalAction.values)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: _actionLabel(action),
                          border: const OutlineInputBorder(),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<PedalKeyOption>(
                            key: ValueKey<String>(
                              'pref_pedal_action_${action.id}',
                            ),
                            value: bindings.keyFor(action),
                            isExpanded: true,
                            isDense: true,
                            items: PedalKeyOption.values
                                .map(
                                  (option) => DropdownMenuItem<PedalKeyOption>(
                                    value: option,
                                    child: Text(
                                      _keyLabel(option),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(growable: false),
                            onChanged: (value) {
                              if (value != null) {
                                controller.setActionKey(action, value);
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
