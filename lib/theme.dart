import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Tokens de color derivados del logo y del archivo "Diseño de interfaces.txt".
/// Modo oscuro calculado desde la paleta dark definida en ese mismo diseño.
class Brand {
  static const forest = Color(0xFF0A5C27);
  static const gold = Color(0xFFF5B719);
  static const growth = Color(0xFF48D145);
  static const wallet = Color(0xFF8C461B);
  static const warning = Color(0xFFB45309);
}

ThemeData luquitasLightTheme() {
  final scheme = ColorScheme(
    brightness: Brightness.light,
    primary: const Color(0xFF004219),
    onPrimary: Colors.white,
    primaryContainer: Brand.forest,
    onPrimaryContainer: const Color(0xFFC5FFC8),
    secondary: const Color(0xFF7A5900),
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFFEBF24),
    onSecondaryContainer: const Color(0xFF261900),
    tertiary: const Color(0xFF612700),
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFF7F3C11),
    onTertiaryContainer: const Color(0xFFFFDBCA),
    error: const Color(0xFFBA1A1A),
    onError: Colors.white,
    errorContainer: const Color(0xFFFFDAD6),
    onErrorContainer: const Color(0xFF410002),
    surface: const Color(0xFFF0FDF1),
    onSurface: const Color(0xFF131E17),
    onSurfaceVariant: const Color(0xFF40493F),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: const Color(0xFFEAF7EB),
    surfaceContainer: const Color(0xFFE4F1E6),
    surfaceContainerHigh: const Color(0xFFDFEBE0),
    surfaceContainerHighest: const Color(0xFFD9E6DA),
    outline: const Color(0xFF707A6E),
    outlineVariant: const Color(0xFFBFC9BC),
    inverseSurface: const Color(0xFF28332B),
    onInverseSurface: const Color(0xFFE7F4E8),
  );
  return _base(scheme);
}

ThemeData luquitasDarkTheme() {
  final scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: const Color(0xFF8CD895),
    onPrimary: const Color(0xFF003914),
    primaryContainer: Brand.forest,
    onPrimaryContainer: const Color(0xFFC5FFC8),
    secondary: const Color(0xFFFFCA59),
    onSecondary: const Color(0xFF402D00),
    secondaryContainer: const Color(0xFFE8AC01),
    onSecondaryContainer: const Color(0xFF261900),
    tertiary: const Color(0xFFFFB690),
    onTertiary: const Color(0xFF542100),
    tertiaryContainer: const Color(0xFF7F3C11),
    onTertiaryContainer: const Color(0xFFFFDBCA),
    error: const Color(0xFFFFB4AB),
    onError: const Color(0xFF690005),
    errorContainer: const Color(0xFF93000A),
    onErrorContainer: const Color(0xFFFFDAD6),
    surface: const Color(0xFF0B160F),
    onSurface: const Color(0xFFD9E6DA),
    onSurfaceVariant: const Color(0xFFBFC9BC),
    surfaceContainerLowest: const Color(0xFF06100A),
    surfaceContainerLow: const Color(0xFF131E17),
    surfaceContainer: const Color(0xFF17221B),
    surfaceContainerHigh: const Color(0xFF212C25),
    surfaceContainerHighest: const Color(0xFF2C3730),
    outline: const Color(0xFF8A9387),
    outlineVariant: const Color(0xFF40493F),
    inverseSurface: const Color(0xFFD9E6DA),
    onInverseSurface: const Color(0xFF28332B),
  );
  return _base(scheme);
}

ThemeData _base(ColorScheme scheme) {
  final isDark = scheme.brightness == Brightness.dark;
  final textTheme = TextTheme(
    displayMedium: TextStyle(
      fontSize: 32,
      height: 38 / 32,
      letterSpacing: -0.4,
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    ),
    headlineMedium: TextStyle(
      fontSize: 24,
      height: 30 / 24,
      letterSpacing: -0.25,
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    ),
    headlineSmall: TextStyle(
      fontSize: 20,
      height: 26 / 20,
      letterSpacing: -0.2,
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    ),
    titleLarge: TextStyle(
      fontSize: 18,
      height: 24 / 18,
      fontWeight: FontWeight.w600,
      color: scheme.onSurface,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      height: 22 / 16,
      fontWeight: FontWeight.w600,
      color: scheme.onSurface,
    ),
    bodyLarge: TextStyle(
      fontSize: 16,
      height: 24 / 16,
      color: scheme.onSurface,
    ),
    bodyMedium: TextStyle(
      fontSize: 14,
      height: 20 / 14,
      color: scheme.onSurface,
    ),
    bodySmall: TextStyle(
      fontSize: 12,
      height: 16 / 12,
      letterSpacing: 0.1,
      color: scheme.onSurfaceVariant,
    ),
    labelLarge: TextStyle(
      fontSize: 14,
      height: 20 / 14,
      letterSpacing: 0.1,
      fontWeight: FontWeight.w600,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      height: 16 / 12,
      letterSpacing: 0.2,
      fontWeight: FontWeight.w600,
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      height: 14 / 11,
      letterSpacing: 0.3,
      fontWeight: FontWeight.w600,
      color: scheme.onSurfaceVariant,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    // Interacciones y animaciones de cambio de pantalla estilo iOS
    // (la app es Android/Flutter; solo se adopta el comportamiento visual).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    textTheme: textTheme,
    scaffoldBackgroundColor: isDark
        ? const Color(0xFF0B160F)
        : const Color(0xFFF0FDF1),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surfaceContainerLowest.withOpacity(0.95),
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: textTheme.titleMedium,
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLowest,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainer,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}

extension LuquitasGradients on BuildContext {
  LinearGradient get primaryGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Theme.of(this).colorScheme.primaryContainer,
          Theme.of(this).colorScheme.primary,
          const Color(0xFF006E0E),
        ],
      );

  LinearGradient get goldGradient => const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Brand.gold, Color(0xFFFEBF24)],
      );

  LinearGradient get pageGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Theme.of(this).colorScheme.surfaceContainerLowest,
          Theme.of(this).colorScheme.surface,
          Theme.of(this).colorScheme.surfaceContainerLow,
        ],
      );
}
