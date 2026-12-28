import 'package:bandmole/src/features/preferences/domain/pedal_bindings.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/pedal_bindings_provider.dart';
import 'package:bandmole/src/features/preferences/presentation/views/preferences_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/test_app.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PedalBindings model', () {
    test('serializes cleanly, deduplicates conflicting keys, and supports presets', () {
      const defaults = PedalBindings();
      expect(defaults.enabled, isFalse);
      expect(defaults.keyFor(PedalAction.toggleScroll), PedalKeyOption.space);

      final airTurn = PedalBindings.airTurnPageFlip(enabled: true);
      final json = airTurn.toJsonString();
      final decoded = PedalBindings.fromJsonString(json);
      expect(decoded, airTurn);
      expect(decoded.hashCode, airTurn.hashCode);

      // Assigning Space to nextSong automatically clears Space from toggleScroll.
      final reassigned = airTurn.withActionKey(
        PedalAction.nextSong,
        PedalKeyOption.space,
      );
      expect(reassigned.nextSongKey, PedalKeyOption.space);
      expect(reassigned.toggleScrollKey, PedalKeyOption.none);

      expect(PedalBindings.fromJsonString('not-json'), const PedalBindings());
      expect(PedalKeyOption.fromId('unknown'), PedalKeyOption.none);
      expect(
        PedalBindings.setlistArrows().nextSongKey,
        PedalKeyOption.pageDown,
      );
    });
  });

  testWidgets('PedalPreferencesCard inside PreferenceView toggles shortcuts, presets, and dropdowns', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    late ProviderContainer container;
    await tester.pumpWidget(
      buildTestApp(
        home: Consumer(
          builder: (context, ref, _) {
            container = ProviderScope.containerOf(context);
            return const PreferenceView();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final listScrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('pref_pedal_enable_switch')),
      200,
      scrollable: listScrollable,
    );
    await tester.pumpAndSettle();

    // Enable foot-pedal shortcuts
    await tester.tap(
      find.byKey(const ValueKey<String>('pref_pedal_enable_switch')),
    );
    await tester.pumpAndSettle();
    expect(container.read(pedalBindingsProvider).enabled, isTrue);

    // Apply Setlist Arrows preset
    final arrowsChip = find.byKey(
      const ValueKey<String>('pref_pedal_preset_arrows'),
    );
    await tester.scrollUntilVisible(arrowsChip, 200, scrollable: listScrollable);
    await tester.ensureVisible(arrowsChip);
    await tester.pumpAndSettle();
    await tester.tap(arrowsChip);
    await tester.pumpAndSettle();
    expect(
      container.read(pedalBindingsProvider).nextSongKey,
      PedalKeyOption.pageDown,
    );

    // Change an action dropdown
    final nextSongDropdown = find.byKey(
      const ValueKey<String>('pref_pedal_action_next_song'),
    );
    await tester.scrollUntilVisible(
      nextSongDropdown,
      200,
      scrollable: listScrollable,
    );
    await tester.ensureVisible(nextSongDropdown);
    await tester.pumpAndSettle();
    await tester.tap(nextSongDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('N').last);
    await tester.pumpAndSettle();
    expect(container.read(pedalBindingsProvider).nextSongKey, PedalKeyOption.keyN);

    // Reset defaults
    final resetBtn = find.byKey(
      const ValueKey<String>('pref_pedal_preset_reset'),
    );
    await tester.ensureVisible(resetBtn);
    await tester.pumpAndSettle();
    await tester.tap(resetBtn);
    await tester.pumpAndSettle();
    expect(container.read(pedalBindingsProvider).enabled, isFalse);
  });
}
