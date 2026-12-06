import 'package:flutter/material.dart';

/// Dark + gold theme for Patti Circle. No image assets — all art is
/// Flutter widgets / gradients.
class AppTheme {
  static const Color gold = Color(0xFFFFC857);
  static const Color goldDark = Color(0xFFB7791F);
  static const Color bg = Color(0xFF090414);
  static const Color cardBg = Color(0xFF160A27);
  static const Color felt = Color(0xFF351451);
  static const Color feltDark = Color(0xFF170925);
  static const Color red = Color(0xFFFF456B);
  static const Color blue = Color(0xFF397BFF);
  static const Color cream = Color(0xFFF8F0FF);
  static const Color muted = Color(0xFFB8A6CC);

  static ThemeData get theme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      useMaterial3: true,
      primaryColor: gold,
      colorScheme: const ColorScheme.dark(
        primary: gold,
        secondary: goldDark,
        surface: cardBg,
        error: red,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: const Color(0xFF10071F),
        foregroundColor: cream,
        centerTitle: true,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: gold,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF7B16D8),
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFCE63FF), width: 1),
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
