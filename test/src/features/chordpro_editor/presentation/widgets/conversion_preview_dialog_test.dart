import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/text_to_chordpro_converter.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/conversion_preview_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../../helpers/test_app.dart';

void main() {
  const sampleSheet = '''
Title: Stage Song
Artist: BandMole
Key: G
G: 320003
A: 577655

[Intro]
e|---3---|
B|---0---|
G|---0---|
D|---0---|
A|---2---|
E|---3---|

[Verse 1]
G     D
Hello world
A quiet line
''';

  testWidgets(
    'ConversionPreviewDialog renders side-by-side on wide screens, updates live on category toggles, and returns summary on Apply',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      TextToChordProConversionSummary? returned;
      await tester.pumpWidget(
        buildLocalizedMaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  returned = await showDialog<TextToChordProConversionSummary>(
                    context: context,
                    builder: (_) => ConversionPreviewDialog(
                      sourceText: sampleSheet,
                      l10n: EnglishAppLocalizations(),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('conversion_preview_dialog')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('conversion_preview_before')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('conversion_preview_after')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('conversion_ambiguous_banner')),
        findsOneWidget,
      );

      // Uncheck metadata headers and chord definitions -> live preview updates!
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_toggle_metadata')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_toggle_chord_defs')),
      );
      await tester.pumpAndSettle();

      // Toggle sections, tablature, and chords off and back on.
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_toggle_sections')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_toggle_tablature')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_toggle_chords')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_toggle_sections')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_toggle_tablature')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_toggle_chords')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_apply_button')),
      );
      await tester.pumpAndSettle();

      expect(returned, isNotNull);
      expect(returned!.document.text, isNot(contains('{title: Stage Song}')));
      expect(returned!.document.text, isNot(contains('{define: G')));
      expect(returned!.document.text, contains('{start_of_tab: Intro}'));
      expect(returned!.document.text, contains('{start_of_verse: Verse 1}'));
      expect(returned!.document.text, contains('[G]Hello [D]world'));
    },
  );

  testWidgets(
    'ConversionPreviewDialog switches Before/After cleanly on narrow phone and short landscape viewports and handles Cancel and no-change sheets',
    (tester) async {
      // Narrow phone 360x640
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final plainWithManyAmbiguous = List<String>.generate(
        8,
        (i) => 'A line number $i',
      ).join('\n');

      TextToChordProConversionSummary? returned;
      await tester.pumpWidget(
        buildLocalizedMaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  returned = await showDialog<TextToChordProConversionSummary>(
                    context: context,
                    builder: (_) => ConversionPreviewDialog(
                      sourceText: plainWithManyAmbiguous,
                      l10n: EnglishAppLocalizations(),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.text('No structural changes detected; applying unlocks ChordPro editing.'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('conversion_preview_mode_toggle')),
        findsOneWidget,
      );
      // Switch to Original preview tab
      await tester.tap(find.text('Original'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('conversion_preview_before')),
        findsOneWidget,
      );

      // Tap an ambiguous line jump chip on narrow phone -> switches to Original and scrolls cleanly.
      final jumpChip = find.byKey(
        const ValueKey<String>('conversion_jump_ambiguous_1'),
      );
      await tester.ensureVisible(jumpChip);
      await tester.pumpAndSettle();
      await tester.tap(jumpChip);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('conversion_preview_before')),
        findsOneWidget,
      );

      // Resize to short landscape 640x320 -> remains overflow-free
      await tester.binding.setSurfaceSize(const Size(640, 320));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.byKey(const ValueKey<String>('conversion_cancel_button')),
      );
      await tester.pumpAndSettle();
      expect(returned, isNull);
    },
  );

  testWidgets(
    'ConversionPreviewDialog truncates long category summaries (>5 items) and highlights diff spans',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const manySections = '''
[Intro]
G  D
[Verse 1]
G  C
Line 1
[Pre-Chorus]
Em  C
Line 2
[Chorus]
G  D
Line 3
[Bridge]
Am  F
Line 4
[Outro]
G  D
Line 5
''';
      await tester.pumpWidget(
        buildLocalizedMaterialApp(
          home: Scaffold(
            body: ConversionPreviewDialog(
              sourceText: manySections,
              l10n: EnglishAppLocalizations(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 6 sections -> displays first 5 plus "(+1)".
      expect(find.textContaining('(+1)'), findsOneWidget);
      // Converted preview uses SelectableText.rich with highlighted directive & chord spans.
      final richWidgets = tester.widgetList<SelectableText>(
        find.descendant(
          of: find.byKey(const ValueKey<String>('conversion_preview_after')),
          matching: find.byType(SelectableText),
        ),
      );
      expect(richWidgets.single.textSpan, isNotNull);
    },
  );
}
