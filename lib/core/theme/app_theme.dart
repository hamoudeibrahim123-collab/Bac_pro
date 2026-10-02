import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppTheme {
  static const double radiusSmall = 12;
  static const double radiusMedium = 16;
  static const double radiusLarge = 22;
  static const double spaceSmall = 8;
  static const double spaceMedium = 16;
  static const double spaceLarge = 24;

  // BAC PRO visual language: deep academic navy, calm teal actions, warm gold emphasis.
  static const Color navy = Color(0xFF0B2747);
  static const Color navyDeep = Color(0xFF071B33);
  static const Color teal = Color(0xFF16B3A3);
  static const Color gold = Color(0xFFF6C85F);
  static const Color sky = Color(0xFF2F80ED);
  static const Color backgroundLight = Color(0xFFF4F7FB);
  static const Color backgroundDark = Color(0xFF071B33);

  AppTheme._();

  static ThemeData _base(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: isDark ? const Color(0xFF66D6C9) : navy,
      onPrimary: isDark ? navyDeep : Colors.white,
      primaryContainer: isDark
          ? const Color(0xFF124B5A)
          : const Color(0xFFDDEFF0),
      onPrimaryContainer: isDark ? Colors.white : navy,
      secondary: isDark ? const Color(0xFFFFD978) : teal,
      onSecondary: navyDeep,
      secondaryContainer: isDark
          ? const Color(0xFF4C3C13)
          : const Color(0xFFFFF2CC),
      onSecondaryContainer: isDark
          ? const Color(0xFFFFE7A1)
          : const Color(0xFF4A3900),
      tertiary: sky,
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFDDEBFF),
      onTertiaryContainer: const Color(0xFF092A52),
      error: const Color(0xFFBA1A1A),
      onError: Colors.white,
      errorContainer: const Color(0xFFFFDAD6),
      onErrorContainer: const Color(0xFF410002),
      surface: isDark ? const Color(0xFF102E4D) : Colors.white,
      onSurface: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF14263A),
      surfaceContainerHighest: isDark
          ? const Color(0xFF173A5D)
          : const Color(0xFFEAF0F6),
      onSurfaceVariant: isDark
          ? const Color(0xFFB8C7D8)
          : const Color(0xFF52677C),
      outline: isDark ? const Color(0xFF49657E) : const Color(0xFFB7C6D5),
      outlineVariant: isDark
          ? const Color(0xFF294865)
          : const Color(0xFFD6E0E9),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: isDark ? Colors.white : navy,
      onInverseSurface: isDark ? navyDeep : Colors.white,
      inversePrimary: isDark ? navy : const Color(0xFF9EDFD7),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark ? backgroundDark : backgroundLight,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      fontFamily: 'Roboto',
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: navyDeep,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: navyDeep,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: navyDeep,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        titleTextStyle: const TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
      ),
      cardTheme: CardThemeData(
        elevation: isDark ? 0 : 1,
        shadowColor: Colors.black.withValues(alpha: .06),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLarge),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: isDark ? .45 : .65),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusLarge),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusLarge),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusLarge),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 10,
        height: 78,
        backgroundColor: navyDeep,
        indicatorColor: gold,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: states.contains(WidgetState.selected)
                ? navyDeep
                : Colors.white70,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? navyDeep
                : Colors.white70,
          ),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: gold,
        foregroundColor: navyDeep,
        elevation: 6,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          foregroundColor: scheme.onPrimary,
          backgroundColor: scheme.primary,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size.fromHeight(46),
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        space: 1,
        thickness: 1,
      ),
    );
  }

  static ThemeData light() => _base(Brightness.light);
  static ThemeData dark() => _base(Brightness.dark);
}
