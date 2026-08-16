import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class CompanionTheme {
  static const ink = Color(0xFF1A2332);
  static const foam = Color(0xFFE8F1F0);
  static const lagoon = Color(0xFF1F6F78);
  static const coral = Color(0xFFD97757);
  static const mist = Color(0xFFB7C7C4);
  static const deep = Color(0xFF0E151C);

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: lagoon,
        brightness: Brightness.light,
        primary: lagoon,
        secondary: coral,
        surface: foam,
      ),
    );

    return base.copyWith(
      scaffoldBackgroundColor: foam,
      textTheme: GoogleFonts.literataTextTheme(base.textTheme).apply(
        bodyColor: ink,
        displayColor: ink,
      ),
      primaryTextTheme: GoogleFonts.spaceGroteskTextTheme(base.primaryTextTheme),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: ink,
        titleTextStyle: GoogleFonts.spaceGrotesk(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: lagoon,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.72),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: mist.withValues(alpha: 0.8)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: mist.withValues(alpha: 0.8)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: lagoon, width: 1.6),
        ),
      ),
    );
  }
}