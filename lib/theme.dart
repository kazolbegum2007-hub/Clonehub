import 'package:flutter/material.dart';

/// Dark + gold theme for Patti Circle. No image assets — all art is
/// Flutter widgets / gradients.
class AppTheme {
  static const Color gold = Color(0xFFF5C542);
  static const Color goldDark = Color(0xFFC9920E);
  static const Color bg = Color(0xFF071510);
  static const Color cardBg = Color(0xFF0A2015);
  static const Color felt = Color(0xFF0B6B3A);
  static const Color feltDark = Color(0xFF084E2B);
  static const Color red = Color(0xFFE53935);
  static const Color blue = Color(0xFF1E88E5);
  static const Color cream = Color(0xFFFFF8E7);
  static const Color muted = Color(0xFF9AA3B2);

  static ThemeData get theme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      primaryColor: gold,
      colorScheme: const ColorScheme.dark(
        primary: gold,
        secondary: goldDark,
        surface: cardBg,
        error: red,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        foregroundColor: gold,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: gold,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: gold,
          foregroundColor: Colors.black,
          textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: goldDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: goldDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: gold, width: 2),
        ),
        labelStyle: const TextStyle(color: muted),
        hintStyle: const TextStyle(color: muted),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: cream),
        bodyMedium: TextStyle(color: cream),
        bodySmall: TextStyle(color: muted),
        titleLarge: TextStyle(
            color: gold, fontWeight: FontWeight.bold, fontSize: 22),
        titleMedium: TextStyle(
            color: cream, fontWeight: FontWeight.bold, fontSize: 16),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: cardBg,
        selectedItemColor: gold,
        unselectedItemColor: muted,
        type: BottomNavigationBarType.fixed,
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: cardBg,
        contentTextStyle: TextStyle(color: cream),
      ),
    );
  }
}
