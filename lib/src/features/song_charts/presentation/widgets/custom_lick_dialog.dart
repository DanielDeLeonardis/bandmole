import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:bandmole/src/features/song_charts/domain/scale_library.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/lick_tab_help_dialog.dart';
import 'package:flutter/material.dart';

/// Dialog for creating or editing a user custom guitar lick with live TAB preview.
class CustomLickDialog extends StatefulWidget {
  const CustomLickDialog({
    super.key,
    required this.l10n,
    this.existing,
    this.onDelete,
  });

  final AppLocalizations l10n;
  final GuitarLick? existing;
  final VoidCallback? onDelete;

  @override
  State<CustomLickDialog> createState() => _CustomLickDialogState();
}

class _CustomLickDialogState extends State<CustomLickDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _keyController;
  late final TextEditingController _tempoController;
  late final TextEditingController _chordsController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _tabController;
  late LickStyle _style;
  late LickDifficulty _difficulty;
  late String _scaleId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _keyController = TextEditingController(text: existing?.defaultKey ?? 'Am');
    _tempoController = TextEditingController(
      text: '${existing?.tempoBpm ?? 110}',
    );
    _chordsController = TextEditingController(
      text: existing?.chordContext ?? 'Am7 - D7',
    );
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _tabController = TextEditingController(
      text: existing?.toCompactNotation() ?? '4:5h 4:7 3:5 3:7b 2:5~',
    );
    _style = existing?.style ?? LickStyle.rock;
    _difficulty = existing?.difficulty ?? LickDifficulty.intermediate;
    _scaleId = ScaleLibrary.byId(existing?.scaleId ?? 'minor_pentatonic').id;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _keyController.dispose();
    _tempoController.dispose();
    _chordsController.dispose();
    _descriptionController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  String _styleLabel(LickStyle style) {
    final l10n = widget.l10n;
    switch (style) {
      case LickStyle.rock:
        return l10n.licksStyleRock;
      case LickStyle.blues:
        return l10n.licksStyleBlues;
      case LickStyle.jazz:
        return l10n.licksStyleJazz;
      case LickStyle.country:
        return l10n.licksStyleCountry;
      case LickStyle.funk:
        return l10n.licksStyleFunk;
      case LickStyle.acousticFolk:
        return l10n.licksStyleAcousticFolk;
      case LickStyle.metalHardRock:
        return l10n.licksStyleMetalHardRock;
    }
  }

  String _difficultyLabel(LickDifficulty difficulty) {
    final l10n = widget.l10n;
    switch (difficulty) {
      case LickDifficulty.beginner:
        return l10n.licksDifficultyBeginner;
      case LickDifficulty.intermediate:
        return l10n.licksDifficultyIntermediate;
      case LickDifficulty.advanced:
        return l10n.licksDifficultyAdvanced;
    }
  }

  void _save() {
    final l10n = widget.l10n;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = l10n.licksFieldTitleRequired);
      return;
    }
    final events = GuitarLick.parseCompactNotation(_tabController.text);
    if (events == null || events.isEmpty) {
      setState(() => _error = l10n.licksFieldTabInvalid);
      return;
    }
    final tempo = (int.tryParse(_tempoController.text.trim()) ?? 110).clamp(
      30,
      300,
    );
    final key = _keyController.text.trim().isEmpty
        ? 'Am'
        : _keyController.text.trim();
    final id =
        widget.existing?.id ??
        'custom_lick_${DateTime.now().microsecondsSinceEpoch}';

    Navigator.of(context).pop(
      GuitarLick(
        id: id,
        title: title,
        style: _style,
        difficulty: _difficulty,
        defaultKey: key,
        tempoBpm: tempo,
        scaleId: _scaleId,
        chordContext: _chordsController.text.trim(),
        description: _descriptionController.text.trim(),
        events: events,
        isCustom: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final theme = Theme.of(context);
    final previewEvents = GuitarLick.parseCompactNotation(_tabController.text);
    final previewTab = previewEvents == null
        ? null
        : GuitarLick(
            id: 'preview',
            title: '',
            style: _style,
            difficulty: _difficulty,
            defaultKey: _keyController.text,
            tempoBpm: 100,
            scaleId: _scaleId,
            chordContext: '',
            description: '',
            events: previewEvents,
          ).renderAsciiTab();

    return Dialog(
      key: const ValueKey<String>('custom_lick_dialog'),
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? l10n.licksAddCustom
                          : l10n.licksEditCustom,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.chartsClose,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) ...[
                        Card(
                          color: theme.colorScheme.errorContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              _error!,
                              key: const ValueKey<String>('custom_lick_error'),
                              style: TextStyle(
                                color: theme.colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      TextField(
                        key: const ValueKey<String>('custom_lick_title_input'),
                        controller: _titleController,
                        decoration: InputDecoration(
                          labelText: l10n.licksFieldTitle,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          SizedBox(
                            width: 180,
                            child: DropdownButtonFormField<LickStyle>(
                              key: const ValueKey<String>(
                                'custom_lick_style_dropdown',
                              ),
                              initialValue: _style,
                              isDense: true,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: l10n.licksFieldStyle,
                                border: const OutlineInputBorder(),
                              ),
                              items: LickStyle.values
                                  .map(
                                    (s) => DropdownMenuItem<LickStyle>(
                                      value: s,
                                      child: Text(
                                        _styleLabel(s),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(growable: false),
                              onChanged: (v) {
                                if (v != null) setState(() => _style = v);
                              },
                            ),
                          ),
                          SizedBox(
                            width: 160,
                            child: DropdownButtonFormField<LickDifficulty>(
                              key: const ValueKey<String>(
                                'custom_lick_difficulty_dropdown',
                              ),
                              initialValue: _difficulty,
                              isDense: true,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: l10n.licksFieldDifficulty,
                                border: const OutlineInputBorder(),
                              ),
                              items: LickDifficulty.values
                                  .map(
                                    (d) => DropdownMenuItem<LickDifficulty>(
                                      value: d,
                                      child: Text(
                                        _difficultyLabel(d),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(growable: false),
                              onChanged: (v) {
                                if (v != null) setState(() => _difficulty = v);
                              },
                            ),
                          ),
                          SizedBox(
                            width: 96,
                            child: TextField(
                              key: const ValueKey<String>(
                                'custom_lick_key_input',
                              ),
                              controller: _keyController,
                              decoration: InputDecoration(
                                labelText: l10n.licksFieldKey,
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 112,
                            child: TextField(
                              key: const ValueKey<String>(
                                'custom_lick_tempo_input',
                              ),
                              controller: _tempoController,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: l10n.licksFieldTempo,
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        key: const ValueKey<String>(
                          'custom_lick_scale_dropdown',
                        ),
                        initialValue: _scaleId,
                        isDense: true,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: l10n.licksFieldScale,
                          border: const OutlineInputBorder(),
                        ),
                        items: ScaleLibrary.allScales
                            .map(
                              (s) => DropdownMenuItem<String>(
                                value: s.id,
                                child: Text(
                                  s.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: (v) {
                          if (v != null) setState(() => _scaleId = v);
                        },
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const ValueKey<String>('custom_lick_chords_input'),
                        controller: _chordsController,
                        decoration: InputDecoration(
                          labelText: l10n.licksFieldChords,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const ValueKey<String>(
                          'custom_lick_description_input',
                        ),
                        controller: _descriptionController,
                        decoration: InputDecoration(
                          labelText: l10n.licksFieldDescription,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const ValueKey<String>('custom_lick_tab_input'),
                        controller: _tabController,
                        onChanged: (_) => setState(() => _error = null),
                        style: const TextStyle(fontFamily: 'Consolas'),
                        decoration: InputDecoration(
                          labelText: l10n.licksFieldTabNotation,
                          border: const OutlineInputBorder(),
                          isDense: true,
                          suffixIcon: IconButton(
                            key: const ValueKey<String>(
                              'custom_lick_tab_help_button',
                            ),
                            tooltip: l10n.licksTabHelpTooltip,
                            icon: const Icon(Icons.help_outline, size: 20),
                            onPressed: () {
                              final dialogL10n = widget.l10n;
                              showDialog<void>(
                                context: context,
                                builder: (_) =>
                                    LickTabHelpDialog(l10n: dialogL10n),
                              );
                            },
                          ),
                        ),
                      ),
                      if (previewTab != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Text(
                              previewTab,
                              style: const TextStyle(
                                fontFamily: 'Consolas',
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (widget.existing != null && widget.onDelete != null)
                    TextButton.icon(
                      key: const ValueKey<String>('custom_lick_delete_button'),
                      onPressed: () {
                        widget.onDelete!();
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: Text(l10n.licksDeleteAction),
                    ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.chartsClose),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const ValueKey<String>('custom_lick_save_button'),
                    onPressed: _save,
                    child: Text(l10n.licksSaveAction),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
