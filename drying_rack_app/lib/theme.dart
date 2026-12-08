import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const ink = Color(0xFF1F2D3A);
  static const inkSoft = Color(0xFF5B6976);
  static const paper = Color(0xFFF2F5F8);
  static const card = Color(0xFFFFFFFF);
  static const border = Color(0xFFE1E7EC);

  // light versions are for icon backgrounds
  static const peg = Color(0xFF127C86);
  static const pegSoft = Color(0xFFE2F1F2);
  static const sun = Color(0xFFF4B23E);
  static const sunDark = Color(0xFF8A5608);
  static const sunSoft = Color(0xFFFFF3D9);
  static const fresh = Color(0xFF2E9E6B);
  static const freshDark = Color(0xFF1D6E4A);
  static const freshSoft = Color(0xFFE4F4EC);
  static const alert = Color(0xFFB3261E);
  static const alertSoft = Color(0xFFFBEAEA);
  static const water = Color(0xFF2F6FA8);
  static const waterSoft = Color(0xFFE4EEF8);
}

ThemeData buildAppTheme() {
  final colors = ColorScheme.fromSeed(
    seedColor: AppColors.peg,
    surface: AppColors.paper,
  );
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );

  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: AppColors.paper,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: AppColors.card,
      indicatorColor: AppColors.pegSoft,
      elevation: 0,
      height: 68,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: rounded,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: rounded,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, space: 1),
  );
}
