import 'package:flutter/material.dart';

import '../../models/cluedo_card.dart';

class AppColors {
  AppColors._();

  // Dark Noir Detective palette
  static const Color darkBg = Color(0xFF12141A);
  static const Color darkSurface = Color(0xFF1B1F2A);
  static const Color darkSurfaceElevated = Color(0xFF232836);
  static const Color darkBorder = Color(0xFF2E3446);
  static const Color gold = Color(0xFFE2B74B);
  static const Color scarlet = Color(0xFFD94654);
  static const Color emerald = Color(0xFF38B27A);
  static const Color steelBlue = Color(0xFF5D9CEC);

  // Light Parchment palette
  static const Color lightBg = Color(0xFFF6F1E7);
  static const Color lightSurface = Color(0xFFFFFDF8);
  static const Color lightSurfaceElevated = Color(0xFFEFE8DA);
  static const Color lightBorder = Color(0xFFDAD0BC);
  static const Color burgundy = Color(0xFF8C2332);
  static const Color forestGreen = Color(0xFF1F6E50);
  static const Color antiqueAmber = Color(0xFFB37E12);
}

class AppTheme {
  AppTheme._();

  static ThemeData darkTheme() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.gold,
      onPrimary: Color(0xFF181409),
      primaryContainer: Color(0xFF3A3015),
      onPrimaryContainer: Color(0xFFF7E29E),
      secondary: AppColors.emerald,
      onSecondary: Color(0xFF062115),
      secondaryContainer: Color(0xFF133828),
      onSecondaryContainer: Color(0xFF9DEBC6),
      tertiary: AppColors.steelBlue,
      onTertiary: Color(0xFF091D36),
      error: AppColors.scarlet,
      onError: Colors.white,
      errorContainer: Color(0xFF47161B),
      onErrorContainer: Color(0xFFFFB4BC),
      surface: AppColors.darkSurface,
      onSurface: Color(0xFFEDEFF4),
      onSurfaceVariant: Color(0xFFA0A7B8),
      outline: AppColors.darkBorder,
      outlineVariant: Color(0xFF262B3A),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.darkBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBg,
        foregroundColor: Color(0xFFEDEFF4),
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.darkBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.darkSurface,
        indicatorColor: AppColors.gold.withValues(alpha: 0.2),
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: AppColors.gold,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            );
          }
          return const TextStyle(
            color: Color(0xFFA0A7B8),
            fontWeight: FontWeight.w500,
            fontSize: 12,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: AppColors.gold);
          }
          return const IconThemeData(color: Color(0xFFA0A7B8));
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.darkBorder,
        thickness: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.gold, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.gold,
        foregroundColor: Color(0xFF181409),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }

  static ThemeData lightTheme() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.burgundy,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFF3DCE0),
      onPrimaryContainer: Color(0xFF4A0D16),
      secondary: AppColors.forestGreen,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFD5EDE2),
      onSecondaryContainer: Color(0xFF0A3A27),
      tertiary: AppColors.antiqueAmber,
      onTertiary: Colors.white,
      error: Color(0xFFB3261E),
      onError: Colors.white,
      errorContainer: Color(0xFFF9DEDC),
      onErrorContainer: Color(0xFF410E0B),
      surface: AppColors.lightSurface,
      onSurface: Color(0xFF211E19),
      onSurfaceVariant: Color(0xFF665E52),
      outline: AppColors.lightBorder,
      outlineVariant: Color(0xFFE5DCCB),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.lightBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightBg,
        foregroundColor: Color(0xFF211E19),
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.lightSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.lightBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.lightSurface,
        indicatorColor: AppColors.burgundy.withValues(alpha: 0.14),
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: AppColors.burgundy,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            );
          }
          return const TextStyle(
            color: Color(0xFF665E52),
            fontWeight: FontWeight.w500,
            fontSize: 12,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: AppColors.burgundy);
          }
          return const IconThemeData(color: Color(0xFF665E52));
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.lightBorder,
        thickness: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightSurfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.burgundy, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.burgundy,
        foregroundColor: Colors.white,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }

  static Color categoryColor(CardCategory category, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return switch (category) {
      CardCategory.suspect => dark ? AppColors.scarlet : AppColors.burgundy,
      CardCategory.weapon => dark ? AppColors.gold : AppColors.antiqueAmber,
      CardCategory.room => dark ? AppColors.emerald : AppColors.forestGreen,
    };
  }

  static IconData categoryIcon(CardCategory category) => switch (category) {
    CardCategory.suspect => Icons.person,
    CardCategory.weapon => Icons.construction,
    CardCategory.room => Icons.meeting_room,
  };

  static Color solvedColor(Brightness brightness) =>
      brightness == Brightness.dark ? AppColors.emerald : AppColors.forestGreen;

  static String formatPercent(
    double prob, {
    bool isProvenZero = true,
    bool isProvenOne = true,
  }) {
    if (prob <= 1e-9) return isProvenZero ? '0%' : '<1%';
    if (prob >= 1.0 - 1e-9) return isProvenOne ? '100%' : '>99%';
    final pct = prob * 100.0;
    if (pct >= 99.5 && !isProvenOne) return '>99%';
    if (pct >= 10) return '${pct.toStringAsFixed(0)}%';
    if (pct >= 1) return '${pct.toStringAsFixed(1)}%';
    return '<1%';
  }

  static String formatPercentPrecise(
    double prob, {
    bool isProvenZero = true,
    bool isProvenOne = true,
  }) {
    if (prob <= 1e-9) return isProvenZero ? '0%' : '<0.1%';
    if (prob >= 1.0 - 1e-9) return isProvenOne ? '100%' : '>99.9%';
    final pct = prob * 100.0;
    if (pct >= 99.95 && !isProvenOne) return '>99.9%';
    if (pct < 0.1) return '<0.1%';
    return '${pct.toStringAsFixed(1)}%';
  }
}
