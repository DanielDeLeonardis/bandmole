import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_lookup_service_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_preferences_provider.dart';
import 'package:bandmole/src/features/metadata/presentation/providers/metadata_review_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MetadataReviewRequest {
  const MetadataReviewRequest({required this.chordProText, this.filePath});

  final String chordProText;
  final String? filePath;
}

class MetadataReviewOutcome {
  const MetadataReviewOutcome({
    required this.updatedChordProText,
    required this.appliedFieldCount,
    required this.usedMusicBrainz,
  });

  final String updatedChordProText;
  final int appliedFieldCount;
  final bool usedMusicBrainz;
}

class MetadataReviewView extends ConsumerStatefulWidget {
  const MetadataReviewView({super.key, required this.request});

  final MetadataReviewRequest request;

  @override
  ConsumerState<MetadataReviewView> createState() => _MetadataReviewViewState();
}

class _MetadataReviewViewState extends ConsumerState<MetadataReviewView>
    with SingleTickerProviderStateMixin {
  static const double _wideBreakpoint = 860.0;

  late final TabController _narrowTabController;
  late final MetadataReviewController _controller;
  late final TextEditingController _titleQueryController;
  late final TextEditingController _artistQueryController;
  late final TextEditingController _releaseQueryController;
  final FocusNode _titleQueryFocus = FocusNode();

  late final Map<MetadataField, TextEditingController> _fieldControllers;
  int _lastSyncedVersion = -1;

  AppLocalizations get _l10n =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      EnglishAppLocalizations();

  @override
  void initState() {
    super.initState();
    _narrowTabController = TabController(length: 2, vsync: this);
    final db = ref.read(bandMoleDatabaseProvider);
    _controller = MetadataReviewController(
      chordProText: widget.request.chordProText,
      filePath: widget.request.filePath,
      lookupService: ref.read(metadataLookupServiceProvider),
      loadIgnoredTokens: db?.loadIgnoredFilenameTokens,
    )..addListener(_onControllerChanged);

    _titleQueryController = TextEditingController();
    _artistQueryController = TextEditingController();
    _releaseQueryController = TextEditingController();
    _fieldControllers = <MetadataField, TextEditingController>{
      for (final field in MetadataField.values) field: TextEditingController(),
    };
    _initializeFromPreferences();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    if (_controller.fieldSyncVersion != _lastSyncedVersion) {
      _lastSyncedVersion = _controller.fieldSyncVersion;
      for (final field in MetadataField.values) {
        final desired = _controller.fieldInput(field);
        final editor = _fieldControllers[field]!;
        if (editor.text != desired) {
          editor.text = desired;
        }
      }
    }
    setState(() {});
  }

  Future<void> _initializeFromPreferences() async {
    await ref.read(metadataPreferencesControllerProvider.notifier).load();
    if (!mounted) return;
    final prefs = ref.read(metadataPreferencesControllerProvider);
    final initialQuery = await _controller.loadInitialQuery(prefs);
    if (!mounted) return;
    setState(() {
      _titleQueryController.text = initialQuery.title;
      _artistQueryController.text = initialQuery.artist;
      _releaseQueryController.text = initialQuery.release;
    });
    if (prefs.enableAutomaticLookup && !initialQuery.isEmpty) {
      await _runLookup();
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onControllerChanged)
      ..dispose();
    _narrowTabController.dispose();
    _titleQueryController.dispose();
    _artistQueryController.dispose();
    _releaseQueryController.dispose();
    _titleQueryFocus.dispose();
    for (final controller in _fieldControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  MetadataQuery get _currentQuery => MetadataQuery(
    title: _titleQueryController.text.trim(),
    artist: _artistQueryController.text.trim(),
    release: _releaseQueryController.text.trim(),
  );

  void _fillFromFilename() {
    final parsed = _controller.buildFilenameQuery(enableFilenameMatching: true);
    setState(() {
      _titleQueryController.text = parsed.title;
      _artistQueryController.text = parsed.artist;
      _releaseQueryController.text = parsed.release;
    });
  }

  Future<void> _runLookup({bool forceRefresh = false}) async {
    final query = _currentQuery;
    if (query.isEmpty) return;
    final prefs = ref.read(metadataPreferencesControllerProvider);
    await _controller.runLookup(query, prefs, forceRefresh: forceRefresh);
  }

  void _applyAndClose() {
    if (_controller.selectedFields.isEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(_l10n.metadataNoFieldsSelected)));
      return;
    }
    final updatedText = _controller.applySelected();
    Navigator.of(context).pop(
      MetadataReviewOutcome(
        updatedChordProText: updatedText,
        appliedFieldCount: _controller.selectedFields.length,
        usedMusicBrainz: _controller.usedMusicBrainz,
      ),
    );
  }

  String _fieldLabel(MetadataField field) {
    final l10n = _l10n;
    switch (field) {
      case MetadataField.title:
        return l10n.metadataFieldTitle;
      case MetadataField.artist:
        return l10n.metaArtist;
      case MetadataField.album:
        return l10n.metaAlbum;
      case MetadataField.year:
        return l10n.metaYear;
      case MetadataField.duration:
        return l10n.metaDuration;
      case MetadataField.composer:
        return l10n.metaComposer;
      case MetadataField.lyricist:
        return l10n.metaLyricist;
    }
  }

  Widget _buildSearchPane(MetadataPreferences prefs) {
    final l10n = _l10n;
    final theme = Theme.of(context);
    final result = _controller.lookupResult;
    final selectedCandidate = _controller.selectedCandidate;
    final hasConfident =
        result?.candidates.any(
          (candidate) => candidate.score >= prefs.confidentScoreThreshold,
        ) ??
        false;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Text(l10n.metadataSearchSection, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('metadata_query_title'),
          controller: _titleQueryController,
          focusNode: _titleQueryFocus,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _runLookup(),
          decoration: InputDecoration(
            labelText: l10n.metadataSearchTitleLabel,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('metadata_query_artist'),
          controller: _artistQueryController,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _runLookup(),
          decoration: InputDecoration(
            labelText: l10n.metadataSearchArtistLabel,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('metadata_query_release'),
          controller: _releaseQueryController,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _runLookup(),
          decoration: InputDecoration(
            labelText: l10n.metadataSearchReleaseLabel,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              key: const ValueKey<String>('metadata_search_button'),
              onPressed: _controller.searching ? null : () => _runLookup(),
              icon: const Icon(Icons.search),
              label: Text(l10n.metadataSearchButton),
            ),
            OutlinedButton.icon(
              key: const ValueKey<String>('metadata_refresh_button'),
              onPressed: _controller.searching
                  ? null
                  : () => _runLookup(forceRefresh: true),
              icon: const Icon(Icons.refresh),
              label: Text(l10n.metadataRefreshButton),
            ),
            if (widget.request.filePath != null)
              TextButton.icon(
                key: const ValueKey<String>('metadata_fill_filename_button'),
                onPressed: _fillFromFilename,
                icon: const Icon(Icons.description_outlined),
                label: Text(l10n.metadataUseFilenameButton),
              ),
          ],
        ),
        if (_controller.searching || _controller.enrichingCredits) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
          const SizedBox(height: 6),
          Text(
            l10n.metadataLoadingStatus,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (result != null) ...[
          const SizedBox(height: 12),
          if (result.fromCache)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                key: const ValueKey<String>('metadata_cached_badge'),
                children: [
                  const Icon(Icons.offline_pin_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.metadataCachedNotice,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          if (result.status == MetadataLookupStatus.offline)
            Card(
              key: const ValueKey<String>('metadata_offline_banner'),
              color: theme.colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_off),
                    const SizedBox(width: 8),
                    Expanded(child: Text(l10n.metadataOfflineNotice)),
                  ],
                ),
              ),
            ),
          if (result.status == MetadataLookupStatus.error)
            Card(
              key: const ValueKey<String>('metadata_error_banner'),
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  l10n.metadataLookupError(result.errorMessage ?? ''),
                  style: TextStyle(color: theme.colorScheme.onErrorContainer),
                ),
              ),
            ),
          if (result.status == MetadataLookupStatus.noMatch ||
              (result.status == MetadataLookupStatus.matched && !hasConfident))
            Card(
              key: const ValueKey<String>('metadata_no_match_banner'),
              color: theme.colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.metadataNoMatchMessage,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      prefs.noMatchBehavior ==
                              MetadataNoMatchBehavior.allowManualEdit
                          ? l10n.metadataNoMatchManualHint
                          : l10n.metadataNoMatchDisabledHint,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          if (result.candidates.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              l10n.metadataCandidatesHeading(result.candidates.length),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            ...List<Widget>.generate(result.candidates.length, (index) {
              final candidate = result.candidates[index];
              final isSelected = _controller.selectedCandidateIndex == index;
              final subtitleParts = <String>[
                if (candidate.metadata.artist != null)
                  candidate.metadata.artist!,
                if (candidate.selectedRelease != null)
                  candidate.selectedRelease!.displayLabel
                else if (candidate.metadata.album != null)
                  candidate.metadata.album!,
                if (candidate.metadata.duration != null)
                  candidate.metadata.duration!,
              ];
              return Card(
                key: ValueKey<String>('metadata_candidate_$index'),
                color: isSelected ? theme.colorScheme.primaryContainer : null,
                child: ListTile(
                  selected: isSelected,
                  title: Text(candidate.metadata.title ?? ''),
                  subtitle: subtitleParts.isEmpty
                      ? null
                      : Text(subtitleParts.join(' · ')),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: candidate.score >= prefs.confidentScoreThreshold
                          ? theme.colorScheme.primaryContainer
                          : candidate.score >= 50
                          ? theme.colorScheme.tertiaryContainer
                          : theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      l10n.metadataMatchScore(candidate.score),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: candidate.score >= prefs.confidentScoreThreshold
                            ? theme.colorScheme.onPrimaryContainer
                            : candidate.score >= 50
                            ? theme.colorScheme.onTertiaryContainer
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  onTap: () => _controller.selectCandidate(index, prefs),
                ),
              );
            }),
          ],
          if (selectedCandidate != null &&
              selectedCandidate.releases.length > 1) ...[
            const SizedBox(height: 10),
            InputDecorator(
              decoration: InputDecoration(
                labelText: l10n.metadataReleaseLabel,
                border: const OutlineInputBorder(),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  key: const ValueKey<String>('metadata_release_selector'),
                  value: selectedCandidate.releases.any(
                        (r) => r.id == selectedCandidate.selectedRelease?.id,
                      )
                      ? selectedCandidate.selectedRelease?.id
                      : selectedCandidate.releases.first.id,
                  isExpanded: true,
                  isDense: true,
                  items: selectedCandidate.releases
                      .map(
                        (release) => DropdownMenuItem<String>(
                          value: release.id,
                          child: Text(
                            release.displayLabel,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    if (value != null) _controller.selectRelease(value);
                  },
                ),
              ),
            ),
          ],
          if (result.candidates.isNotEmpty || _controller.usedMusicBrainz) ...[
            const SizedBox(height: 12),
            Row(
              key: const ValueKey<String>('metadata_attribution_banner'),
              children: [
                const Icon(Icons.info_outline, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.metadataAttribution,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildReviewPane(MetadataPreferences prefs) {
    final l10n = _l10n;
    final theme = Theme.of(context);
    final manualBlocked = _controller.isManualEditBlocked(prefs);

    if (manualBlocked) {
      return Center(
        key: const ValueKey<String>('metadata_manual_disabled_view'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.search_off, size: 40),
              const SizedBox(height: 12),
              Text(
                l10n.metadataNoMatchMessage,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.metadataNoMatchDisabledHint,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    final previewLines = _controller.previewDirectives;
    final existingMetadata = _controller.existingMetadata;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              l10n.metadataReviewSection,
              style: theme.textTheme.titleMedium,
            ),
            TextButton(
              key: const ValueKey<String>('metadata_select_missing_only'),
              onPressed: _controller.selectMissingOnly,
              child: Text(l10n.metadataSelectMissingOnly),
            ),
          ],
        ),
        if (_controller.hasOverwritableExisting)
          SwitchListTile(
            key: const ValueKey<String>('metadata_overwrite_all_toggle'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.metadataOverwriteAllToggle),
            value: _controller.anyExistingSelected,
            onChanged: _controller.toggleOverwriteAll,
          ),
        if (_controller.usedMusicBrainz)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              l10n.metadataAttribution,
              style: theme.textTheme.bodySmall?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ...MetadataField.values.map((field) {
          final hasExisting = existingMetadata.hasValue(field);
          final existingDisplay = existingMetadata.displayValue(field);
          final isSelected = _controller.selectedFields.contains(field);
          final controller = _fieldControllers[field]!;
          final badgeText = !isSelected
              ? null
              : hasExisting
              ? l10n.metadataOverwriteBadge
              : l10n.metadataFillMissingBadge;

          return Card(
            key: ValueKey<String>('metadata_field_card_${field.directiveName}'),
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        key: ValueKey<String>(
                          'metadata_field_checkbox_${field.directiveName}',
                        ),
                        value: isSelected,
                        onChanged: (checked) => _controller.setFieldSelected(
                          field,
                          checked == true,
                        ),
                      ),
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
                                  _fieldLabel(field),
                                  style: theme.textTheme.titleSmall,
                                ),
                                if (badgeText != null)
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    backgroundColor: hasExisting
                                        ? theme.colorScheme.errorContainer
                                        : theme.colorScheme.secondaryContainer,
                                    label: Text(
                                      badgeText,
                                      style: TextStyle(
                                        color: hasExisting
                                            ? theme.colorScheme.onErrorContainer
                                            : theme
                                                  .colorScheme
                                                  .onSecondaryContainer,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              hasExisting
                                  ? l10n.metadataCurrentValue(existingDisplay)
                                  : l10n.metadataCurrentMissing,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    key: ValueKey<String>(
                      'metadata_field_input_${field.directiveName}',
                    ),
                    controller: controller,
                    maxLines: field.isMultiValue ? 2 : 1,
                    onChanged: (value) =>
                        _controller.updateFieldInput(field, value),
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      isDense: true,
                      helperText: field.isMultiValue
                          ? l10n.metadataMultiValueHint
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        if (previewLines.isNotEmpty)
          Card(
            key: const ValueKey<String>('metadata_directive_preview'),
            color: theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.metadataDirectivePreview,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    previewLines.join('\n'),
                    style: const TextStyle(fontFamily: 'monospace'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final prefs = ref.watch(metadataPreferencesControllerProvider);
    final manualBlocked = _controller.isManualEditBlocked(prefs);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
          _titleQueryFocus.requestFocus();
        },
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): () {
          _titleQueryFocus.requestFocus();
        },
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).pop();
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(l10n.metadataTitle),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(
                height: 1,
                color: Theme.of(
                  context,
                ).colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
          ),
          body: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= _wideBreakpoint) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: (constraints.maxWidth * 0.42).clamp(
                          320.0,
                          440.0,
                        ),
                        child: _buildSearchPane(prefs),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 960),
                            child: _buildReviewPane(prefs),
                          ),
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  children: [
                    TabBar(
                      controller: _narrowTabController,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                      tabs: [
                        Tab(text: l10n.metadataSearchSection),
                        Tab(text: l10n.metadataReviewSection),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _narrowTabController,
                        children: [
                          _buildSearchPane(prefs),
                          _buildReviewPane(prefs),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          bottomNavigationBar: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          key: const ValueKey<String>('metadata_cancel_button'),
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(l10n.cancel),
                        ),
                        FilledButton.icon(
                          key: const ValueKey<String>('metadata_apply_button'),
                          onPressed:
                              manualBlocked || _controller.selectedFields.isEmpty
                              ? null
                              : _applyAndClose,
                          icon: const Icon(Icons.check),
                          label: Text(l10n.metadataApplyButton),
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
    );
  }
}
