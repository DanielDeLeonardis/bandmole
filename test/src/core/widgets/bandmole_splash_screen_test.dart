import 'dart:io';

import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/app.dart';
import 'package:bandmole/src/core/widgets/bandmole_splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('BandMole branding assets', () {
    test('required icon and splash assets exist on disk', () {
      expect(File(bandMoleIconAsset).existsSync(), isTrue);
      expect(File(bandMoleSplashAsset).existsSync(), isTrue);
      expect(
        File('windows/runner/resources/app_icon.ico').existsSync(),
        isTrue,
      );
      expect(
        File('android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml')
            .existsSync(),
        isTrue,
      );
      expect(File('web/favicon.png').existsSync(), isTrue);
      expect(File('web/icons/splash-hero.png').existsSync(), isTrue);
      expect(File('linux/runner/resources/bandmole.png').existsSync(), isTrue);
    });
  });

  group('BandMoleBrandBadge', () {
    testWidgets('renders mascot image badge with rounded clipping', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: BandMoleBrandBadge(size: 32))),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey<String>('bandmole_brand_badge_image')),
        findsOneWidget,
      );
      final image = tester.widget<Image>(
        find.byKey(const ValueKey<String>('bandmole_brand_badge_image')),
      );
      expect(image.width, 32);
      expect(image.height, 32);
    });

    testWidgets('errorBuilder falls back to music note icon gracefully', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: BandMoleBrandBadge(size: 28))),
        ),
      );
      await tester.pump();

      final image = tester.widget<Image>(
        find.byKey(const ValueKey<String>('bandmole_brand_badge_image')),
      );
      final context = tester.element(
        find.byKey(const ValueKey<String>('bandmole_brand_badge_image')),
      );
      final fallback = image.errorBuilder!(
        context,
        Exception('missing'),
        null,
      );
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: fallback)));
      expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);
    });
  });

  group('BandMoleSplashOverlay & BandMoleSplashScreen', () {
    testWidgets('shows splash overlay and auto-dismisses after hold + fade', (
      tester,
    ) async {
      var dismissed = false;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BandMoleSplashOverlay(
            holdDuration: const Duration(milliseconds: 300),
            fadeDuration: const Duration(milliseconds: 120),
            onDismissed: () => dismissed = true,
            child: const Scaffold(body: Text('Main App Ready')),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_artwork')),
        findsOneWidget,
      );
      expect(find.text('BandMole'), findsOneWidget);
      expect(find.text('Song Library · Setlists · Theory Studio'), findsOneWidget);
      expect(find.text('Tap or press any key to continue'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 310));
      await tester.pumpAndSettle();

      expect(dismissed, isTrue);
      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
        findsNothing,
      );
      expect(find.text('Main App Ready'), findsOneWidget);
    });

    testWidgets('uses comfortable 4.5s default hold duration after first frame', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: BandMoleSplashOverlay(
            child: Scaffold(body: Text('Main App Ready')),
          ),
        ),
      );
      await tester.pump();

      // Still visible well after 3.5 seconds so users can enjoy the artwork.
      await tester.pump(const Duration(milliseconds: 3500));
      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
        findsOneWidget,
      );

      // Dismisses after the full 4.5s hold + 500ms fade.
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
        findsNothing,
      );
    });

    testWidgets('dismisses immediately when tapped', (tester) async {
      var dismissed = false;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BandMoleSplashOverlay(
            holdDuration: const Duration(seconds: 10),
            fadeDuration: const Duration(milliseconds: 80),
            onDismissed: () => dismissed = true,
            child: const Scaffold(body: Text('Underlying Content')),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
      );
      await tester.pumpAndSettle();

      expect(dismissed, isTrue);
      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
        findsNothing,
      );
    });

    testWidgets('dismisses when a keyboard key is pressed', (tester) async {
      var dismissed = false;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BandMoleSplashOverlay(
            holdDuration: const Duration(seconds: 10),
            fadeDuration: Duration.zero,
            onDismissed: () => dismissed = true,
            child: const Scaffold(body: Text('Underlying Content')),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(dismissed, isTrue);
      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
        findsNothing,
      );
    });

    testWidgets('skips overlay completely when enabled is false', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: BandMoleSplashOverlay(
            enabled: false,
            child: Scaffold(body: Text('Direct Home')),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
        findsNothing,
      );
      expect(find.text('Direct Home'), findsOneWidget);
    });

    testWidgets('respects disableAnimations and renders cleanly in landscape', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(640, 360),
            disableAnimations: true,
            textScaler: TextScaler.linear(2.0),
          ),
          child: const MaterialApp(
            home: BandMoleSplashOverlay(
              holdDuration: Duration(milliseconds: 100),
              child: Scaffold(body: Text('Done')),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
        findsNothing,
      );
    });

    testWidgets('splash artwork errorBuilder falls back cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: BandMoleSplashScreen()),
      );
      await tester.pump();

      final image = tester.widget<Image>(
        find.byKey(const ValueKey<String>('bandmole_splash_artwork')),
      );
      final context = tester.element(
        find.byKey(const ValueKey<String>('bandmole_splash_artwork')),
      );
      final fallback = image.errorBuilder!(context, Exception('err'), null);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: fallback)));
      expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);
    });

    testWidgets('MyApp(showSplash: true) shows splash then reveals MainView', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MyApp(
            showSplash: true,
            splashHoldDuration: Duration(milliseconds: 120),
            splashFadeDuration: Duration(milliseconds: 60),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
        findsOneWidget,
      );

      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('bandmole_splash_screen')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('bandmole_brand_badge_image')),
        findsOneWidget,
      );
    });
  });
}
