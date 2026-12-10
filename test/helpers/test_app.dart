import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Builds a [MaterialApp] wired with BandMole's generated [AppLocalizations]
/// delegates so widget tests exercise production `AppLocalizationsEn` rather
/// than silently falling back to `EnglishAppLocalizations`.
Widget buildLocalizedMaterialApp({
  required Widget home,
  ThemeData? theme,
  Locale locale = const Locale('en'),
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme,
    home: home,
  );
}

/// Builds a [MaterialApp.router] wired with BandMole's generated
/// [AppLocalizations] delegates.
Widget buildLocalizedRouterApp({
  required RouterConfig<Object> routerConfig,
  ThemeData? theme,
  Locale locale = const Locale('en'),
}) {
  return MaterialApp.router(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme,
    routerConfig: routerConfig,
  );
}

/// Convenience wrapper combining [ProviderScope] and [buildLocalizedMaterialApp].
Widget buildTestApp({
  required Widget home,
  List<Override> overrides = const <Override>[],
  ThemeData? theme,
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: overrides,
    child: buildLocalizedMaterialApp(home: home, theme: theme, locale: locale),
  );
}
