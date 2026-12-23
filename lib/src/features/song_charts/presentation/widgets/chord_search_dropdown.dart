import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_catalog.dart';
import 'package:bandmole/src/features/song_charts/domain/parsed_chord.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Accessible, keyboard-navigable searchable chord dropdown that wraps the
/// primary Song Charts search input while preserving `charts_search_input`
/// and `charts_clear_search` widget contracts.
class ChordSearchDropdown extends StatefulWidget {
  const ChordSearchDropdown({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.l10n,
    required this.onQueryChanged,
    required this.onSubmitted,
    required this.onSelectChord,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final AppLocalizations l10n;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<String> onSelectChord;
  final VoidCallback onClear;

  @override
  State<ChordSearchDropdown> createState() => _ChordSearchDropdownState();
}

class _ChordSearchDropdownState extends State<ChordSearchDropdown> {
  static const double _estimatedRowHeight = 52.0;

  final ScrollController _scrollController = ScrollController();
  bool _isOpen = false;
  int _highlightedIndex = -1;
  List<ChordCatalogEntry> _suggestions = const <ChordCatalogEntry>[];
  String _lastText = '';

  @override
  void initState() {
    super.initState();
    _lastText = widget.controller.text;
    _suggestions = ChordCatalog.search(widget.controller.text);
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToHighlighted() {
    if (_highlightedIndex < 0 || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    final itemTop = _highlightedIndex * _estimatedRowHeight;
    final itemBottom = itemTop + _estimatedRowHeight;
    final viewportTop = position.pixels;
    final viewportBottom = viewportTop + position.viewportDimension;

    double? targetOffset;
    if (itemTop < viewportTop) {
      targetOffset = itemTop;
    } else if (itemBottom > viewportBottom) {
      targetOffset = itemBottom - position.viewportDimension;
    }
    if (targetOffset != null) {
      _scrollController.jumpTo(
        targetOffset.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    }
  }

  void _onControllerChanged() {
    if (widget.controller.text == _lastText) return;
    _lastText = widget.controller.text;
    if (mounted) {
      setState(() {
        _isOpen = false;
        _highlightedIndex = -1;
      });
    }
  }

  void _closeDropdown() {
    if (!_isOpen) return;
    setState(() {
      _isOpen = false;
      _highlightedIndex = -1;
    });
  }

  void _refreshSuggestions(String query, {required bool open}) {
    final matches = ChordCatalog.search(query, limit: 20);
    setState(() {
      _suggestions = matches;
      _isOpen = open && matches.isNotEmpty;
      _highlightedIndex = -1;
    });
  }

  void _selectEntry(ChordCatalogEntry entry) {
    _lastText = entry.symbol;
    setState(() {
      _isOpen = false;
      _highlightedIndex = -1;
    });
    widget.controller.value = TextEditingValue(
      text: entry.symbol,
      selection: TextSelection.collapsed(offset: entry.symbol.length),
    );
    widget.onSelectChord(entry.symbol);
  }

  void _toggleDropdown() {
    if (_isOpen) {
      setState(() {
        _isOpen = false;
        _highlightedIndex = -1;
      });
      return;
    }
    widget.focusNode.requestFocus();
    _refreshSuggestions(widget.controller.text, open: true);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      if (!_isOpen) {
        final matches = ChordCatalog.search(widget.controller.text, limit: 20);
        if (matches.isEmpty) return KeyEventResult.ignored;
        setState(() {
          _suggestions = matches;
          _isOpen = true;
          _highlightedIndex = 0;
        });
        return KeyEventResult.handled;
      }
      if (_suggestions.isNotEmpty) {
        setState(() {
          _highlightedIndex = (_highlightedIndex + 1) % _suggestions.length;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollToHighlighted();
        });
        return KeyEventResult.handled;
      }
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      if (_isOpen && _suggestions.isNotEmpty) {
        setState(() {
          _highlightedIndex = _highlightedIndex <= 0
              ? _suggestions.length - 1
              : _highlightedIndex - 1;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollToHighlighted();
        });
        return KeyEventResult.handled;
      }
    }

    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (_isOpen) {
        setState(() {
          _isOpen = false;
          _highlightedIndex = -1;
        });
        return KeyEventResult.handled;
      }
    }

    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      if (_isOpen && _suggestions.isNotEmpty) {
        if (_highlightedIndex >= 0 && _highlightedIndex < _suggestions.length) {
          _selectEntry(_suggestions[_highlightedIndex]);
          return KeyEventResult.handled;
        }
        // If the user typed a descriptive full-name query (e.g. "diminished fifth")
        // rather than a direct chord symbol, Enter selects the top catalog match.
        if (ParsedChord.tryParse(widget.controller.text) == null) {
          _selectEntry(_suggestions.first);
          return KeyEventResult.handled;
        }
      }
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final hasText = widget.controller.text.isNotEmpty;

    return TapRegion(
      onTapOutside: (_) => _closeDropdown(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Focus(
            onKeyEvent: _handleKeyEvent,
            child: TextField(
              key: const ValueKey<String>('charts_search_input'),
              controller: widget.controller,
              focusNode: widget.focusNode,
              onChanged: (value) {
                _lastText = value;
                widget.onQueryChanged(value);
                _refreshSuggestions(value, open: value.trim().isNotEmpty);
              },
            onSubmitted: (value) {
              if (_isOpen &&
                  _suggestions.isNotEmpty &&
                  ParsedChord.tryParse(value) == null) {
                final target =
                    (_highlightedIndex >= 0 &&
                        _highlightedIndex < _suggestions.length)
                    ? _suggestions[_highlightedIndex]
                    : _suggestions.first;
                _selectEntry(target);
                return;
              }
              setState(() {
                _isOpen = false;
                _highlightedIndex = -1;
              });
              widget.onSubmitted(value);
            },
            decoration: InputDecoration(
              hintText: widget.l10n.chartsSearchHint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasText)
                    IconButton(
                      key: const ValueKey<String>('charts_clear_search'),
                      tooltip: widget.l10n.chartsClearSearch,
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        setState(() {
                          _isOpen = false;
                          _highlightedIndex = -1;
                        });
                        widget.onClear();
                      },
                    ),
                  IconButton(
                    key: const ValueKey<String>('charts_dropdown_toggle'),
                    tooltip: widget.l10n.chartsBrowseChordsTooltip,
                    icon: Icon(
                      _isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                    ),
                    onPressed: _toggleDropdown,
                  ),
                ],
              ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        if (_isOpen && _suggestions.isNotEmpty) ...[
          const SizedBox(height: 4),
          Material(
            key: const ValueKey<String>('charts_chord_dropdown_list'),
            elevation: 3,
            borderRadius: BorderRadius.circular(8),
            color: cs.surfaceContainerHigh,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView.separated(
                controller: _scrollController,
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: _suggestions.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, color: cs.outlineVariant),
                itemBuilder: (context, index) {
                  final entry = _suggestions[index];
                  final isHighlighted = index == _highlightedIndex;
                  return InkWell(
                    key: ValueKey<String>(
                      'chord_dropdown_item_${entry.symbol}',
                    ),
                    onTap: () => _selectEntry(entry),
                    child: Container(
                      color: isHighlighted ? cs.primaryContainer : null,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 68),
                            child: Text(
                              entry.symbol,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isHighlighted
                                    ? cs.onPrimaryContainer
                                    : cs.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  entry.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: isHighlighted
                                        ? cs.onPrimaryContainer
                                        : cs.onSurface,
                                  ),
                                ),
                                Text(
                                  entry.intervalFormula,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontFamily: 'Consolas',
                                    color: isHighlighted
                                        ? cs.onPrimaryContainer
                                        : cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ],
      ),
    );
  }
}
