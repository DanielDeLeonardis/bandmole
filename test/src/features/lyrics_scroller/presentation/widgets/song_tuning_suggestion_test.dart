import 'package:bandmole/src/core/widgets/keyboard_diagram_painter.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../helpers/test_app.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('SongFormatter filters conditional directives for all 12 instruments and parses tuning metadata', () {
    const chordPro = '''
{title: Multi-Instrument Tune}
{meta: tuning Drop D}
{comment-mandolin: Chop on beats 2 and 4}
{comment-banjo: Roll pattern}
{comment-piano: Play block chords}
{comment-piano!: Fretted strum}
{comment-baritone-uke: Baritone voicing}
{comment-cavaquinho: Samba rhythm}
{comment-bouzouki: Drone G}
{comment-7-string: Low B intro}
{comment-5-string-bass: Low B pedal}
{comment-tenor-banjo: Treble melody}
{comment: Active tuning is %{tuning}}
[D]Hello world
''';

    final mandolin = SongFormatter.parse(
      chordPro,
      activeInstrument: ChordInstrument.mandolin.id,
      activeSelectors: ChordInstrument.mandolin.selectorAliases.toSet(),
    );
    expect(mandolin.tuning, 'Drop D');
    final mandolinLines = mandolin.sections
        .expand((s) => s.lines)
        .map((l) => l.plainText)
        .toList();
    expect(mandolinLines, contains('Chop on beats 2 and 4'));
    expect(mandolinLines, contains('Fretted strum'));
    expect(mandolinLines, contains('Active tuning is Drop D'));
    expect(mandolinLines, isNot(contains('Play block chords')));

    final piano = SongFormatter.parse(
      chordPro,
      activeInstrument: ChordInstrument.piano.id,
      activeSelectors: ChordInstrument.piano.selectorAliases.toSet(),
    );
    final pianoLines = piano.sections
        .expand((s) => s.lines)
        .map((l) => l.plainText)
        .toList();
    expect(pianoLines, contains('Play block chords'));
    expect(pianoLines, isNot(contains('Fretted strum')));

    final baritone = SongFormatter.parse(
      chordPro,
      activeInstrument: ChordInstrument.baritoneUkulele.id,
      activeSelectors: ChordInstrument.baritoneUkulele.selectorAliases.toSet(),
    );
    expect(
      baritone.sections.expand((s) => s.lines).map((l) => l.plainText),
      contains('Baritone voicing'),
    );

    final cavaco = SongFormatter.parse(
      chordPro,
      activeInstrument: ChordInstrument.cavaquinho.id,
      activeSelectors: ChordInstrument.cavaquinho.selectorAliases.toSet(),
    );
    expect(
      cavaco.sections.expand((s) => s.lines).map((l) => l.plainText),
      contains('Samba rhythm'),
    );

    final bouzouki = SongFormatter.parse(
      chordPro,
      activeInstrument: ChordInstrument.bouzouki.id,
      activeSelectors: ChordInstrument.bouzouki.selectorAliases.toSet(),
    );
    expect(
      bouzouki.sections.expand((s) => s.lines).map((l) => l.plainText),
      contains('Drone G'),
    );

    final guitar7 = SongFormatter.parse(
      chordPro,
      activeInstrument: ChordInstrument.guitar7.id,
      activeSelectors: ChordInstrument.guitar7.selectorAliases.toSet(),
    );
    expect(
      guitar7.sections.expand((s) => s.lines).map((l) => l.plainText),
      contains('Low B intro'),
    );

    final bass5 = SongFormatter.parse(
      chordPro,
      activeInstrument: ChordInstrument.bass5.id,
      activeSelectors: ChordInstrument.bass5.selectorAliases.toSet(),
    );
    expect(
      bass5.sections.expand((s) => s.lines).map((l) => l.plainText),
      contains('Low B pedal'),
    );

    final tenorBanjo = SongFormatter.parse(
      chordPro,
      activeInstrument: ChordInstrument.banjoTenor.id,
      activeSelectors: ChordInstrument.banjoTenor.selectorAliases.toSet(),
    );
    expect(
      tenorBanjo.sections.expand((s) => s.lines).map((l) => l.plainText),
      contains('Treble melody'),
    );
  });

  testWidgets('AutoScrollableTextWidget surfaces {meta: tuning} quick-switch banner and switches Charts tuning on tap', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    const songText = '''
{title: Drop D Anthem}
{meta: tuning Drop D}
[D]Drop D chord
''';

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: buildLocalizedMaterialApp(
          home: const Scaffold(
            body: AutoScrollableTextWidget(text: songText),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('song_tuning_suggestion_banner')),
      findsOneWidget,
    );
    expect(find.textContaining('Drop D'), findsWidgets);

    await tester.tap(
      find.byKey(const ValueKey<String>('song_tuning_switch_button')),
    );
    await tester.pumpAndSettle();

    expect(
      container.read(songChartsControllerProvider).activeTuning.id,
      'drop_d',
    );
    expect(
      find.byKey(const ValueKey<String>('song_tuning_suggestion_banner')),
      findsNothing,
    );

    // Switch Charts to Piano and tap chord -> popover renders KeyboardDiagramWidget
    await container
        .read(songChartsControllerProvider.notifier)
        .setInstrument(ChordInstrument.piano);
    await tester.pumpAndSettle();
    await tester.tap(find.text('D').first);
    await tester.pumpAndSettle();
    expect(find.byType(KeyboardDiagramWidget), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Multi-song {new_song} file with tuning in song 2 shows dismissible banner (TD-22)
    const multiSongText = '''
{title: Song One}
[G]Standard song
{new_song}
{title: Song Two}
{meta: tuning DADGAD}
[D]Celtic chord
''';
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: buildLocalizedMaterialApp(
          home: const Scaffold(
            body: AutoScrollableTextWidget(text: multiSongText),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('song_tuning_suggestion_banner')),
      findsOneWidget,
    );
    expect(find.textContaining('DADGAD'), findsWidgets);

    await tester.tap(
      find.byKey(const ValueKey<String>('song_tuning_dismiss_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('song_tuning_suggestion_banner')),
      findsNothing,
    );
  });
}
