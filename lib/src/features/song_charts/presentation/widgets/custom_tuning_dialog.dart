import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/instrument_l10n.dart';
import 'package:flutter/material.dart';

class InstrumentPickerDialog extends StatefulWidget {
  const InstrumentPickerDialog({
    super.key,
    required this.selected,
    required this.l10n,
  });

  final ChordInstrument selected;
  final AppLocalizations l10n;

  @override
  State<InstrumentPickerDialog> createState() => _InstrumentPickerDialogState();
}

class _InstrumentPickerDialogState extends State<InstrumentPickerDialog> {
  final TextEditingController _filterController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final theme = Theme.of(context);
    final normalizedQuery = _query.trim().toLowerCase();

    final grouped = <InstrumentGroup, List<ChordInstrument>>{};
    for (final instrument in ChordInstrument.values) {
      final label = localizedInstrumentName(l10n, instrument);
      final defaultTuning = instrument.defaultTuning;
      final searchable =
          '$label ${instrument.id} ${defaultTuning.displayNotes} ${instrument.selectorAliases.join(" ")}'
              .toLowerCase();
      if (normalizedQuery.isNotEmpty && !searchable.contains(normalizedQuery)) {
        continue;
      }
      grouped.putIfAbsent(instrument.group, () => <ChordInstrument>[]).add(
        instrument,
      );
    }

    return AlertDialog(
      key: const ValueKey<String>('charts_instrument_picker_dialog'),
      title: Text(l10n.chartsSelectInstrumentTitle),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey<String>('charts_instrument_filter_input'),
              controller: _filterController,
              autofocus: true,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: l10n.chartsFilterInstrumentsHint,
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 380),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final group in InstrumentGroup.values)
                      if (grouped[group]?.isNotEmpty ?? false) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                          child: Text(
                            localizedInstrumentGroupName(l10n, group),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        for (final instrument in grouped[group]!)
                          ListTile(
                            key: ValueKey<String>(
                              'instrument_option_${instrument.id}',
                            ),
                            dense: true,
                            selected: instrument == widget.selected,
                            leading: Icon(
                              instrument.isKeyboard
                                  ? Icons.piano
                                  : Icons.music_note,
                              size: 20,
                            ),
                            title: Text(
                              localizedInstrumentName(l10n, instrument),
                            ),
                            subtitle: Text(
                              instrument.isKeyboard
                                  ? l10n.chartsKeyboardTuning
                                  : instrument.defaultTuning.displayNotes,
                              style: theme.textTheme.bodySmall,
                            ),
                            trailing: instrument == widget.selected
                                ? const Icon(Icons.check, size: 18)
                                : null,
                            onTap: () => Navigator.of(context).pop(instrument),
                          ),
                      ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.chartsClose),
        ),
      ],
    );
  }
}

class CustomTuningDialog extends StatefulWidget {
  const CustomTuningDialog({
    super.key,
    required this.instrument,
    required this.existingCustomTunings,
    required this.onSave,
    required this.onDelete,
    required this.l10n,
  });

  final ChordInstrument instrument;
  final List<InstrumentTuning> existingCustomTunings;
  final Future<void> Function(InstrumentTuning tuning) onSave;
  final Future<void> Function(String tuningId) onDelete;
  final AppLocalizations l10n;

  @override
  State<CustomTuningDialog> createState() => _CustomTuningDialogState();
}

class _CustomTuningDialogState extends State<CustomTuningDialog> {
  static const List<String> _noteOptions = <String>[
    'C',
    'C#',
    'Db',
    'D',
    'D#',
    'Eb',
    'E',
    'F',
    'F#',
    'Gb',
    'G',
    'G#',
    'Ab',
    'A',
    'A#',
    'Bb',
    'B',
  ];

  static const List<int> _octaveOptions = <int>[0, 1, 2, 3, 4, 5, 6];

  late final TextEditingController _nameController;
  late List<InstrumentTuning> _customTunings;
  String? _editingId;
  late int _stringCount;
  late List<String> _noteNames;
  late List<int> _octaves;
  String? _validationError;
  String? _operationError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _customTunings = List<InstrumentTuning>.of(widget.existingCustomTunings);
    _resetFormFromDefault();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _resetFormFromDefault() {
    final base = widget.instrument.defaultTuning;
    final defaultCount = base.stringCount.clamp(4, 7);
    _editingId = null;
    _nameController.clear();
    _validationError = null;
    _operationError = null;
    _loadStringsFromTuning(base, targetCount: defaultCount);
  }

  void _loadStringsFromTuning(InstrumentTuning tuning, {int? targetCount}) {
    final count = (targetCount ?? tuning.stringCount).clamp(4, 7);
    _stringCount = count;
    _noteNames = List<String>.generate(count, (i) {
      if (i < tuning.openStringNames.length) {
        final normalized = _normalizePickerNote(tuning.openStringNames[i]);
        if (_noteOptions.contains(normalized)) return normalized;
      }
      if (i < tuning.openStringMidi.length) {
        return ChordInstrument.pitchClassName(tuning.openStringMidi[i]);
      }
      return 'E';
    });
    _octaves = List<int>.generate(count, (i) {
      if (i < tuning.openStringMidi.length) {
        return ((tuning.openStringMidi[i] ~/ 12) - 1).clamp(0, 6);
      }
      return 3;
    });
  }

  String _normalizePickerNote(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'E';
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
  }

  void _setStringCount(int count) {
    final clamped = count.clamp(4, 7);
    if (clamped == _stringCount) return;
    setState(() {
      while (_noteNames.length < clamped) {
        _noteNames.add(_noteNames.isEmpty ? 'E' : _noteNames.last);
        _octaves.add(_octaves.isEmpty ? 3 : _octaves.last);
      }
      if (_noteNames.length > clamped) {
        _noteNames = _noteNames.sublist(0, clamped);
        _octaves = _octaves.sublist(0, clamped);
      }
      _stringCount = clamped;
    });
  }

  void _startEditing(InstrumentTuning tuning) {
    setState(() {
      _editingId = tuning.id;
      _nameController.text = tuning.name;
      _validationError = null;
      _operationError = null;
      _loadStringsFromTuning(tuning);
    });
  }

  void _cancelEditing() {
    setState(_resetFormFromDefault);
  }

  bool _isDuplicateName(String candidateName) {
    final normalized = candidateName.trim().toLowerCase();
    final builtIns = BuiltInInstrumentCatalog.builtInTuningsFor(
      widget.instrument,
    );
    if (builtIns.any((t) => t.name.trim().toLowerCase() == normalized)) {
      return true;
    }
    return _customTunings.any(
      (t) => t.id != _editingId && t.name.trim().toLowerCase() == normalized,
    );
  }

  List<int> _buildMidiList() {
    final result = <int>[];
    for (var i = 0; i < _stringCount; i++) {
      final parsed = InstrumentTuning.parseNoteWithOctave(
        '${_noteNames[i]}${_octaves[i]}',
      );
      result.add(parsed?.midi ?? 52);
    }
    return result;
  }

  String _previewString() {
    return List<String>.generate(
      _stringCount,
      (i) => '${_noteNames[i]}${_octaves[i]}',
    ).join(' ');
  }

  Future<void> _submit() async {
    final trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) {
      setState(() {
        _validationError = widget.l10n.chartsCustomTuningNameRequired;
        _operationError = null;
      });
      return;
    }
    if (_isDuplicateName(trimmedName)) {
      setState(() {
        _validationError = widget.l10n.chartsCustomTuningDuplicateName;
        _operationError = null;
      });
      return;
    }

    final midiList = _buildMidiList();
    final id =
        _editingId ??
        'custom_${widget.instrument.id}_${DateTime.now().microsecondsSinceEpoch}';
    final profile = widget.instrument.profile;
    final tuning = InstrumentTuning(
      id: id,
      instrumentId: widget.instrument.id,
      name: trimmedName,
      openStringMidi: List<int>.unmodifiable(midiList),
      openStringNames: List<String>.unmodifiable(_noteNames),
      maxFret: profile.maxFret > 0 ? profile.maxFret : 15,
      maxSpan: profile.maxSpan > 0 ? profile.maxSpan : 4,
      isDefault: false,
      isReentrant: InstrumentTuning.detectReentrant(midiList),
      isCustom: true,
      shortStringCapo:
          widget.instrument == ChordInstrument.banjo5 && _stringCount == 5
          ? 5
          : null,
    );

    setState(() {
      _saving = true;
      _validationError = null;
      _operationError = null;
    });
    try {
      await widget.onSave(tuning);
      if (!mounted) return;
      setState(() {
        _customTunings.removeWhere((item) => item.id == tuning.id);
        _customTunings.add(tuning);
        _customTunings.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        _saving = false;
        _resetFormFromDefault();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _operationError = widget.l10n.chartsCustomTuningSaveError;
      });
    }
  }

  Future<void> _deleteTuning(InstrumentTuning tuning) async {
    setState(() {
      _saving = true;
      _operationError = null;
    });
    try {
      await widget.onDelete(tuning.id);
      if (!mounted) return;
      setState(() {
        _customTunings.removeWhere((item) => item.id == tuning.id);
        if (_editingId == tuning.id) {
          _resetFormFromDefault();
        }
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _operationError = widget.l10n.chartsCustomTuningSaveError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final theme = Theme.of(context);
    final instrumentLabel = localizedInstrumentName(l10n, widget.instrument);

    return AlertDialog(
      key: const ValueKey<String>('custom_tuning_dialog'),
      scrollable: true,
      title: Text('${l10n.chartsCustomTuningsTitle} • $instrumentLabel'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_customTunings.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  l10n.chartsCustomTuningEmpty,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else ...[
              for (final tuning in _customTunings)
                Card(
                  key: ValueKey<String>('custom_tuning_item_${tuning.id}'),
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    dense: true,
                    title: Text(tuning.name),
                    subtitle: Text(
                      tuning.displayNotesWithOctaves,
                      style: const TextStyle(fontFamily: 'Consolas'),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: ValueKey<String>(
                            'custom_tuning_edit_${tuning.id}',
                          ),
                          tooltip: l10n.chartsEditCustomTuning,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: _saving
                              ? null
                              : () => _startEditing(tuning),
                        ),
                        IconButton(
                          key: ValueKey<String>(
                            'custom_tuning_delete_${tuning.id}',
                          ),
                          tooltip: l10n.chartsCustomTuningDelete,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: _saving
                              ? null
                              : () => _deleteTuning(tuning),
                        ),
                      ],
                    ),
                  ),
                ),
              const Divider(height: 20),
            ],
            if (_operationError != null) ...[
              Card(
                key: const ValueKey<String>('custom_tuning_error_card'),
                color: theme.colorScheme.errorContainer,
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    _operationError!,
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                ),
              ),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    _editingId == null
                        ? l10n.chartsAddCustomTuning
                        : l10n.chartsEditCustomTuning,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_editingId != null)
                  TextButton(
                    key: const ValueKey<String>('custom_tuning_cancel_edit'),
                    onPressed: _saving ? null : _cancelEditing,
                    child: Text(l10n.chartsCustomTuningCancelEdit),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey<String>('custom_tuning_name_input'),
              controller: _nameController,
              decoration: InputDecoration(
                labelText: l10n.chartsCustomTuningNameLabel,
                hintText: l10n.chartsCustomTuningNameHint,
                errorText: _validationError,
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  l10n.chartsCustomTuningStringsLabel,
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(width: 12),
                DropdownButton<int>(
                  key: const ValueKey<String>('custom_tuning_string_count'),
                  value: _stringCount,
                  items: const <int>[4, 5, 6, 7]
                      .map(
                        (count) => DropdownMenuItem<int>(
                          value: count,
                          child: Text('$count'),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) _setStringCount(value);
                        },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List<Widget>.generate(_stringCount, (index) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.chartsCustomTuningStringIndex(index + 1),
                        style: theme.textTheme.labelSmall,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DropdownButton<String>(
                            key: ValueKey<String>(
                              'custom_tuning_note_$index',
                            ),
                            value: _noteNames[index],
                            isDense: true,
                            underline: const SizedBox.shrink(),
                            items: _noteOptions
                                .map(
                                  (note) => DropdownMenuItem<String>(
                                    value: note,
                                    child: Text(note),
                                  ),
                                )
                                .toList(growable: false),
                            onChanged: _saving
                                ? null
                                : (value) {
                                    if (value == null) return;
                                    setState(() => _noteNames[index] = value);
                                  },
                          ),
                          DropdownButton<int>(
                            key: ValueKey<String>(
                              'custom_tuning_octave_$index',
                            ),
                            value: _octaves[index],
                            isDense: true,
                            underline: const SizedBox.shrink(),
                            items: _octaveOptions
                                .map(
                                  (oct) => DropdownMenuItem<int>(
                                    value: oct,
                                    child: Text('$oct'),
                                  ),
                                )
                                .toList(growable: false),
                            onChanged: _saving
                                ? null
                                : (value) {
                                    if (value == null) return;
                                    setState(() => _octaves[index] = value);
                                  },
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.chartsCustomTuningPreview(_previewString()),
              key: const ValueKey<String>('custom_tuning_preview_text'),
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'Consolas',
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.chartsClose),
        ),
        FilledButton(
          key: const ValueKey<String>('custom_tuning_save_button'),
          onPressed: _saving ? null : _submit,
          child: Text(l10n.chartsCustomTuningSave),
        ),
      ],
    );
  }
}
