import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTypography {
  static TextTheme textTheme(Color color) {
    return TextTheme(
      displayLarge: GoogleFonts.scheherazadeNew(
          fontSize: 32, fontWeight: FontWeight.bold, color: color),
      displayMedium: GoogleFonts.scheherazadeNew(
          fontSize: 28, fontWeight: FontWeight.w600, color: color),
      displaySmall: GoogleFonts.scheherazadeNew(
          fontSize: 24, fontWeight: FontWeight.w500, color: color),
      headlineLarge: GoogleFonts.outfit(
          fontSize: 22, fontWeight: FontWeight.bold, color: color),
      headlineMedium: GoogleFonts.outfit(
          fontSize: 18, fontWeight: FontWeight.w600, color: color),
      titleMedium: GoogleFonts.outfit(
          fontSize: 16, fontWeight: FontWeight.w500, color: color),
      bodyLarge: GoogleFonts.outfit(
          fontSize: 16, fontWeight: FontWeight.normal, color: color),
      bodyMedium: GoogleFonts.outfit(
          fontSize: 14, fontWeight: FontWeight.normal, color: color),
      labelLarge: GoogleFonts.outfit(
          fontSize: 14, fontWeight: FontWeight.w600, color: color),
    );
  }
}
