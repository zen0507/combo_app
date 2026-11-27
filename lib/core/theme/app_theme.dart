import 'package:flutter/material.dart';

/// Module-specific palette used across Home, Vault, Money, and Tasks screens.
class ModulePalette {
  const ModulePalette({
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.container,
    required this.onContainer,
    required this.surface,
    required this.surfaceLow,
    required this.outlineVariant,
  });

  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color container;
  final Color onContainer;
  final Color surface;
  final Color surfaceLow;
  final Color outlineVariant;
}

/// Design system colors and themes matching the Combo App visual specification.
class AppTheme {
  AppTheme._();

  // Semantic colors
  static const Color success = Color(0xFF1B6E4A);
  static const Color onSuccess = Color(0xFFFFFFFF);
  static const Color successContainer = Color(0xFFD3EFE0);
  static const Color onSuccessContainer = Color(0xFF0B462D);

  static const Color warning = Color(0xFF945600);
  static const Color onWarning = Color(0xFFFFFFFF);
  static const Color warningContainer = Color(0xFFF9E4A6);
  static const Color onWarningContainer = Color(0xFF5A3300);

  // Light neutrals (Warm Paper Cream)
  static const Color lightPrimary = Color(0xFF1E4B7A);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = Color(0xFF2F669E);
  static const Color lightSecondary = Color(0xFF5B6550);
  static const Color lightSecondaryContainer = Color(0xFFDDE7D0);
  static const Color lightOnSecondaryContainer = Color(0xFF343D2B);
  static const Color lightSurface = Color(0xFFFBF9F2);
  static const Color lightSurfaceLowest = Color(0xFFFFFFFF);
  static const Color lightSurfaceLow = Color(0xFFF4EFE0);
  static const Color lightSurfaceContainer = Color(0xFFEDE7D5);
  static const Color lightSurfaceHigh = Color(0xFFE6DFCB);
  static const Color lightSurfaceVariant = Color(0xFFE8E2D0);
  static const Color lightOnSurface = Color(0xFF23211C);
  static const Color lightOnSurfaceVariant = Color(0xFF49463E);
  static const Color lightOutline = Color(0xFF7A766B);
  static const Color lightOutlineVariant = Color(0xFFDDD6C1);
  static const Color lightError = Color(0xFFBA1A1A);
  static const Color lightErrorContainer = Color(0xFFFFDAD6);
  static const Color lightOnErrorContainer = Color(0xFF93000A);

  // Dark neutrals
  static const Color darkPrimary = Color(0xFFBAC3FF);
  static const Color darkOnPrimary = Color(0xFF00208E);
  static const Color darkPrimaryContainer = Color(0xFF2D4DE0);
  static const Color darkSurface = Color(0xFF12131B);
  static const Color darkSurfaceLowest = Color(0xFF0C0E16);
  static const Color darkSurfaceLow = Color(0xFF1A1B24);
  static const Color darkSurfaceContainer = Color(0xFF1E1F28);
  static const Color darkSurfaceHigh = Color(0xFF282932);
  static const Color darkOnSurface = Color(0xFFE2E1ED);
  static const Color darkOnSurfaceVariant = Color(0xFFC4C5D8);
  static const Color darkOutline = Color(0xFF8E8FA1);
  static const Color darkOutlineVariant = Color(0xFF444655);
  static const Color darkError = Color(0xFFFFB4AB);
  static const Color darkErrorContainer = Color(0xFF93000A);
  static const Color darkOnErrorContainer = Color(0xFFFFDAD6);

  // Module accent aliases (used in badges & charts)
  static const Color vaultAccent = Color(0xFF9A5B00);
  static const Color financeIncome = Color(0xFF1E6042);
  static const Color financeExpense = Color(0xFFBA1A1A);
  static const Color taskAccent = Color(0xFFA83328);

  static ModulePalette homePalette(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const ModulePalette(
        primary: darkPrimary,
        onPrimary: darkOnPrimary,
        primaryContainer: darkPrimaryContainer,
        container: Color(0xFF394481),
        onContainer: Color(0xFFD1D6FF),
        surface: darkSurface,
        surfaceLow: darkSurfaceLow,
        outlineVariant: darkOutlineVariant,
      );
    }
    return const ModulePalette(
      primary: lightPrimary,
      onPrimary: lightOnPrimary,
      primaryContainer: lightPrimaryContainer,
      container: lightSecondaryContainer,
      onContainer: lightOnSecondaryContainer,
      surface: lightSurface,
      surfaceLow: lightSurfaceLow,
      outlineVariant: lightOutlineVariant,
    );
  }

  static ModulePalette vaultPalette(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const ModulePalette(
        primary: Color(0xFFFFB951),
        onPrimary: Color(0xFF452800),
        primaryContainer: Color(0xFFB8720A),
        container: Color(0xFF5A3700),
        onContainer: Color(0xFFF9E4A6),
        surface: Color(0xFF16130E),
        surfaceLow: Color(0xFF211C13),
        outlineVariant: Color(0xFF4D422E),
      );
    }
    return const ModulePalette(
      primary: Color(0xFF9A5B00),
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFB8720A),
      container: Color(0xFFF9E4A6),
      onContainer: Color(0xFF4D2C00),
      surface: Color(0xFFFFFBF0),
      surfaceLow: Color(0xFFF7EED6),
      outlineVariant: Color(0xFFE4D5B0),
    );
  }

  static ModulePalette moneyPalette(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const ModulePalette(
        primary: Color(0xFF7FD9AD),
        onPrimary: Color(0xFF003823),
        primaryContainer: Color(0xFF2A7B56),
        container: Color(0xFF0E4D33),
        onContainer: Color(0xFFD3EFE0),
        surface: Color(0xFF0F1613),
        surfaceLow: Color(0xFF17221D),
        outlineVariant: Color(0xFF2F473B),
      );
    }
    return const ModulePalette(
      primary: Color(0xFF1E6042),
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFF2A7B56),
      container: Color(0xFFD3EFE0),
      onContainer: Color(0xFF0C3D26),
      surface: Color(0xFFF6FBF7),
      surfaceLow: Color(0xFFE8F5ED),
      outlineVariant: Color(0xFFC2DFCE),
    );
  }

  static ModulePalette tasksPalette(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const ModulePalette(
        primary: Color(0xFFFFB4AB),
        onPrimary: Color(0xFF690005),
        primaryContainer: Color(0xFFC6463A),
        container: Color(0xFF6B1E18),
        onContainer: Color(0xFFFBDAD6),
        surface: Color(0xFF181111),
        surfaceLow: Color(0xFF241918),
        outlineVariant: Color(0xFF4D3431),
      );
    }
    return const ModulePalette(
      primary: Color(0xFFA83328),
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFC6463A),
      container: Color(0xFFFBDAD6),
      onContainer: Color(0xFF611710),
      surface: Color(0xFFFFF8F6),
      surfaceLow: Color(0xFFFAECE9),
      outlineVariant: Color(0xFFE7C8C3),
    );
  }

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: lightPrimary,
      onPrimary: lightOnPrimary,
      primaryContainer: lightPrimaryContainer,
      onPrimaryContainer: Color(0xFFDCEBFA),
      secondary: lightSecondary,
      onSecondary: Color(0xFFFFFFFF),
      secondaryContainer: lightSecondaryContainer,
      onSecondaryContainer: lightOnSecondaryContainer,
      tertiary: Color(0xFF9A5B00),
      onTertiary: Color(0xFFFFFFFF),
      tertiaryContainer: Color(0xFFF9E4A6),
      onTertiaryContainer: Color(0xFF4D2C00),
      error: lightError,
      onError: Color(0xFFFFFFFF),
      errorContainer: lightErrorContainer,
      onErrorContainer: lightOnErrorContainer,
      surface: lightSurface,
      onSurface: lightOnSurface,
      surfaceContainerLowest: lightSurfaceLowest,
      surfaceContainerLow: lightSurfaceLow,
      surfaceContainer: lightSurfaceContainer,
      surfaceContainerHigh: lightSurfaceHigh,
      surfaceContainerHighest: Color(0xFFDFD7C1),
      onSurfaceVariant: lightOnSurfaceVariant,
      outline: lightOutline,
      outlineVariant: lightOutlineVariant,
      inverseSurface: Color(0xFF34312A),
      onInverseSurface: Color(0xFFF5F1E3),
      inversePrimary: Color(0xFFA9CBEF),
    );
    return _buildTheme(colorScheme, Brightness.light);
  }

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: darkPrimary,
      onPrimary: darkOnPrimary,
      primaryContainer: darkPrimaryContainer,
      onPrimaryContainer: Color(0xFFD1D6FF),
      secondary: darkPrimary,
      onSecondary: Color(0xFF1F2B67),
      secondaryContainer: Color(0xFF394481),
      onSecondaryContainer: Color(0xFFA9B4F9),
      tertiary: Color(0xFFFFB5A0),
      onTertiary: Color(0xFF601500),
      tertiaryContainer: Color(0xFFA73918),
      onTertiaryContainer: Color(0xFFFFCDC0),
      error: darkError,
      onError: Color(0xFF690005),
      errorContainer: darkErrorContainer,
      onErrorContainer: darkOnErrorContainer,
      surface: darkSurface,
      onSurface: darkOnSurface,
      surfaceContainerLowest: darkSurfaceLowest,
      surfaceContainerLow: darkSurfaceLow,
      surfaceContainer: darkSurfaceContainer,
      surfaceContainerHigh: darkSurfaceHigh,
      surfaceContainerHighest: Color(0xFF33343D),
      onSurfaceVariant: darkOnSurfaceVariant,
      outline: darkOutline,
      outlineVariant: darkOutlineVariant,
      inverseSurface: darkOnSurface,
      onInverseSurface: Color(0xFF2F3039),
      inversePrimary: darkPrimaryContainer,
    );
    return _buildTheme(colorScheme, Brightness.dark);
  }

  static ThemeData _buildTheme(ColorScheme colorScheme, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final cardBackground =
        isDark ? darkSurfaceContainer : lightSurfaceLowest;
    final inputFill = isDark ? darkSurfaceLow : lightSurfaceLow;

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
          letterSpacing: 0,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBackground,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: colorScheme.outlineVariant,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBackground,
        indicatorColor: colorScheme.secondaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 68,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
    );
  }
}
