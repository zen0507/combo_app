import 'package:flutter/material.dart';

/// Consistent spacing scale across the entire application (4, 8, 12, 16, 24, 32).
class AppSpacing {
  AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
}

/// Consistent medium corner radius hierarchy.
class AppRadius {
  AppRadius._();

  static const double small = 8.0;
  static const double input = 12.0;
  static const double button = 12.0;
  static const double card = 16.0;
  static const double dialog = 20.0;
  static const double sheet = 20.0;
}

/// Subtle, cohesive category colors shared cleanly across Light & Dark themes.
class AppCategoryColors {
  AppCategoryColors._();

  static const Color food = Color(0xFFB98565);
  static const Color transport = Color(0xFF71889B);
  static const Color education = Color(0xFF8D80A7);
  static const Color health = Color(0xFF779B85);
  static const Color shopping = Color(0xFFB58C72);
  static const Color housing = Color(0xFF9B8A70);
  static const Color entertainment = Color(0xFF9B83A3);
  static const Color savings = Color(0xFF6F967D);
  static const Color personalCare = Color(0xFFB18B94);
  static const Color others = Color(0xFF858A83);

  /// Resolves the canonical subtle category color from category name, falling back
  /// cleanly for custom categories.
  static Color forName(String name, {int? storedColorValue}) {
    final lower = name.trim().toLowerCase();
    if (lower.contains('food') || lower.contains('grocer') || lower.contains('dining')) {
      return food;
    }
    if (lower.contains('transport') || lower.contains('travel') || lower.contains('fuel')) {
      return transport;
    }
    if (lower.contains('educat') || lower.contains('study') || lower.contains('tuition')) {
      return education;
    }
    if (lower.contains('health') || lower.contains('medic') || lower.contains('gym')) {
      return health;
    }
    if (lower.contains('shop')) {
      return shopping;
    }
    if (lower.contains('hous') || lower.contains('bill') || lower.contains('rent') || lower.contains('util')) {
      return housing;
    }
    if (lower.contains('entertain') || lower.contains('movie') || lower.contains('game')) {
      return entertainment;
    }
    if (lower.contains('sav') || lower.contains('invest') || lower.contains('fixed') || lower.contains('salary') || lower.contains('income')) {
      return savings;
    }
    if (lower.contains('personal') || lower.contains('care')) {
      return personalCare;
    }
    if (lower.contains('other')) {
      return others;
    }
    // Remap legacy vivid teal/blue default values onto neutral Charcoal+Champagne slate
    if (storedColorValue != null &&
        storedColorValue != 0xFF1D5D9B &&
        storedColorValue != 0xFF1B5E58 &&
        storedColorValue != 0xFF1E6042 &&
        storedColorValue != 0xFF1D7A4C &&
        storedColorValue != 0xFF64706F) {
      return Color(storedColorValue);
    }
    return others;
  }

  /// Legible icon tile tint preserving category identity in both themes.
  static Color iconBadgeBackground(Color categoryColor, Brightness brightness) {
    return categoryColor.withValues(
      alpha: brightness == Brightness.dark ? 0.22 : 0.14,
    );
  }
}

/// Complete Charcoal + Champagne design token extension attached to [ThemeData].
@immutable
class AppDesignTokens extends ThemeExtension<AppDesignTokens> {
  const AppDesignTokens({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceSecondary,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.accent,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.selected,
    required this.disabled,
    required this.income,
    required this.expense,
    required this.warning,
    required this.information,
  });

  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surfaceSecondary;
  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color accent;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final Color selected;
  final Color disabled;
  final Color income;
  final Color expense;
  final Color warning;
  final Color information;

  bool get isDark => brightness == Brightness.dark;

  Color get onAccent => isDark ? const Color(0xFF202522) : const Color(0xFF303633);

  static const AppDesignTokens light = AppDesignTokens(
    brightness: Brightness.light,
    background: Color(0xFFF3F0E8),
    surface: Color(0xFFFFFFFF),
    surfaceSecondary: Color(0xFFE9E3D7),
    primary: Color(0xFF303633),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF626D65),
    accent: Color(0xFFC6A46A),
    textPrimary: Color(0xFF303633),
    textSecondary: Color(0xFF737A74),
    border: Color(0xFFE3DFD5),
    selected: Color(0xFFEDE4D2),
    disabled: Color(0xFFC9C8C0),
    income: Color(0xFF32815E),
    expense: Color(0xFFB45F58),
    warning: Color(0xFFA97932),
    information: Color(0xFF617C91),
  );

  static const AppDesignTokens dark = AppDesignTokens(
    brightness: Brightness.dark,
    background: Color(0xFF202522),
    surface: Color(0xFF2C332F),
    surfaceSecondary: Color(0xFF363E39),
    primary: Color(0xFFC6A46A),
    onPrimary: Color(0xFF202522),
    secondary: Color(0xFFA8ADA6),
    accent: Color(0xFFC6A46A),
    textPrimary: Color(0xFFF3F0E8),
    textSecondary: Color(0xFFA8ADA6),
    border: Color(0xFF414941),
    selected: Color(0xFF514735),
    disabled: Color(0xFF626960),
    income: Color(0xFF72B58F),
    expense: Color(0xFFDF8980),
    warning: Color(0xFFE0B66F),
    information: Color(0xFF91B2CC),
  );

  @override
  AppDesignTokens copyWith({
    Brightness? brightness,
    Color? background,
    Color? surface,
    Color? surfaceSecondary,
    Color? primary,
    Color? onPrimary,
    Color? secondary,
    Color? accent,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
    Color? selected,
    Color? disabled,
    Color? income,
    Color? expense,
    Color? warning,
    Color? information,
  }) {
    return AppDesignTokens(
      brightness: brightness ?? this.brightness,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceSecondary: surfaceSecondary ?? this.surfaceSecondary,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      secondary: secondary ?? this.secondary,
      accent: accent ?? this.accent,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
      selected: selected ?? this.selected,
      disabled: disabled ?? this.disabled,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      warning: warning ?? this.warning,
      information: information ?? this.information,
    );
  }

  @override
  AppDesignTokens lerp(covariant ThemeExtension<AppDesignTokens>? other, double t) {
    if (other is! AppDesignTokens) return this;
    return AppDesignTokens(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSecondary: Color.lerp(surfaceSecondary, other.surfaceSecondary, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      border: Color.lerp(border, other.border, t)!,
      selected: Color.lerp(selected, other.selected, t)!,
      disabled: Color.lerp(disabled, other.disabled, t)!,
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      information: Color.lerp(information, other.information, t)!,
    );
  }
}

/// Shorthand extension to access [AppDesignTokens] cleanly from any widget context.
extension BuildContextDesignTokens on BuildContext {
  AppDesignTokens get tokens {
    final ext = Theme.of(this).extension<AppDesignTokens>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.dark
        ? AppDesignTokens.dark
        : AppDesignTokens.light;
  }
}

/// Module-specific palette adapter preserving existing widget contracts while
/// unifying Home, Vault, Money, and Tasks under the Charcoal + Champagne system.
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

/// Centralized Charcoal + Champagne theme factory for Light and Dark modes.
class AppTheme {
  AppTheme._();

  static const String preferredFontFamily = 'Inter';

  static AppDesignTokens tokensFor(Brightness brightness) =>
      brightness == Brightness.dark
          ? AppDesignTokens.dark
          : AppDesignTokens.light;

  static ModulePalette _unifiedPalette(
    Brightness brightness, {
    Color? subtleContainer,
    Color? subtleOnContainer,
  }) {
    final t = tokensFor(brightness);
    return ModulePalette(
      primary: t.primary,
      onPrimary: t.onPrimary,
      primaryContainer: t.accent,
      container: subtleContainer ?? t.selected,
      onContainer: subtleOnContainer ?? t.textPrimary,
      surface: t.background,
      surfaceLow: t.surfaceSecondary,
      outlineVariant: t.border,
    );
  }

  static ModulePalette homePalette(Brightness brightness) =>
      _unifiedPalette(brightness);

  static ModulePalette vaultPalette(Brightness brightness) =>
      _unifiedPalette(brightness);

  static ModulePalette moneyPalette(Brightness brightness) =>
      _unifiedPalette(brightness);

  static ModulePalette tasksPalette(Brightness brightness) =>
      _unifiedPalette(brightness);

  static ThemeData get lightTheme => _buildTheme(AppDesignTokens.light);

  static ThemeData get darkTheme => _buildTheme(AppDesignTokens.dark);

  static ThemeData _buildTheme(AppDesignTokens tokens) {
    final isDark = tokens.isDark;
    final colorScheme = ColorScheme(
      brightness: tokens.brightness,
      primary: tokens.primary,
      onPrimary: tokens.onPrimary,
      primaryContainer: tokens.selected,
      onPrimaryContainer: tokens.textPrimary,
      secondary: tokens.secondary,
      onSecondary: isDark ? tokens.background : tokens.surface,
      secondaryContainer: tokens.selected,
      onSecondaryContainer: tokens.textPrimary,
      tertiary: tokens.accent,
      onTertiary: tokens.onAccent,
      tertiaryContainer: tokens.surfaceSecondary,
      onTertiaryContainer: tokens.textPrimary,
      error: tokens.expense,
      onError: isDark ? tokens.background : tokens.surface,
      errorContainer: tokens.expense.withValues(alpha: isDark ? 0.22 : 0.14),
      onErrorContainer: tokens.expense,
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      surfaceContainerLowest: tokens.surface,
      surfaceContainerLow: tokens.background,
      surfaceContainer: tokens.surface,
      surfaceContainerHigh: tokens.surfaceSecondary,
      surfaceContainerHighest: tokens.surfaceSecondary,
      onSurfaceVariant: tokens.textSecondary,
      outline: tokens.border,
      outlineVariant: tokens.border,
      inverseSurface: tokens.textPrimary,
      onInverseSurface: tokens.background,
      inversePrimary: tokens.accent,
    );

    final baseTextTheme =
        (isDark ? Typography.material2021().white : Typography.material2021().black)
            .apply(
      fontFamily: preferredFontFamily,
      fontFamilyFallback: const ['Roboto', 'sans-serif'],
      bodyColor: tokens.textPrimary,
      displayColor: tokens.textPrimary,
    );

    final textTheme = baseTextTheme.copyWith(
      headlineMedium: baseTextTheme.headlineMedium?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: tokens.textPrimary,
        letterSpacing: -0.4,
      ),
      headlineSmall: baseTextTheme.headlineSmall?.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: tokens.textPrimary,
        letterSpacing: -0.3,
      ),
      titleLarge: baseTextTheme.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: tokens.textPrimary,
      ),
      titleMedium: baseTextTheme.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: tokens.textPrimary,
      ),
      titleSmall: baseTextTheme.titleSmall?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: tokens.textPrimary,
      ),
      bodyLarge: baseTextTheme.bodyLarge?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: tokens.textPrimary,
      ),
      bodyMedium: baseTextTheme.bodyMedium?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: tokens.textPrimary,
      ),
      bodySmall: baseTextTheme.bodySmall?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: tokens.textSecondary,
      ),
      labelLarge: baseTextTheme.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: tokens.textPrimary,
      ),
      labelMedium: baseTextTheme.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: tokens.textSecondary,
      ),
      labelSmall: baseTextTheme.labelSmall?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: tokens.textSecondary,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: preferredFontFamily,
      fontFamilyFallback: const ['Roboto', 'sans-serif'],
      colorScheme: colorScheme,
      textTheme: textTheme,
      extensions: [tokens],
      scaffoldBackgroundColor: tokens.background,
      canvasColor: tokens.surface,
      dividerColor: tokens.border,
      dividerTheme: DividerThemeData(
        color: tokens.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: tokens.surface,
        foregroundColor: tokens.textPrimary,
        iconTheme: IconThemeData(color: tokens.textPrimary, size: 22),
        titleTextStyle: TextStyle(
          fontFamily: preferredFontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: tokens.border),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: tokens.secondary,
        textColor: tokens.textPrimary,
        subtitleTextStyle: TextStyle(
          fontSize: 12.5,
          color: tokens.textSecondary,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.primary,
          foregroundColor: tokens.onPrimary,
          disabledBackgroundColor: tokens.disabled,
          disabledForegroundColor: tokens.textSecondary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.textPrimary,
          disabledForegroundColor: tokens.disabled,
          side: BorderSide(color: tokens.border),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? tokens.accent : tokens.primary,
          disabledForegroundColor: tokens.disabled,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.small),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surface,
        labelStyle: TextStyle(color: tokens.textSecondary, fontSize: 13.5),
        hintStyle: TextStyle(color: tokens.textSecondary, fontSize: 14),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: tokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: tokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: tokens.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: tokens.expense),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: tokens.expense, width: 1.5),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(tokens.onPrimary),
        side: BorderSide(color: tokens.secondary, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.accent;
          return tokens.secondary;
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.onPrimary;
          return tokens.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.primary;
          return tokens.surfaceSecondary;
        }),
        trackOutlineColor: WidgetStatePropertyAll(tokens.border),
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: tokens.accent,
        labelColor: tokens.textPrimary,
        unselectedLabelColor: tokens.textSecondary,
        dividerColor: tokens.border,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: tokens.primary,
        foregroundColor: tokens.onPrimary,
        elevation: 1,
        highlightElevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.surface,
        indicatorColor: tokens.selected,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 68,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.surfaceSecondary,
        selectedColor: tokens.selected,
        disabledColor: tokens.disabled,
        side: BorderSide(color: tokens.border),
        labelStyle: TextStyle(color: tokens.textPrimary, fontSize: 12.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: tokens.border),
        ),
        textStyle: TextStyle(color: tokens.textPrimary, fontSize: 14),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(tokens.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
              side: BorderSide(color: tokens.border),
            ),
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
          side: BorderSide(color: tokens.border),
        ),
        titleTextStyle: TextStyle(
          fontFamily: preferredFontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontFamily: preferredFontFamily,
          fontSize: 14,
          color: tokens.textSecondary,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? tokens.surfaceSecondary : tokens.primary,
        contentTextStyle: TextStyle(
          color: isDark ? tokens.textPrimary : tokens.surface,
          fontSize: 13.5,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
      ),
    );
  }
}
