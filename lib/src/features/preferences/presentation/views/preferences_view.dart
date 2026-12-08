import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/data_transfer/presentation/views/data_transfer_view.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_cache_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_preferences_provider.dart';
import 'package:bandmole/src/features/preferences/domain/app_themes.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/app_themes_provider.dart';
import 'package:bandmole/src/navigation/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class PreferenceView extends ConsumerWidget {
  const PreferenceView({super.key});

  String _localizedThemeLabel(AppTheme theme, AppLocalizations l10n) {
    switch (theme) {
      case AppTheme.greenLight:
        return l10n.themeGreenLight;
      case AppTheme.greenDark:
        return l10n.themeGreenDark;
      case AppTheme.blueLight:
        return l10n.themeBlueLight;
      case AppTheme.blueDark:
        return l10n.themeBlueDark;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        EnglishAppLocalizations();
    final metadataPrefs = ref.watch(metadataPreferencesControllerProvider);
    final metadataController = ref.read(
      metadataPreferencesControllerProvider.notifier,
    );
    final theme = Theme.of(context);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).maybePop();
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(title: Text(l10n.preferences)),
          body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            l10n.themePreferencesHeading,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...AppTheme.values.map(
            (itemAppTheme) => Card(
              color: appThemeData[itemAppTheme]!.primaryColor,
              child: ListTile(
                title: Text(
                  _localizedThemeLabel(itemAppTheme, l10n),
                  style: appThemeData[itemAppTheme]!.textTheme.bodyLarge,
                ),
                onTap: () {
                  ref
                      .read(appThemeProvider.notifier)
                      .setAppTheme(itemAppTheme);
                },
              ),
            ),
          ),
          const Divider(height: 32),
          Text(
            l10n.metadataPrefsHeading,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const ValueKey<String>('pref_metadata_filename_matching'),
            title: Text(l10n.metadataPrefsFilenameMatching),
            subtitle: Text(l10n.metadataPrefsFilenameMatchingSubtitle),
            value: metadataPrefs.enableFilenameMatching,
            onChanged: metadataController.setEnableFilenameMatching,
          ),
          SwitchListTile(
            key: const ValueKey<String>('pref_metadata_auto_lookup'),
            title: Text(l10n.metadataPrefsAutomaticLookup),
            subtitle: Text(l10n.metadataPrefsAutomaticLookupSubtitle),
            value: metadataPrefs.enableAutomaticLookup,
            onChanged: metadataController.setEnableAutomaticLookup,
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<MetadataReleaseSelectionMode>(
            key: const ValueKey<String>('pref_metadata_release_selection'),
            initialValue: metadataPrefs.releaseSelectionMode,
            decoration: InputDecoration(
              labelText: l10n.metadataPrefsReleaseSelection,
              border: const OutlineInputBorder(),
            ),
            items: <DropdownMenuItem<MetadataReleaseSelectionMode>>[
              DropdownMenuItem(
                value: MetadataReleaseSelectionMode.ask,
                child: Text(l10n.metadataPrefsReleaseAsk),
              ),
              DropdownMenuItem(
                value: MetadataReleaseSelectionMode.autoEarliest,
                child: Text(l10n.metadataPrefsReleaseEarliest),
              ),
              DropdownMenuItem(
                value: MetadataReleaseSelectionMode.autoBestMatch,
                child: Text(l10n.metadataPrefsReleaseBest),
              ),
            ],
            onChanged: (mode) {
              if (mode != null) {
                metadataController.setReleaseSelectionMode(mode);
              }
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<MetadataNoMatchBehavior>(
            key: const ValueKey<String>('pref_metadata_no_match_behavior'),
            initialValue: metadataPrefs.noMatchBehavior,
            decoration: InputDecoration(
              labelText: l10n.metadataPrefsNoMatchBehavior,
              border: const OutlineInputBorder(),
            ),
            items: <DropdownMenuItem<MetadataNoMatchBehavior>>[
              DropdownMenuItem(
                value: MetadataNoMatchBehavior.allowManualEdit,
                child: Text(l10n.metadataPrefsNoMatchManual),
              ),
              DropdownMenuItem(
                value: MetadataNoMatchBehavior.showMessageOnly,
                child: Text(l10n.metadataPrefsNoMatchMessageOnly),
              ),
            ],
            onChanged: (behavior) {
              if (behavior != null) {
                metadataController.setNoMatchBehavior(behavior);
              }
            },
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              key: const ValueKey<String>('pref_metadata_clear_cache'),
              onPressed: () async {
                await ref.read(metadataCacheRepositoryProvider).clear();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                  ..clearSnackBars()
                  ..showSnackBar(
                    SnackBar(content: Text(l10n.metadataPrefsCacheCleared)),
                  );
              },
              icon: const Icon(Icons.delete_sweep_outlined),
              label: Text(l10n.metadataPrefsClearCache),
            ),
          ),
          const Divider(height: 32),
          Text(
            l10n.dataTransferPrefsHeading,
            style: theme.textTheme.titleMedium,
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
        ],
      ),
        ),
      ),
    );
  }
}
