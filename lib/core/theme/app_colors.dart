import 'package:flutter/material.dart';

/// Color tokens aligned with the approved Smart Spend AI Material 3 design system.
class AppColors {
  AppColors._();

  // Semantic financial status colors
  static const Color income = Color(0xFF15803D);
  static const Color onIncome = Color(0xFFFFFFFF);
  static const Color incomeContainer = Color(0xFFDCFCE7);
  static const Color onIncomeContainer = Color(0xFF14532D);

  static const Color expense = Color(0xFFB91C1C);
  static const Color onExpense = Color(0xFFFFFFFF);
  static const Color expenseContainer = Color(0xFFFEE2E2);
  static const Color onExpenseContainer = Color(0xFF7F1D1D);

  static const Color warning = Color(0xFFB45309);
  static const Color onWarning = Color(0xFFFFFFFF);
  static const Color warningContainer = Color(0xFFFEF3C7);
  static const Color onWarningContainer = Color(0xFF78350F);

  // Chart palette
  static const List<Color> chartPalette = [
    Color(0xFF0F766E),
    Color(0xFF2563EB),
    Color(0xFFD97706),
    Color(0xFF7C3AED),
    Color(0xFFDB2777),
    Color(0xFF475569),
  ];

  // Light ColorScheme
  static const ColorScheme lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF005C55),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFF0F766E),
    onPrimaryContainer: Color(0xFFA3FAEF),
    secondary: Color(0xFF466460),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFC5E6E1),
    onSecondaryContainer: Color(0xFF4A6864),
    tertiary: Color(0xFF7F4025),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFF9C573A),
    onTertiaryContainer: Color(0xFFFFE5DB),
    error: Color(0xFFBA1A1A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF93000A),
    surface: Color(0xFFF7FAF8),
    onSurface: Color(0xFF181C1C),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF1F4F3),
    surfaceContainer: Color(0xFFEBEFED),
    surfaceContainerHigh: Color(0xFFE5E9E7),
    surfaceContainerHighest: Color(0xFFE0E3E1),
    onSurfaceVariant: Color(0xFF3E4947),
    outline: Color(0xFF6E7977),
    outlineVariant: Color(0xFFBDC9C6),
    inverseSurface: Color(0xFF2D3130),
    onInverseSurface: Color(0xFFEEF1F0),
    inversePrimary: Color(0xFF80D5CB),
  );

  // Dark ColorScheme
  static const ColorScheme darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF80D5CB),
    onPrimary: Color(0xFF003733),
    primaryContainer: Color(0xFF0F766E),
    onPrimaryContainer: Color(0xFFA3FAEF),
    secondary: Color(0xFFACCDC8),
    onSecondary: Color(0xFF173532),
    secondaryContainer: Color(0xFF304E4B),
    onSecondaryContainer: Color(0xFF9EBFBA),
    tertiary: Color(0xFFFFB598),
    onTertiary: Color(0xFF552007),
    tertiaryContainer: Color(0xFF9C573A),
    onTertiaryContainer: Color(0xFFFFE5DB),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF101414),
    onSurface: Color(0xFFE0E3E1),
    surfaceContainerLowest: Color(0xFF0B0F0E),
    surfaceContainerLow: Color(0xFF181C1C),
    surfaceContainer: Color(0xFF1C2020),
    surfaceContainerHigh: Color(0xFF262B2A),
    surfaceContainerHighest: Color(0xFF313635),
    onSurfaceVariant: Color(0xFFBDC9C6),
    outline: Color(0xFF889391),
    outlineVariant: Color(0xFF3E4947),
    inverseSurface: Color(0xFFE0E3E1),
    onInverseSurface: Color(0xFF2D3130),
    inversePrimary: Color(0xFF006A63),
  );
}
