import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/song_discovery/data/github_discovery_source.dart';
import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';
import 'package:bandmole/src/features/song_discovery/presentation/providers/discovery_cache_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Preferences card for managing custom JSON catalog URLs / public GitHub
/// ChordPro repositories and clearing the online discovery catalog cache.
class DiscoveryPreferencesCard extends ConsumerStatefulWidget {
  const DiscoveryPreferencesCard({super.key, required this.l10n});

  final AppLocalizations l10n;

  @override
  ConsumerState<DiscoveryPreferencesCard> createState() =>
      _DiscoveryPreferencesCardState();
}

class _DiscoveryPreferencesCardState
    extends ConsumerState<DiscoveryPreferencesCard> {
  List<CustomDiscoverySourceConfig> _sources =
      const <CustomDiscoverySourceConfig>[];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadSources();
    });
  }

  Future<void> _loadSources() async {
    try {
      final list = await ref
          .read(discoveryCacheRepositoryProvider)
          .loadCustomSources();
      if (!mounted) return;
      setState(() {
        _sources = list;
        _errorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = widget.l10n.discoverPrefsActionError);
    }
  }

  Future<void> _openAddSourceDialog() async {
    final l10n = widget.l10n;
    final added = await showDialog<CustomDiscoverySourceConfig>(
      context: context,
      builder: (_) => _AddDiscoverySourceDialog(l10n: l10n),
    );
    if (!mounted || added == null) return;
    try {
      await ref.read(discoveryCacheRepositoryProvider).saveCustomSource(added);
      if (!mounted) return;
      await _loadSources();
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = widget.l10n.discoverPrefsActionError);
    }
  }

  Future<void> _toggleSource(CustomDiscoverySourceConfig source) async {
    try {
      await ref
          .read(discoveryCacheRepositoryProvider)
          .saveCustomSource(source.copyWith(enabled: !source.enabled));
      await _loadSources();
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = widget.l10n.discoverPrefsActionError);
    }
  }

  Future<void> _deleteSource(String id) async {
    try {
      await ref.read(discoveryCacheRepositoryProvider).deleteCustomSource(id);
      await _loadSources();
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = widget.l10n.discoverPrefsActionError);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataTransferImportRevisionProvider, (previous, next) {
      if (previous != null && next != previous) {
        _loadSources();
      }
    });
    final l10n = widget.l10n;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Card(
      key: const ValueKey<String>('pref_discovery_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.discoverPrefsCustomSourcesSubtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                key: const ValueKey<String>('pref_discovery_error'),
                style: theme.textTheme.bodySmall?.copyWith(color: cs.error),
              ),
            ],
            const SizedBox(height: 10),
            if (_sources.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  l10n.discoverPrefsNoCustomSources,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (final src in _sources)
                ListTile(
                  key: ValueKey<String>('pref_discovery_source_${src.id}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Checkbox(
                    value: src.enabled,
                    onChanged: (_) => _toggleSource(src),
                  ),
                  title: Text(src.name),
                  subtitle: Text(
                    src.url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    key: ValueKey<String>('pref_discovery_delete_${src.id}'),
                    tooltip: l10n.discoverPrefsDeleteSourceTooltip,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () => _deleteSource(src.id),
                  ),
                ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  key: const ValueKey<String>('pref_discovery_add_button'),
                  onPressed: _openAddSourceDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l10n.discoverPrefsAddSource),
                ),
                OutlinedButton.icon(
                  key: const ValueKey<String>('pref_discovery_clear_cache'),
                  onPressed: () async {
                    try {
                      await ref
                          .read(discoveryCacheRepositoryProvider)
                          .clearCache();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(l10n.discoverPrefsCacheCleared),
                          ),
                        );
                    } catch (_) {
                      if (!mounted) return;
                      setState(
                        () => _errorMessage = l10n.discoverPrefsActionError,
                      );
                    }
                  },
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: Text(l10n.discoverPrefsClearCache),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AddDiscoverySourceDialog extends StatefulWidget {
  const _AddDiscoverySourceDialog({required this.l10n});

  final AppLocalizations l10n;

  @override
  State<_AddDiscoverySourceDialog> createState() =>
      _AddDiscoverySourceDialogState();
}

class _AddDiscoverySourceDialogState extends State<_AddDiscoverySourceDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  CustomSourceKind _kind = CustomSourceKind.jsonCatalog;
  String? _errorText;

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = widget.l10n;
    final name = _nameController.text.trim();
    final url = _urlController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = l10n.discoverPrefsValidationNameRequired);
      return;
    }
    if (url.isEmpty) {
      setState(() => _errorText = l10n.discoverPrefsValidationUrlRequired);
      return;
    }
    if (_kind == CustomSourceKind.jsonCatalog) {
      final uri = Uri.tryParse(url);
      if (uri == null ||
          (uri.scheme != 'http' && uri.scheme != 'https') ||
          uri.host.trim().isEmpty) {
        setState(
          () => _errorText = l10n.discoverPrefsValidationInvalidJsonUrl,
        );
        return;
      }
    } else if (GitHubRepoSpec.tryParse(url) == null) {
      setState(
        () => _errorText = l10n.discoverPrefsValidationInvalidGithubRepo,
      );
      return;
    }
    Navigator.of(context).pop(
      CustomDiscoverySourceConfig(
        id: 'src_${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        url: url,
        kind: _kind,
        enabled: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      key: const ValueKey<String>('pref_discovery_add_dialog'),
      title: Text(l10n.discoverPrefsAddSource),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey<String>('pref_discovery_name_input'),
                controller: _nameController,
                onChanged: (_) {
                  if (_errorText != null) setState(() => _errorText = null);
                },
                decoration: InputDecoration(
                  labelText: l10n.discoverPrefsSourceName,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey<String>('pref_discovery_url_input'),
                controller: _urlController,
                onChanged: (_) {
                  if (_errorText != null) setState(() => _errorText = null);
                },
                decoration: InputDecoration(
                  labelText: l10n.discoverPrefsSourceUrl,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<CustomSourceKind>(
                key: const ValueKey<String>('pref_discovery_kind_dropdown'),
                initialValue: _kind,
                isDense: true,
                isExpanded: true,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                items: <DropdownMenuItem<CustomSourceKind>>[
                  DropdownMenuItem(
                    value: CustomSourceKind.jsonCatalog,
                    child: Text(
                      l10n.discoverPrefsSourceKindJson,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: CustomSourceKind.githubRepo,
                    child: Text(
                      l10n.discoverPrefsSourceKindGithub,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _kind = value;
                      _errorText = null;
                    });
                  }
                },
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorText!,
                  key: const ValueKey<String>('pref_discovery_dialog_error'),
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: cs.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey<String>('pref_discovery_add_confirm'),
          onPressed: _submit,
          child: Text(l10n.discoverPrefsAddSource),
        ),
      ],
    );
  }
}
