import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/auto_scrollable_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AutoScrollableTextNotifier extends Notifier<AutoScrollableText> {
  static const double _boundaryTolerance = 1.0;
  static const String defaultFontSizeSettingKey = 'reader_default_font_size';

  @override
  AutoScrollableText build() {
    Future<void>.microtask(_restorePersistedFontSize);
    return const AutoScrollableText(
      isScrolling: false,
      isAtEnd: false,
      isAtStart: true,
      scrollSpeed: 5,
      textFontSize: 18.0,
    );
  }

  Future<void> _restorePersistedFontSize() async {
    try {
      final saved = await ref
          .read(appSettingsRepositoryProvider)
          .getDouble(defaultFontSizeSettingKey);
      if (saved != null && saved >= 8.0 && ref.mounted) {
        state = state.copyWith(textFontSize: saved);
      }
    } catch (_) {
      // Keep default font size if settings are unavailable.
    }
  }

  Future<void> _persistFontSize(double fontSize) async {
    try {
      await ref
          .read(appSettingsRepositoryProvider)
          .setDouble(defaultFontSizeSettingKey, fontSize);
    } catch (_) {
      // Ignore persistence errors during live performance.
    }
  }

  void increaseTextFontSize() {
    final next = state.textFontSize + 1.0;
    state = state.copyWith(textFontSize: next);
    _persistFontSize(next);
  }

  void decreaseTextFontSize() {
    if (state.textFontSize > 8.0) {
      final next = state.textFontSize - 1.0;
      state = state.copyWith(textFontSize: next);
      _persistFontSize(next);
    }
  }

  void setPositionState({
    required double screenOffset,
    required double screenMaxExtent,
  }) {
    final isAtStart = screenOffset <= _boundaryTolerance;
    final isAtEnd = screenMaxExtent <= 0.0
        ? true
        : screenOffset >= (screenMaxExtent - _boundaryTolerance);

    if (state.isAtStart != isAtStart || state.isAtEnd != isAtEnd) {
      state = state.copyWith(isAtEnd: isAtEnd, isAtStart: isAtStart);
    }
  }

  void setScrollSpeed(int value) {
    state = state.copyWith(scrollSpeed: value.clamp(1, 99));
  }

  int increaseScrollSpeed() {
    if (state.scrollSpeed < 99) {
      state = state.copyWith(scrollSpeed: state.scrollSpeed + 1);
    }
    return state.scrollSpeed;
  }

  int decreaseScrollSpeed() {
    if (state.scrollSpeed > 1) {
      state = state.copyWith(scrollSpeed: state.scrollSpeed - 1);
    }
    return state.scrollSpeed;
  }

  bool toggleIsScrolling() {
    state = state.copyWith(isScrolling: !state.isScrolling);
    return state.isScrolling;
  }

  bool setIsScrolling(bool isScrolling) {
    state = state.copyWith(isScrolling: isScrolling);
    return state.isScrolling;
  }

  void jumpToStart() {
    state = state.copyWith(
      isScrolling: false,
      pendingCommand: ScrollCommand.jumpToStart,
    );
  }

  void jumpToEnd() {
    state = state.copyWith(
      isScrolling: false,
      pendingCommand: ScrollCommand.jumpToEnd,
    );
  }

  void scrollPageDown() {
    state = state.copyWith(
      isScrolling: false,
      pendingCommand: ScrollCommand.pageDown,
    );
  }

  void scrollPageUp() {
    state = state.copyWith(
      isScrolling: false,
      pendingCommand: ScrollCommand.pageUp,
    );
  }

  void clearPendingCommand() {
    if (state.pendingCommand != null) {
      state = state.copyWith(pendingCommand: null);
    }
  }

  void resetScrollState() {
    state = state.copyWith(
      isScrolling: false,
      isAtStart: true,
      isAtEnd: false,
      pendingCommand: null,
    );
  }
}

final autoScrollableTextProvider =
    NotifierProvider<AutoScrollableTextNotifier, AutoScrollableText>(
      AutoScrollableTextNotifier.new,
    );
