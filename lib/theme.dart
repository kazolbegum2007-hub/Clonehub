import 'package:flutter/material.dart';

/// Modern gaming design system. Shared tokens keep every screen consistent.
class AppTheme {
  // Modern dark palette (purple / ink).
  static const Color gold = Color(0xFFB9A3FF); // retained name for compatibility
  static const Color goldDark = Color(0xFF7657D8);
  static const Color bg = Color(0xFF100D1C);
  static const Color cardBg = Color(0xFF1B172B);
  static const Color felt = Color(0xFF39266D);
  static const Color feltDark = Color(0xFF241A46);
  static const Color red = Color(0xFFFF647C);
  static const Color blue = Color(0xFF63B3FF);
  static const Color cream = Color(0xFFF5F1FF);
  static const Color muted = Color(0xFFA69DBB);

  static const Color lightBg = Color(0xFFF6F4FC);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightText = Color(0xFF211B35);
  static const Color lightMuted = Color(0xFF777087);

  static ThemeData get theme => _buildTheme(
        brightness: Brightness.dark,
        background: bg,
        surface: cardBg,
        foreground: cream,
        secondaryText: muted,
      );

  /// Light theme foundation, ready to be selected by the app theme switch.
  static ThemeData get lightTheme => _buildTheme(
        brightness: Brightness.light,
        background: lightBg,
        surface: lightCard,
        foreground: lightText,
        secondaryText: lightMuted,
      );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color foreground,
    required Color secondaryText,
  }) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: goldDark,
      brightness: brightness,
      primary: goldDark,
      secondary: gold,
      surface: surface,
      error: red,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: background,
      primaryColor: goldDark,
      colorScheme: scheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: foreground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: foreground,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.35,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: goldDark,
          foregroundColor: Colors.white,
          disabledBackgroundColor: goldDark.withValues(alpha: .35),
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 22),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          side: BorderSide(color: dark ? gold.withValues(alpha: .45) : goldDark.withValues(alpha: .35)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: dark ? Colors.white10 : const Color(0xFFE6E1F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: dark ? Colors.white10 : const Color(0xFFE6E1F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: goldDark, width: 1.6),
        ),
        labelStyle: TextStyle(color: secondaryText),
        hintStyle: TextStyle(color: secondaryText),
      ),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: foreground),
        bodyMedium: TextStyle(color: foreground),
        bodySmall: TextStyle(color: secondaryText),
        titleLarge: TextStyle(color: foreground, fontWeight: FontWeight.w800, fontSize: 23),
        titleMedium: TextStyle(color: foreground, fontWeight: FontWeight.w700, fontSize: 16),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: gold,
        unselectedItemColor: secondaryText,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: dark ? Colors.white.withValues(alpha: .055) : const Color(0xFFEAE5F3)),
        ),
      ),
      dividerTheme: DividerThemeData(color: dark ? Colors.white12 : const Color(0xFFEAE5F3)),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surface,
        contentTextStyle: TextStyle(color: foreground),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: goldDark,
        labelStyle: TextStyle(color: foreground, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: BorderSide(color: dark ? Colors.white12 : const Color(0xFFE6E1F0)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: gold),
    );
  }
}
