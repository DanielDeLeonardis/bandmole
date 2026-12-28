import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/widgets/bandmole_splash_screen.dart';
import 'package:bandmole/src/features/data_transfer/presentation/views/data_transfer_view.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_cache_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_preferences_provider.dart';
import 'package:bandmole/src/features/preferences/domain/app_themes.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/app_themes_provider.dart';
import 'package:bandmole/src/features/preferences/presentation/widgets/pedal_preferences_card.dart';
import 'package:bandmole/src/features/song_discovery/presentation/widgets/discovery_preferences_card.dart';
import 'package:bandmole/src/navigation/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PreferenceView extends ConsumerWidget {
  const PreferenceView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        EnglishAppLocalizations();
    final metadataPrefs = ref.watch(metadataPreferencesControllerProvider);
    final metadataController = ref.read(
      metadataPreferencesControllerProvider.notifier,
    );
    final themeState = ref.watch(appThemeProvider);
    final isDarkMode =
        (themeState.value?.brightness ?? Theme.of(context).brightness) ==
        Brightness.dark;
    final theme = Theme.of(context);

    final releaseDropdown = InputDecorator(
      decoration: InputDecoration(
        labelText: l10n.metadataPrefsReleaseSelection,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<MetadataReleaseSelectionMode>(
          key: const ValueKey<String>('pref_metadata_release_selection'),
          value: metadataPrefs.releaseSelectionMode,
          isExpanded: true,
          isDense: true,
          items: <DropdownMenuItem<MetadataReleaseSelectionMode>>[
            DropdownMenuItem(
              value: MetadataReleaseSelectionMode.ask,
              child: Text(
                l10n.metadataPrefsReleaseAsk,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: MetadataReleaseSelectionMode.autoEarliest,
              child: Text(
                l10n.metadataPrefsReleaseEarliest,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: MetadataReleaseSelectionMode.autoBestMatch,
              child: Text(
                l10n.metadataPrefsReleaseBest,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          onChanged: (mode) {
            if (mode != null) {
              metadataController.setReleaseSelectionMode(mode);
            }
          },
        ),
      ),
    );

    final noMatchDropdown = InputDecorator(
      decoration: InputDecoration(
        labelText: l10n.metadataPrefsNoMatchBehavior,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<MetadataNoMatchBehavior>(
          key: const ValueKey<String>('pref_metadata_no_match_behavior'),
          value: metadataPrefs.noMatchBehavior,
          isExpanded: true,
          isDense: true,
          items: <DropdownMenuItem<MetadataNoMatchBehavior>>[
            DropdownMenuItem(
              value: MetadataNoMatchBehavior.allowManualEdit,
              child: Text(
                l10n.metadataPrefsNoMatchManual,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: MetadataNoMatchBehavior.showMessageOnly,
              child: Text(
                l10n.metadataPrefsNoMatchMessageOnly,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          onChanged: (behavior) {
            if (behavior != null) {
              metadataController.setNoMatchBehavior(behavior);
            }
          },
        ),
      ),
    );

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).maybePop();
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(l10n.preferences),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(
                height: 1,
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    l10n.themePreferencesHeading,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: SwitchListTile(
                      key: const ValueKey<String>('pref_dark_mode_switch'),
                      secondary: Icon(
                        isDarkMode
                            ? Icons.dark_mode_outlined
                            : Icons.light_mode_outlined,
                      ),
                      title: Text(l10n.prefDarkModeTitle),
                      subtitle: Text(l10n.prefDarkModeSubtitle),
                      value: isDarkMode,
                      onChanged: (dark) {
                        ref
                            .read(appThemeProvider.notifier)
                            .setAppTheme(dark ? AppTheme.dark : AppTheme.light);
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.dataTransferPrefsHeading,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: ListTile(
                      key: const ValueKey<String>('pref_open_data_transfer'),
                      leading: const Icon(Icons.import_export),
                      title: Text(l10n.dataTransferOpenButton),
                      subtitle: Text(l10n.dataTransferOpenSubtitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        final router = GoRouter.maybeOf(context);
                        if (router != null) {
                          context.pushNamed(AppRoutes.dataTransfer);
                        } else {
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => const DataTransferView(),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.metadataPrefsHeading,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwitchListTile(
                            key: const ValueKey<String>(
                              'pref_metadata_filename_matching',
                            ),
                            title: Text(l10n.metadataPrefsFilenameMatching),
                            subtitle: Text(
                              l10n.metadataPrefsFilenameMatchingSubtitle,
                            ),
                            value: metadataPrefs.enableFilenameMatching,
                            onChanged:
                                metadataController.setEnableFilenameMatching,
                          ),
                          SwitchListTile(
                            key: const ValueKey<String>(
                              'pref_metadata_auto_lookup',
                            ),
                            title: Text(l10n.metadataPrefsAutomaticLookup),
                            subtitle: Text(
                              l10n.metadataPrefsAutomaticLookupSubtitle,
                            ),
                            value: metadataPrefs.enableAutomaticLookup,
                            onChanged:
                                metadataController.setEnableAutomaticLookup,
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final textScale = MediaQuery.textScalerOf(
                                  context,
                                ).scale(1.0);
                                if (constraints.maxWidth >= 640 &&
                                    textScale <= 1.2) {
                                  return Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: releaseDropdown),
                                      const SizedBox(width: 12),
                                      Expanded(child: noMatchDropdown),
                                    ],
                                  );
                                }
                                return Column(
                                  children: [
                                    releaseDropdown,
                                    const SizedBox(height: 12),
                                    noMatchDropdown,
                                  ],
                                );
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: OutlinedButton.icon(
                                key: const ValueKey<String>(
                                  'pref_metadata_clear_cache',
                                ),
                                onPressed: () async {
                                  await ref
                                      .read(metadataCacheRepositoryProvider)
                                      .clear();
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context)
                                    ..clearSnackBars()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          l10n.metadataPrefsCacheCleared,
                                        ),
                                      ),
                                    );
                                },
                                icon: const Icon(Icons.delete_sweep_outlined),
                                label: Text(l10n.metadataPrefsClearCache),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.discoverPrefsHeading,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DiscoveryPreferencesCard(l10n: l10n),
                  const SizedBox(height: 20),
                  PedalPreferencesCard(l10n: l10n),
                  const SizedBox(height: 20),
                  Text(
                    l10n.aboutBandMoleHeading,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    key: const ValueKey<String>('pref_about_card'),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const BandMoleBrandBadge(size: 44),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.appTitle,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    Text(
                                      l10n.aboutBandMoleVersion('1.0.0'),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme.colorScheme.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton.icon(
                                key: const ValueKey<String>(
                                  'pref_view_licenses_button',
                                ),
                                onPressed: () => showLicensePage(
                                  context: context,
                                  applicationName: l10n.appTitle,
                                  applicationVersion: '1.0.0',
                                  applicationLegalese:
                                      l10n.aboutBandMoleLegalese,
                                  applicationIcon: const Padding(
                                    padding: EdgeInsets.all(8),
                                    child: BandMoleBrandBadge(size: 48),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.description_outlined,
                                  size: 16,
                                ),
                                label: Text(l10n.aboutBandMoleLicenses),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            l10n.aboutBandMoleSummary,
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.aboutBandMoleLicense,
                            key: const ValueKey<String>(
                              'pref_about_license_text',
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.aboutBandMoleAttribution,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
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
          ),
        ),
      ),
    );
  }
}
