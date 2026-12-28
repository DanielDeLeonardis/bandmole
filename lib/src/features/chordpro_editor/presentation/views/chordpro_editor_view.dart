import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/core/providers/external_url_launcher_provider.dart';
import 'package:bandmole/src/core/theme/app_typography.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_directive_catalog.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_key_transposer.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_song_store.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/text_compatibility_scanner.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/text_to_chordpro_converter.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_preferences_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_song_store_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/change_key_dialog.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/character_compatibility_dialog.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/chordpro_editor_dialogs.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/chordpro_outline_panel.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/chordpro_palettes.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/conversion_preview_dialog.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/song_chord_charts_dialog.dart';
import 'package:bandmole/src/features/lyrics_scroller/data/song_asset_loader.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/song_text_renderer.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/transposed_chord_definition_resolver.dart';
import 'package:bandmole/src/features/metadata/presentation/views/metadata_review_view.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/chord_shorthand_help_dialog.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/navigation/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ChordProEditorRequest {
  const ChordProEditorRequest({
    required this.rootDirectory,
    this.song,
    this.openCharacterCheckOnStart = false,
  });

  final String rootDirectory;
  final Song? song;
  final bool openCharacterCheckOnStart;
}

class ChordProEditorView extends ConsumerStatefulWidget {
  const ChordProEditorView({
    super.key,
    required this.request,
    this.store,
    this.preferencesRepository,
  });

  final ChordProEditorRequest request;
  final ChordProSongStore? store;
  final ChordProPreferencesRepository? preferencesRepository;

  @override
  ConsumerState<ChordProEditorView> createState() => _ChordProEditorViewState();
}

class _ChordProEditorViewState extends ConsumerState<ChordProEditorView>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _textController;
  late final TextEditingController _nameController;
  late final TabController _narrowTabController;
  late String _preferredLineEnding;
  final FocusNode _editorFocus = FocusNode();
  final GlobalKey _dropTargetKey = GlobalKey();

  late ChordProDocument _document;
  String _savedText = '';
  String _savedName = '';
  SongFile? _workingFile;
  SongFile? _lastSavedFile;
  bool _converted = true;
  bool _plainTextRepaired = false;
  bool _sourceHadMixedLineEndings = false;
  bool _saving = false;
  bool _leaving = false;
  bool _hintDismissed = false;
  bool _paletteCollapsed = false;
  String? _cachedPreviewRoot;
  SongAssetImageLoader? _cachedPreviewImageLoader;
  List<String> _customNames = <String>[];
  List<String> _chordPalette = List<String>.from(
    BandMoleDatabase.defaultEditorChords,
  );
  List<String> _recentDirectives = List<String>.from(
    ChordProDirectiveCatalog.defaultPinnedDirectives,
  );
  final List<String> _songCustomNames = <String>[];

  ChordProSongStore get _store =>
      widget.store ?? ref.read(chordProSongStoreProvider);

  ChordProPreferencesRepository get _preferencesRepository =>
      widget.preferencesRepository ??
      ref.read(chordProPreferencesRepositoryProvider);

  AppLocalizations get _l10n =>
      Localizations.of<AppLocalizations>(context, AppLocalizations) ??
      EnglishAppLocalizations();

  bool get _canSave => _converted || _plainTextRepaired;

  bool get _dirty =>
      (_converted &&
          widget.request.song?.file.isChordPro == false &&
          _lastSavedFile == null) ||
      _textController.text != _savedText ||
      _nameController.text != _savedName;

  @override
  void initState() {
    super.initState();
    _narrowTabController = TabController(length: 3, vsync: this);
    final source = widget.request.song;
    _workingFile = source?.file;
    _converted = source == null || source.file.isChordPro;
    _savedText = source?.text ?? '';
    _sourceHadMixedLineEndings =
        TextCompatibilityScanner.hasMixedOrLegacyLineEndings(_savedText);
    _document = ChordProDocument(_savedText);
    _preferredLineEnding = _document.lineEnding;
    _textController = TextEditingController(text: _savedText)
      ..addListener(_onTextChanged);
    final displayName =
        source?.file.namePath.split(RegExp(r'[\\/]')).last ?? '';
    _savedName = displayName.replaceFirst(RegExp(r'\.[^.]+$'), '');
    _nameController = TextEditingController(text: _savedName)
      ..addListener(_refresh);
    _loadPreferences();
    if (widget.request.openCharacterCheckOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openCharacterCompatibilityCheck();
      });
    }
  }

  Future<void> _loadPreferences() async {
    final repo = _preferencesRepository;
    final settings = ref.read(appSettingsRepositoryProvider);
    final names = await repo.loadGlobalCustomDirectives();
    final palette = await repo.loadChordPalette();
    final dismissed = await repo.isHintDismissed();
    final savedRecent = await settings.getStringList(
      SqliteChordProPreferencesRepository.recentDirectivesPrefsKey,
    );
    final savedCollapsed = await settings.getBool(
      SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey,
    );
    if (!mounted) return;
    setState(() {
      _customNames = names;
      if (palette.isNotEmpty) {
        _chordPalette = List<String>.from(palette);
      }
      if (savedRecent != null && savedRecent.isNotEmpty) {
        _recentDirectives = savedRecent.take(6).toList();
      }
      if (savedCollapsed != null) {
        _paletteCollapsed = savedCollapsed;
      }
      _hintDismissed = dismissed;
    });
  }

  void _insertDirectiveWithHistory(
    String directiveName,
    ChordProInsertTemplate template,
  ) {
    _insertTemplate(template);
    final normalized = directiveName.trim().toLowerCase();
    if (normalized.isEmpty) return;
    final updated = <String>[
      normalized,
      ..._recentDirectives.where((d) => d != normalized),
    ].take(6).toList(growable: false);
    setState(() => _recentDirectives = updated);
    ref
        .read(appSettingsRepositoryProvider)
        .setStringList(
          SqliteChordProPreferencesRepository.recentDirectivesPrefsKey,
          updated,
        );
  }

  void _onPaletteCollapsedChanged(bool collapsed) {
    setState(() => _paletteCollapsed = collapsed);
    ref
        .read(appSettingsRepositoryProvider)
        .setBool(
          SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey,
          collapsed,
        );
    if (_converted) _editorFocus.requestFocus();
  }

  void _onTextChanged() {
    _document = ChordProDocument(_textController.text);
    _refresh();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _narrowTabController.dispose();
    _textController.dispose();
    _nameController.dispose();
    _editorFocus.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  SongAssetImageLoader? _previewImageLoaderFor(String rootDirectory) {
    final trimmed = rootDirectory.trim();
    if (trimmed.isEmpty) return null;
    if (_cachedPreviewRoot != trimmed || _cachedPreviewImageLoader == null) {
      _cachedPreviewRoot = trimmed;
      _cachedPreviewImageLoader = (relativePath) => loadSongAssetBytes(
        rootDirectory: trimmed,
        relativePath: relativePath,
      );
    }
    return _cachedPreviewImageLoader;
  }

  Future<void> _openExternalLink(String url) async {
    final launched = await ref
        .read(externalUrlLauncherProvider)
        .openHttpUrl(url);
    if (launched || !mounted) return;
    _showMessage(_l10n.songLinkOpenFailed(url));
  }

  void _insertTemplate(ChordProInsertTemplate template) {
    if (!_converted) return;
    final selection = _textController.selection;
    final start = selection.isValid
        ? selection.start
        : _textController.text.length;
    final end = selection.isValid ? selection.end : start;
    final updated = _textController.text.replaceRange(
      start,
      end,
      template.text,
    );
    _textController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + template.cursorOffset),
    );
    _editorFocus.requestFocus();
  }

  void _acceptTemplate(DragTargetDetails<ChordProInsertTemplate> details) {
    if (!_converted) return;
    RenderEditable? editable;
    void findEditable(RenderObject node) {
      if (node is RenderEditable) {
        editable = node;
        return;
      }
      node.visitChildren(findEditable);
    }

    final root = _dropTargetKey.currentContext?.findRenderObject();
    if (root != null) findEditable(root);
    if (editable != null) {
      final offset = editable!.getPositionForPoint(details.offset).offset;
      if (offset >= 0) {
        _textController.selection = TextSelection.collapsed(
          offset: offset.clamp(0, _textController.text.length),
        );
      }
    }
    if (details.data.directiveName != null) {
      _insertDirectiveWithHistory(details.data.directiveName!, details.data);
    } else {
      _insertTemplate(details.data);
    }
  }

  void _moveSection(int oldIndex, int newIndex) {
    if (!_converted) return;
    final moved = _document.moveSection(oldIndex, newIndex);
    if (moved.text != _textController.text) {
      _textController.text = moved.text;
    }
  }

  void _jumpToLine(int lineIndex) {
    final offset = _document.offsetForLine(lineIndex);
    _textController.selection = TextSelection.collapsed(offset: offset);
    if (_narrowTabController.index != 0) {
      _narrowTabController.animateTo(0);
    }
    _editorFocus.requestFocus();
  }

  Future<void> _convertPlainText() async {
    final l10n = _l10n;
    final summary = await showDialog<TextToChordProConversionSummary>(
      context: context,
      builder: (_) => ConversionPreviewDialog(
        sourceText: _textController.text,
        l10n: l10n,
      ),
    );
    if (!mounted || summary == null) return;
    _textController.text = summary.document.text;
    setState(() {
      _converted = true;
      _plainTextRepaired = false;
    });
    if (summary.ambiguousLines.isNotEmpty) {
      _showMessage(l10n.editorConversionAmbiguous(summary.ambiguousLines.length));
    }
    _editorFocus.requestFocus();
  }

  Future<void> _openCharacterCompatibilityCheck() async {
    final l10n = _l10n;
    final currentText = _textController.text;
    final rawBytes = (_lastSavedFile == null && currentText == _savedText)
        ? widget.request.song?.rawBytes
        : null;
    final report = TextCompatibilityScanner.scan(
      text: currentText,
      rawBytes: rawBytes,
      isChordPro: _converted || _workingFile?.isChordPro == true,
    );
    final selected = await showDialog<List<TextCompatibilityIssue>>(
      context: context,
      builder: (_) => CharacterCompatibilityDialog(
        report: report,
        l10n: l10n,
        isReadOnlyPlainText: !_converted,
        onJumpToLocation: (lineNumber, _) => _jumpToLine(lineNumber - 1),
      ),
    );
    if (!mounted || selected == null || selected.isEmpty) return;

    final fixedText = TextCompatibilityScanner.applyFixes(
      currentText,
      selected,
    );
    for (final issue in selected) {
      if (issue.type == TextCompatibilityIssueType.utf16EncodedFile) {
        _preferredLineEnding = ChordProDocument(fixedText).lineEnding;
        _sourceHadMixedLineEndings =
            TextCompatibilityScanner.hasMixedOrLegacyLineEndings(fixedText);
        break;
      }
      if (issue.type == TextCompatibilityIssueType.legacyOrMixedLineEnding) {
        _preferredLineEnding = issue.suggestedReplacement;
        _sourceHadMixedLineEndings = false;
        break;
      }
    }
    _textController.text = fixedText;
    if (!_converted) {
      setState(() => _plainTextRepaired = true);
    }
    _showMessage(l10n.charCheckAppliedMessage(selected.length));
    if (_converted) {
      _editorFocus.requestFocus();
    }
  }

  Future<void> _addCustomChord() async {
    if (!_converted) return;
    final l10n = _l10n;
    final chord = await showDialog<String>(
      context: context,
      builder: (_) => CustomChordDialog(l10n: l10n),
    );
    if (!mounted || chord == null) return;
    final cleaned = chord.replaceAll('[', '').replaceAll(']', '').trim();
    if (cleaned.isEmpty) {
      _showMessage(l10n.editorInvalidChord);
      return;
    }
    if (!_chordPalette.contains(cleaned)) {
      await _preferencesRepository.addChordToPalette(cleaned);
      if (mounted) setState(() => _chordPalette = [..._chordPalette, cleaned]);
    }
    _insertTemplate(ChordProInsertTemplate('[$cleaned]'));
  }

  Future<void> _addCustomDirective() async {
    if (!_converted) return;
    final l10n = _l10n;
    final result = await showDialog<({String name, bool isGlobal})>(
      context: context,
      builder: (_) => CustomDirectiveDialog(l10n: l10n),
    );
    if (!mounted || result == null) return;

    final normalized = ChordProDocument.normalizeDirectiveName(result.name);
    if (!ChordProDocument.isValidCustomDirectiveName(normalized)) {
      _showMessage(l10n.editorInvalidCustomName);
      return;
    }

    final existingGlobal = _customNames
        .map(ChordProDocument.normalizeDirectiveName)
        .toSet();
    final existingSong = {
      ..._songCustomNames.map(ChordProDocument.normalizeDirectiveName),
      ..._document.directives.map((entry) => entry.normalizedName),
    };
    final isDuplicate =
        ChordProDocument.isBuiltInDirective(normalized) ||
        existingGlobal.contains(normalized) ||
        (!result.isGlobal && existingSong.contains(normalized));
    if (isDuplicate) {
      _showMessage(_l10n.editorDuplicateCustomDirective);
      return;
    }

    if (result.isGlobal) {
      await _preferencesRepository.addGlobalCustomDirective(normalized);
      final updated = [..._customNames, normalized]..sort();
      if (mounted) setState(() => _customNames = updated);
    } else {
      setState(() {
        _songCustomNames
          ..add(normalized)
          ..sort();
      });
    }
    _insertDirectiveWithHistory(
      normalized,
      ChordProDocument.directiveTemplate(normalized, lineEnding: _preferredLineEnding),
    );
  }

  Future<void> _removeGlobalCustomDirective(String name) async {
    await _preferencesRepository.removeGlobalCustomDirective(name);
    if (mounted) {
      setState(
        () =>
            _customNames = _customNames.where((item) => item != name).toList(),
      );
    }
  }

  String _localizedSaveError(Object error) {
    if (error is ChordProSaveException) {
      switch (error.code) {
        case ChordProSaveErrorCode.invalidFilename:
          return _l10n.editorInvalidFilename;
        case ChordProSaveErrorCode.outsideLibrary:
          return _l10n.editorOutsideLibrary;
        case ChordProSaveErrorCode.folderUnavailable:
          return _l10n.editorFolderUnavailable;
        case ChordProSaveErrorCode.writePermissionDenied:
          return _l10n.editorWritePermissionRequired;
        case ChordProSaveErrorCode.fileAlreadyExists:
          return _l10n.editorOverwriteMessage(
            error.targetPath ?? _nameController.text,
          );
        case ChordProSaveErrorCode.writeFailed:
          return _l10n.editorSaveFailed(error.detail ?? error.code.name);
      }
    }
    return _l10n.editorSaveFailed(error.toString());
  }

  Future<bool> _confirmOverwrite(String targetPath) async {
    final l10n = _l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => OverwriteFileDialog(l10n: l10n, targetPath: targetPath),
    );
    return confirmed == true;
  }

  Future<bool> _save({bool overwrite = false}) async {
    if (!_canSave) {
      _showMessage(_l10n.editorConvertBeforeSave);
      return false;
    }
    if (_saving) return false;
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() => _saving = true);
    String? overwriteTarget;
    final saveRepairedPlainText = !_converted && _plainTextRepaired;
    try {
      final preserveLegacyLineEndings =
          _sourceHadMixedLineEndings &&
          TextCompatibilityScanner.hasMixedOrLegacyLineEndings(
            _textController.text,
          );
      final serializedText = preserveLegacyLineEndings
          ? _textController.text
          : _document.withLineEnding(_preferredLineEnding);
      final file = await _store.save(
        rootDirectory: widget.request.rootDirectory,
        fileName: _nameController.text,
        text: serializedText,
        sourceFile: _workingFile,
        overwrite: overwrite,
        preservePlainText: saveRepairedPlainText,
      );
      if (!mounted) return false;
      setState(() {
        _workingFile = file;
        _lastSavedFile = file;
        _savedText = _textController.text;
        _savedName = _nameController.text;
        _plainTextRepaired = false;
        _sourceHadMixedLineEndings = preserveLegacyLineEndings;
      });
      _showMessage(_l10n.editorSongSaved);
      return true;
    } on ChordProSaveException catch (error) {
      if (!mounted) return false;
      if (error.code == ChordProSaveErrorCode.fileAlreadyExists && !overwrite) {
        overwriteTarget =
            error.targetPath ?? '${_nameController.text.trim()}.chopro';
      } else {
        _showMessage(_localizedSaveError(error));
        return false;
      }
    } catch (error) {
      if (mounted) _showMessage(_localizedSaveError(error));
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }

    if (mounted) {
      final confirmed = await _confirmOverwrite(overwriteTarget);
      if (confirmed && mounted) {
        return _save(overwrite: true);
      }
    }
    return false;
  }

  void _pop() {
    if (_leaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(_lastSavedFile);
    });
  }

  Future<void> _requestClose() async {
    if (_leaving) return;
    if (!_dirty) {
      _pop();
      return;
    }
    final l10n = _l10n;
    final choice = await showDialog<String>(
      context: context,
      builder: (_) => UnsavedChangesDialog(l10n: l10n),
    );
    if (!mounted) return;
    if (choice == 'save') {
      if (await _save() && mounted) _pop();
    } else if (choice == 'discard') {
      _pop();
    } else if (_converted) {
      _editorFocus.requestFocus();
    }
  }

  Widget _editor() {
    final customDirectiveNames = <String>{
      ..._customNames,
      ..._songCustomNames,
      ..._document.directives
          .map((entry) => entry.normalizedName)
          .where((name) => !ChordProDocument.isBuiltInDirective(name)),
    }.toList()..sort();

    final chartsState = ref.watch(songChartsControllerProvider);
    final activeFavoriteChords = <String>{
      for (final chart in chartsState.favorites)
        if (chart.instrument == chartsState.instrument) chart.chordName,
    }.toList(growable: false);
    final cursorOffset = _textController.selection.isValid
        ? _textController.selection.baseOffset
        : 0;
    final activeSongKey = _document.keyForOffset(cursorOffset);

    return LayoutBuilder(
      builder: (context, constraints) {
        final allowWrap = constraints.maxHeight >= 520;
        final isShort = constraints.maxHeight < 440;
        final isCompactBar = MediaQuery.sizeOf(context).width < 600;
        final sourceIsPlainText =
            _workingFile != null && !_workingFile!.isChordPro;
        final headerWidgets = <Widget>[
          if (!_hintDismissed)
            MaterialBanner(
              content: Text(_l10n.editorHint),
              actions: [
                TextButton(
                  onPressed: () async {
                    await _preferencesRepository.setHintDismissed(true);
                    if (mounted) setState(() => _hintDismissed = true);
                  },
                  child: Text(_l10n.editorDismiss),
                ),
              ],
            ),
          if (!_converted)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    _plainTextRepaired
                        ? _l10n.charCheckPlainTextRepairedNotice
                        : _l10n.editorReadOnlyBeforeConvert,
                    key: const ValueKey<String>('chordpro_readonly_notice'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (isCompactBar && sourceIsPlainText)
                    FilledButton.tonal(
                      key: const ValueKey<String>('chordpro_convert'),
                      onPressed: _convertPlainText,
                      child: Text(_l10n.editorConvert),
                    ),
                ],
              ),
            ),
          ChordProPaletteDock(
            chords: _chordPalette,
            usedChords: _document.usedChords,
            favoriteChords: activeFavoriteChords,
            songKey: activeSongKey,
            customDirectiveNames: customDirectiveNames,
            globalCustomNames: _customNames.toSet(),
            recentDirectives: _recentDirectives,
            enabled: _converted,
            l10n: _l10n,
            allowWrap: allowWrap,
            lineEnding: _preferredLineEnding,
            initialCollapsed: _paletteCollapsed,
            onInsertChord: _insertTemplate,
            onInsertDirective: _insertDirectiveWithHistory,
            onAddCustomChord: _addCustomChord,
            onAddCustomDirective: _addCustomDirective,
            onRemoveGlobalDirective: _removeGlobalCustomDirective,
            onOpenChartsPicker: _openChartsPicker,
            onOpenShorthandHelp: _openShorthandHelp,
            onToggleCollapsed: _onPaletteCollapsedChanged,
          ),
          const SizedBox(height: 6),
        ];

        final editorField = DragTarget<ChordProInsertTemplate>(
          key: _dropTargetKey,
          onWillAcceptWithDetails: (_) => _converted,
          onAcceptWithDetails: _acceptTemplate,
          builder: (context, candidates, rejected) {
            final isHoveringDrop = candidates.isNotEmpty;
            final cs = Theme.of(context).colorScheme;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              decoration: isHoveringDrop
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: cs.primary, width: 2),
                    )
                  : null,
              child: TextField(
                key: const ValueKey<String>('chordpro_source'),
                controller: _textController,
                focusNode: _editorFocus,
                readOnly: !_converted,
                expands: !isShort,
                minLines: isShort ? 6 : null,
                maxLines: isShort ? 12 : null,
                textAlignVertical: TextAlignVertical.top,
                style: AppTypography.monospaceStyle(),
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: _l10n.editorSource,
                  filled: isHoveringDrop,
                  fillColor: isHoveringDrop
                      ? cs.primaryContainer.withValues(alpha: 0.25)
                      : null,
                ),
              ),
            );
          },
        );

        final statusBar = _buildStatusBar(
          context: context,
          cursorOffset: cursorOffset,
          activeSongKey: activeSongKey,
        );

        if (isShort) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...headerWidgets,
                editorField,
                const SizedBox(height: 6),
                statusBar,
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...headerWidgets,
            Expanded(child: editorField),
            const SizedBox(height: 6),
            statusBar,
          ],
        );
      },
    );
  }

  Widget _buildStatusBar({
    required BuildContext context,
    required int cursorOffset,
    required String? activeSongKey,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final lineIdx = _document.lineForOffset(cursorOffset);
    final lineStart = _document.offsetForLine(lineIdx);
    final col = (cursorOffset - lineStart).clamp(0, 100000) + 1;
    final chordCount = _document.usedChords
        .where((c) => c.trim().isNotEmpty && !c.trim().startsWith('*'))
        .length;
    final eolLabel = _preferredLineEnding == '\r\n' ? 'CRLF' : 'LF';
    final parts = <String>[
      _l10n.editorStatusPosition(lineIdx + 1, col),
      if (activeSongKey != null && activeSongKey.trim().isNotEmpty)
        '${_l10n.metaKey}: $activeSongKey',
      _l10n.editorStatusChords(chordCount),
      eolLabel,
    ];
    return Container(
      key: const ValueKey<String>('editor_status_bar'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Text(
        parts.join('  ·  '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.monospaceStyle(
          base: theme.textTheme.labelSmall,
          color: cs.onSurfaceVariant,
        ),
      ),
    );
  }

  Future<void> _openChartsPicker() async {
    if (!_converted) return;
    final l10n = _l10n;
    final usedChordsCount = _document.usedChords
        .where((c) => c.trim().isNotEmpty && !c.trim().startsWith('*'))
        .length;
    var triggerBatchScan = false;
    final template = await showDialog<ChordProInsertTemplate>(
      context: context,
      builder: (dialogContext) => Dialog(
        key: const ValueKey<String>('editor_charts_picker_dialog'),
        insetPadding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820, maxHeight: 620),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            l10n.chartsTitle,
                            style: Theme.of(dialogContext).textTheme.titleMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (usedChordsCount > 0)
                            FilledButton.tonalIcon(
                              key: const ValueKey<String>(
                                'editor_scan_song_chords_button',
                              ),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () {
                                triggerBatchScan = true;
                                Navigator.of(dialogContext).pop();
                              },
                              icon: const Icon(
                                Icons.playlist_add_check,
                                size: 18,
                              ),
                              label: Text(
                                l10n.editorScanSongChords(usedChordsCount),
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.chartsClose,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ChartsPanelView(
                  onInsertChordInline: (chordName) => Navigator.of(
                    dialogContext,
                  ).pop(ChordProInsertTemplate('[$chordName]')),
                  onInsertChordProDefine: (define) =>
                      Navigator.of(dialogContext).pop(
                        ChordProInsertTemplate('$define$_preferredLineEnding'),
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (triggerBatchScan) {
      await _openScanSongChordsDialog();
      return;
    }
    if (template == null) return;
    _insertTemplate(template);
  }

  Future<void> _openScanSongChordsDialog() async {
    if (!_converted) return;
    final l10n = _l10n;
    final chartsState = ref.read(songChartsControllerProvider);
    final searchService = ref.read(chordChartSearchServiceProvider);
    final cursorOffset = _textController.selection.isValid
        ? _textController.selection.baseOffset
        : 0;
    final entries = SongChordChartScanner.scan(
      document: _document,
      chartsState: chartsState,
      searchService: searchService,
      cursorOffset: cursorOffset,
    );
    final selectedDefines = await showDialog<List<String>>(
      context: context,
      builder: (_) => SongChordChartsDialog(
        entries: entries,
        chartsState: chartsState,
        l10n: l10n,
      ),
    );
    if (!mounted || selectedDefines == null || selectedDefines.isEmpty) return;
    final updatedText = SongChordChartScanner.insertDefinesIntoSong(
      text: _textController.text,
      defines: selectedDefines,
      lineEnding: _preferredLineEnding,
      cursorOffset: cursorOffset,
    );
    _textController.text = updatedText;
    _showMessage(l10n.editorScanChordsAddedMessage(selectedDefines.length));
    _editorFocus.requestFocus();
  }

  Future<void> _openShorthandHelp() async {
    final l10n = _l10n;
    final example = await showDialog<String>(
      context: context,
      builder: (_) => ChordShorthandHelpDialog(
        l10n: l10n,
        tryActionLabel: _converted
            ? l10n.chartsShorthandInsertAction
            : l10n.chartsShorthandTryAction,
      ),
    );
    if (!mounted || example == null || example.trim().isEmpty || !_converted) {
      return;
    }
    _insertTemplate(ChordProInsertTemplate('[$example]'));
  }

  Future<void> _openChangeKeyDialog() async {
    if (!_converted) return;
    final l10n = _l10n;
    final cursorOffset = _textController.selection.isValid
        ? _textController.selection.baseOffset
        : 0;
    final currentKey = _document.parsedKeyForOffset(cursorOffset);
    if (currentKey == null) {
      final insertDirective = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          key: const ValueKey<String>('editor_change_key_missing_dialog'),
          title: Text(l10n.editorChangeKeyMissingTitle),
          content: Text(l10n.editorChangeKeyMissingBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              key: const ValueKey<String>('editor_change_key_insert_directive'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.editorChangeKeyInsertDirective),
            ),
          ],
        ),
      );
      if (!mounted || insertDirective != true) return;
      final insertText = '{key: }$_preferredLineEnding';
      final sliceStartLine = _activeSongStartLine(cursorOffset);
      var insertOffset = _document.offsetForLine(sliceStartLine);
      if (insertOffset == 0 && _textController.text.startsWith('\uFEFF')) {
        insertOffset = 1;
      }
      final updated = _textController.text.replaceRange(
        insertOffset,
        insertOffset,
        insertText,
      );
      final caret = insertOffset + '{key: '.length;
      _textController.value = TextEditingValue(
        text: updated,
        selection: TextSelection.collapsed(offset: caret),
      );
      _editorFocus.requestFocus();
      return;
    }

    final result = await showDialog<ChordProKeyTransposeResult>(
      context: context,
      builder: (_) => ChangeKeyDialog(
        document: _document,
        currentKey: currentKey,
        l10n: l10n,
        cursorOffset: cursorOffset,
      ),
    );
    if (!mounted || result == null) return;
    final clampedCursor = cursorOffset.clamp(0, result.document.text.length);
    _textController.value = TextEditingValue(
      text: result.document.text,
      selection: TextSelection.collapsed(offset: clampedCursor),
    );
    _showMessage(l10n.editorChangeKeySuccess(result.fromKey, result.toKey));
  }

  int _activeSongStartLine(int cursorOffset) {
    final slices = _document.songSlices;
    if (slices.length <= 1) return 0;
    final line = _document.lineForOffset(cursorOffset);
    for (final slice in slices) {
      if (line >= slice.startLine && line <= slice.endLine) {
        return slice.startLine;
      }
    }
    return 0;
  }

  Future<void> _openMetadataImport() async {
    if (!_converted) return;
    final request = MetadataReviewRequest(
      chordProText: _textController.text,
      filePath: _workingFile?.namePath ?? _nameController.text.trim(),
    );
    final router = GoRouter.maybeOf(context);
    final outcome = router != null
        ? await context.pushNamed<MetadataReviewOutcome>(
            AppRoutes.metadata,
            extra: request,
          )
        : await Navigator.of(context).push<MetadataReviewOutcome>(
            MaterialPageRoute<MetadataReviewOutcome>(
              builder: (_) => MetadataReviewView(request: request),
            ),
          );
    if (!mounted || outcome == null) return;
    _textController.text = outcome.updatedChordProText;
    final message = outcome.usedMusicBrainz
        ? '${_l10n.metadataAppliedMessage(outcome.appliedFieldCount)} ${_l10n.metadataAttribution}'
        : _l10n.metadataAppliedMessage(outcome.appliedFieldCount);
    _showMessage(message);
  }

  Widget _preview() {
    final chartsState = ref.watch(songChartsControllerProvider);
    final theme = Theme.of(context);
    final previewSong = SongFormatter.parse(
      _document.text,
      activeInstrument: chartsState.instrument.id,
      activeSelectors: chartsState.instrument.selectorAliases.toSet(),
      resolveTransposedChordDefinition: buildTransposedChordDefinitionResolver(
        chartsState: chartsState,
        searchService: ref.read(chordChartSearchServiceProvider),
      ),
    );
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Row(
              children: [
                Icon(
                  Icons.visibility_outlined,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  _l10n.editorPreviewHeader,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
          Expanded(
            child: SingleChildScrollView(
              key: const ValueKey<String>('chordpro_preview'),
              padding: const EdgeInsets.all(12),
              child: SongTextRenderer(
                song: previewSong,
                fontSize: 18,
                leftHanded: chartsState.leftHanded,
                onLinkTap: _openExternalLink,
                imageLoader: _previewImageLoaderFor(
                  widget.request.rootDirectory,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _outline() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: ChordProOutlinePanel(
          sections: _document.sections,
          directives: _document.directives,
          songSlices: _document.songSlices,
          enabled: _converted,
          l10n: _l10n,
          onMoveSection: _moveSection,
          onJumpToLine: _jumpToLine,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sourceIsPlainText =
        _workingFile != null && !_workingFile!.isChordPro;
    final filenameSuffix =
        (_workingFile != null && (_workingFile!.isChordPro || !_converted))
        ? _workingFile!.extension
        : '.chopro';

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () {
          if (_canSave && !_saving) _save();
        },
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): () {
          if (_canSave && !_saving) _save();
        },
        const SingleActivator(LogicalKeyboardKey.escape): _requestClose,
      },
      child: Focus(
        autofocus: true,
        child: PopScope(
          canPop: (!_dirty && _lastSavedFile == null) || _leaving,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _requestClose();
          },
          child: Scaffold(
            appBar: AppBar(
              title: LayoutBuilder(
                builder: (context, titleConstraints) {
                  final showFullUnsavedPill = titleConstraints.maxWidth >= 150;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _l10n.editorTitle,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                      if (_dirty) ...[
                        const SizedBox(width: 6),
                        if (!showFullUnsavedPill)
                          Tooltip(
                            message: _l10n.editorUnsavedBadge,
                            child: Container(
                              key: const ValueKey<String>(
                                'editor_unsaved_badge',
                              ),
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Theme.of(context).colorScheme.tertiary,
                              ),
                            ),
                          )
                        else
                          Container(
                            key: const ValueKey<String>('editor_unsaved_badge'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.tertiaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _l10n.editorUnsavedBadge,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onTertiaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                      ],
                    ],
                  );
                },
              ),
              leading: IconButton(
                tooltip: _l10n.editorClose,
                icon: const Icon(Icons.arrow_back),
                onPressed: _requestClose,
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(
                  height: 1,
                  color: Theme.of(
                    context,
                  ).colorScheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              actions: [
                if (MediaQuery.sizeOf(context).width >= 600) ...[
                  if (sourceIsPlainText && !_converted)
                    TextButton(
                      key: const ValueKey<String>('chordpro_convert'),
                      onPressed: _convertPlainText,
                      child: Text(_l10n.editorConvert),
                    ),
                  IconButton(
                    key: const ValueKey<String>('editor_change_key'),
                    tooltip: _l10n.editorChangeKeyAction,
                    icon: const Icon(Icons.music_note_outlined),
                    onPressed: _converted ? _openChangeKeyDialog : null,
                  ),
                  IconButton(
                    key: const ValueKey<String>('editor_check_characters'),
                    tooltip: _l10n.charCheckAction,
                    icon: const Icon(Icons.fact_check_outlined),
                    onPressed: _openCharacterCompatibilityCheck,
                  ),
                  IconButton(
                    key: const ValueKey<String>('editor_open_metadata'),
                    tooltip: _l10n.metadataOpenAction,
                    icon: const Icon(Icons.manage_search),
                    onPressed: _converted ? _openMetadataImport : null,
                  ),
                  IconButton(
                    key: const ValueKey<String>('editor_open_charts'),
                    tooltip: _l10n.chartsOpenPicker,
                    icon: const Icon(Icons.grid_on),
                    onPressed: _converted ? _openChartsPicker : null,
                  ),
                ] else
                  PopupMenuButton<String>(
                    key: const ValueKey<String>('editor_more_actions'),
                    onSelected: (action) {
                      if (action == 'change_key') {
                        _openChangeKeyDialog();
                      } else if (action == 'check_characters') {
                        _openCharacterCompatibilityCheck();
                      } else if (action == 'metadata') {
                        _openMetadataImport();
                      } else if (action == 'charts') {
                        _openChartsPicker();
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem<String>(
                        value: 'change_key',
                        enabled: _converted,
                        child: Text(_l10n.editorChangeKeyAction),
                      ),
                      PopupMenuItem<String>(
                        value: 'check_characters',
                        child: Text(_l10n.charCheckAction),
                      ),
                      PopupMenuItem<String>(
                        value: 'metadata',
                        enabled: _converted,
                        child: Text(_l10n.metadataOpenAction),
                      ),
                      PopupMenuItem<String>(
                        value: 'charts',
                        enabled: _converted,
                        child: Text(_l10n.chartsOpenPicker),
                      ),
                    ],
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Tooltip(
                    message: '${_l10n.save} (Ctrl+S)',
                    child: MediaQuery.sizeOf(context).width < 420
                        ? FilledButton(
                            key: const ValueKey<String>('chordpro_save'),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              minimumSize: const Size(0, 34),
                            ),
                            onPressed: _saving || !_canSave ? null : _save,
                            child: _saving
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(_l10n.save),
                          )
                        : FilledButton.icon(
                            key: const ValueKey<String>('chordpro_save'),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: _saving || !_canSave ? null : _save,
                            icon: _saving
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined, size: 17),
                            label: Text(_l10n.save),
                          ),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: TextField(
                        key: const ValueKey<String>('chordpro_filename'),
                        controller: _nameController,
                        enabled: _converted && _workingFile?.isChordPro != true,
                        decoration: InputDecoration(
                          labelText: _l10n.editorFilename,
                          suffixText: filenameSuffix,
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth < 900) {
                            return Column(
                              children: [
                                TabBar(
                                  controller: _narrowTabController,
                                  labelPadding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  tabs: [
                                    Tab(text: _l10n.editorTitle),
                                    Tab(text: _l10n.editorPreview),
                                    Tab(text: _l10n.editorOutline),
                                  ],
                                ),
                                Expanded(
                                  child: TabBarView(
                                    controller: _narrowTabController,
                                    children: [
                                      _editor(),
                                      _preview(),
                                      _outline(),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(flex: 2, child: _editor()),
                              const SizedBox(width: 8),
                              Expanded(child: _preview()),
                              const SizedBox(width: 8),
                              SizedBox(width: 260, child: _outline()),
                            ],
                          );
                        },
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
