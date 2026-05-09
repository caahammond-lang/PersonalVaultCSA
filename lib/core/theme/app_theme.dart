import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color backgroundBlack = Color(0xFF101010); // Deep rich black
  static const Color cardDarkGrey = Color(0xFF1C1C1E); // Apple-style dark grey
  static const Color accentGrey = Color(0xFF2C2C2E); // Slightly lighter grey
  static const Color textWhite = Color(0xFFF2F2F7);
  static const Color textGrey = Color(0xFF8E8E93);
  static const Color jamaicanGreen = Color(0xFF009B3A); // For status indicators
  static const Color jamaicanGold = Color(0xFFFED100); // For warnings
  static const Color errorRed = Color(0xFFFF3B30);

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: backgroundBlack,
      primaryColor: accentGrey,
      colorScheme: const ColorScheme.dark(
        primary: textWhite,
        secondary: accentGrey,
        surface: cardDarkGrey,
        onSurface: textWhite,
      ),
      textTheme: GoogleFonts.interTextTheme(
        ThemeData.dark().textTheme,
      ).apply(
        bodyColor: textWhite,
        displayColor: textWhite,
      ),
      cardTheme: CardThemeData(
        color: cardDarkGrey,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF333333), width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: backgroundBlack,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: textWhite,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}
