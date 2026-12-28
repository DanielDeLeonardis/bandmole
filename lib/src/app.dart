import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/widgets/bandmole_splash_screen.dart';
import 'package:bandmole/src/features/preferences/domain/app_themes.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/app_themes_provider.dart';
import 'package:bandmole/src/navigation/app_router.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MyApp extends ConsumerWidget {
  const MyApp({
    super.key,
    this.showSplash = false,
    this.splashHoldDuration = const Duration(milliseconds: 4500),
    this.splashFadeDuration = const Duration(milliseconds: 500),
  });

  /// Shows the branded BandMole startup splash overlay when `true`.
  /// Enabled by [main] for interactive launches and defaults to `false` so
  /// widget and integration tests land directly on the initial route.
  final bool showSplash;
  final Duration splashHoldDuration;
  final Duration splashFadeDuration;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeAsync = ref.watch(appThemeProvider);
    final themeData = themeAsync.value ?? appThemeData[AppTheme.dark]!;

    final app = MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: themeData,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(appRouterProvider),
      builder: showSplash
          ? (context, child) => BandMoleSplashOverlay(
              holdDuration: splashHoldDuration,
              fadeDuration: splashFadeDuration,
              child: child ?? const SizedBox.shrink(),
            )
          : null,
    );

    // Screen-reader support is deferred to a later phase, and Flutter 3.47.1's
    // Windows accessibility bridge still fails ui::AXTree updates during
    // interactive desktop sessions (when Windows UI Automation attaches) as
    // dynamic widgets mutate. Excluding semantics at the root on Windows
    // prevents AXTree errors while keeping keyboard-only navigation and
    // pointer interactions intact.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      return ExcludeSemantics(child: app);
    }
    return app;
  }
}
