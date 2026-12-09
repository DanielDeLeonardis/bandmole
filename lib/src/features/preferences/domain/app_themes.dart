import 'package:flutter/material.dart';

enum AppTheme {
  light,
  dark;

  /// Parses persisted theme keys, transparently mapping legacy 4-theme values
  /// (`blueLight`/`greenLight` -> `light`, `blueDark`/`greenDark` -> `dark`).
  static AppTheme fromStorageValue(String? raw) {
    switch (raw) {
      case 'light':
      case 'blueLight':
      case 'greenLight':
        return AppTheme.light;
      case 'dark':
      case 'blueDark':
      case 'greenDark':
      default:
        return AppTheme.dark;
    }
  }
}

const Color _bandMoleSeedColor = Color(0xFF2563EB);

ThemeData _buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: _bandMoleSeedColor,
    brightness: brightness,
  );
  final scaffoldBg = isDark ? const Color(0xFF111418) : const Color(0xFFF7F9FC);
  final cardBg = isDark ? const Color(0xFF1A1F26) : const Color(0xFFFFFFFF);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    primaryColor: scheme.primary,
    scaffoldBackgroundColor: scaffoldBg,
    appBarTheme: AppBarTheme(
      backgroundColor: cardBg,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        color: scheme.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: cardBg,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: scheme.primary,
      unselectedLabelColor: scheme.onSurfaceVariant,
      indicatorColor: scheme.primary,
      dividerColor: scheme.outlineVariant.withValues(alpha: 0.6),
    ),
  );
}

final Map<AppTheme, ThemeData> appThemeData = <AppTheme, ThemeData>{
  AppTheme.light: _buildTheme(Brightness.light),
  AppTheme.dark: _buildTheme(Brightness.dark),
};
