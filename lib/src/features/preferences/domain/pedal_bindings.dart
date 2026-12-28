import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum PedalAction {
  toggleScroll('toggle_scroll'),
  scrollPageDown('scroll_page_down'),
  scrollPageUp('scroll_page_up'),
  nextSong('next_song'),
  previousSong('previous_song');

  const PedalAction(this.id);
  final String id;
}

/// Curated HID keyboard keys commonly emitted by Bluetooth stage foot-pedals
/// (AirTurn, PageFlip, Donner, IK Multimedia BlueTurn).
enum PedalKeyOption {
  none('none', 'Unassigned', null),
  space('space', 'Space', LogicalKeyboardKey.space),
  pageDown('page_down', 'Page Down', LogicalKeyboardKey.pageDown),
  pageUp('page_up', 'Page Up', LogicalKeyboardKey.pageUp),
  arrowRight('arrow_right', 'Arrow Right', LogicalKeyboardKey.arrowRight),
  arrowLeft('arrow_left', 'Arrow Left', LogicalKeyboardKey.arrowLeft),
  arrowDown('arrow_down', 'Arrow Down', LogicalKeyboardKey.arrowDown),
  arrowUp('arrow_up', 'Arrow Up', LogicalKeyboardKey.arrowUp),
  enter('enter', 'Enter', LogicalKeyboardKey.enter),
  keyN('key_n', 'N', LogicalKeyboardKey.keyN),
  keyP('key_p', 'P', LogicalKeyboardKey.keyP);

  const PedalKeyOption(this.id, this.label, this.logicalKey);

  final String id;
  final String label;
  final LogicalKeyboardKey? logicalKey;

  static PedalKeyOption fromId(String? id) {
    if (id == null) return PedalKeyOption.none;
    for (final option in values) {
      if (option.id == id) return option;
    }
    return PedalKeyOption.none;
  }
}

@immutable
class PedalBindings {
  const PedalBindings({
    this.enabled = false,
    this.toggleScrollKey = PedalKeyOption.space,
    this.scrollPageDownKey = PedalKeyOption.pageDown,
    this.scrollPageUpKey = PedalKeyOption.pageUp,
    this.nextSongKey = PedalKeyOption.arrowRight,
    this.previousSongKey = PedalKeyOption.arrowLeft,
  });

  factory PedalBindings.airTurnPageFlip({bool enabled = true}) => PedalBindings(
    enabled: enabled,
    toggleScrollKey: PedalKeyOption.space,
    scrollPageDownKey: PedalKeyOption.pageDown,
    scrollPageUpKey: PedalKeyOption.pageUp,
    nextSongKey: PedalKeyOption.arrowRight,
    previousSongKey: PedalKeyOption.arrowLeft,
  );

  factory PedalBindings.setlistArrows({bool enabled = true}) => PedalBindings(
    enabled: enabled,
    toggleScrollKey: PedalKeyOption.space,
    scrollPageDownKey: PedalKeyOption.arrowDown,
    scrollPageUpKey: PedalKeyOption.arrowUp,
    nextSongKey: PedalKeyOption.pageDown,
    previousSongKey: PedalKeyOption.pageUp,
  );

  final bool enabled;
  final PedalKeyOption toggleScrollKey;
  final PedalKeyOption scrollPageDownKey;
  final PedalKeyOption scrollPageUpKey;
  final PedalKeyOption nextSongKey;
  final PedalKeyOption previousSongKey;

  PedalKeyOption keyFor(PedalAction action) {
    switch (action) {
      case PedalAction.toggleScroll:
        return toggleScrollKey;
      case PedalAction.scrollPageDown:
        return scrollPageDownKey;
      case PedalAction.scrollPageUp:
        return scrollPageUpKey;
      case PedalAction.nextSong:
        return nextSongKey;
      case PedalAction.previousSong:
        return previousSongKey;
    }
  }

  PedalBindings copyWith({
    bool? enabled,
    PedalKeyOption? toggleScrollKey,
    PedalKeyOption? scrollPageDownKey,
    PedalKeyOption? scrollPageUpKey,
    PedalKeyOption? nextSongKey,
    PedalKeyOption? previousSongKey,
  }) {
    return PedalBindings(
      enabled: enabled ?? this.enabled,
      toggleScrollKey: toggleScrollKey ?? this.toggleScrollKey,
      scrollPageDownKey: scrollPageDownKey ?? this.scrollPageDownKey,
      scrollPageUpKey: scrollPageUpKey ?? this.scrollPageUpKey,
      nextSongKey: nextSongKey ?? this.nextSongKey,
      previousSongKey: previousSongKey ?? this.previousSongKey,
    );
  }

  /// Assigns [key] to [action], clearing any duplicate assignment on another
  /// action so a single foot-pedal switch never triggers conflicting actions.
  PedalBindings withActionKey(PedalAction action, PedalKeyOption key) {
    PedalKeyOption resolve(PedalAction candidate) {
      if (candidate == action) return key;
      final existing = keyFor(candidate);
      if (key != PedalKeyOption.none && existing == key) {
        return PedalKeyOption.none;
      }
      return existing;
    }

    return PedalBindings(
      enabled: enabled,
      toggleScrollKey: resolve(PedalAction.toggleScroll),
      scrollPageDownKey: resolve(PedalAction.scrollPageDown),
      scrollPageUpKey: resolve(PedalAction.scrollPageUp),
      nextSongKey: resolve(PedalAction.nextSong),
      previousSongKey: resolve(PedalAction.previousSong),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'enabled': enabled,
    'toggleScroll': toggleScrollKey.id,
    'scrollPageDown': scrollPageDownKey.id,
    'scrollPageUp': scrollPageUpKey.id,
    'nextSong': nextSongKey.id,
    'previousSong': previousSongKey.id,
  };

  String toJsonString() => jsonEncode(toJson());

  factory PedalBindings.fromJson(Map<String, Object?> json) {
    return PedalBindings(
      enabled: json['enabled'] == true,
      toggleScrollKey: PedalKeyOption.fromId(json['toggleScroll'] as String?),
      scrollPageDownKey: PedalKeyOption.fromId(
        json['scrollPageDown'] as String?,
      ),
      scrollPageUpKey: PedalKeyOption.fromId(json['scrollPageUp'] as String?),
      nextSongKey: PedalKeyOption.fromId(json['nextSong'] as String?),
      previousSongKey: PedalKeyOption.fromId(json['previousSong'] as String?),
    );
  }

  static PedalBindings fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const PedalBindings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<Object?, Object?>) {
        return PedalBindings.fromJson(decoded.cast<String, Object?>());
      }
    } catch (_) {}
    return const PedalBindings();
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PedalBindings &&
            enabled == other.enabled &&
            toggleScrollKey == other.toggleScrollKey &&
            scrollPageDownKey == other.scrollPageDownKey &&
            scrollPageUpKey == other.scrollPageUpKey &&
            nextSongKey == other.nextSongKey &&
            previousSongKey == other.previousSongKey;
  }

  @override
  int get hashCode => Object.hash(
    enabled,
    toggleScrollKey,
    scrollPageDownKey,
    scrollPageUpKey,
    nextSongKey,
    previousSongKey,
  );
}
