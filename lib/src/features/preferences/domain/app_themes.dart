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
const Color _stageAmberDark = Color(0xFFF59E0B);
const Color _stageAmberDarkContainer = Color(0xFF452A06);
const Color _stageAmberDarkOnContainer = Color(0xFFFDE68A);
const Color _stageAmberLight = Color(0xFFB45309);
const Color _stageAmberLightContainer = Color(0xFFFEF3C7);
const Color _stageAmberLightOnContainer = Color(0xFF78350F);

ThemeData _buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final baseScheme = ColorScheme.fromSeed(
    seedColor: _bandMoleSeedColor,
    brightness: brightness,
  );
  final scaffoldBg = isDark ? const Color(0xFF111418) : const Color(0xFFF7F9FC);
  final cardBg = isDark ? const Color(0xFF1A1F26) : const Color(0xFFFFFFFF);
  final scheme = isDark
      ? baseScheme.copyWith(
          surface: scaffoldBg,
          surfaceContainerLowest: const Color(0xFF0C0F13),
          surfaceContainerLow: const Color(0xFF161B22),
          surfaceContainer: cardBg,
          surfaceContainerHigh: const Color(0xFF222933),
          surfaceContainerHighest: const Color(0xFF2B3340),
          tertiary: _stageAmberDark,
          onTertiary: const Color(0xFF261700),
          tertiaryContainer: _stageAmberDarkContainer,
          onTertiaryContainer: _stageAmberDarkOnContainer,
        )
      : baseScheme.copyWith(
          surface: scaffoldBg,
          surfaceContainerLowest: const Color(0xFFFFFFFF),
          surfaceContainerLow: const Color(0xFFF3F6FA),
          surfaceContainer: cardBg,
          surfaceContainerHigh: const Color(0xFFEAEFF6),
          surfaceContainerHighest: const Color(0xFFE2E8F0),
          tertiary: _stageAmberLight,
          onTertiary: const Color(0xFFFFFFFF),
          tertiaryContainer: _stageAmberLightContainer,
          onTertiaryContainer: _stageAmberLightOnContainer,
        );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(10),
  );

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
    dialogTheme: DialogThemeData(
      backgroundColor: cardBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.75)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      elevation: 4,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: buttonShape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: buttonShape),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: buttonShape),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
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
