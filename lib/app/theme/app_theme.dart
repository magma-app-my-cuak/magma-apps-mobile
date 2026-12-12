import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Token warna resmi selaras dengan Design System Web CUAK Command Center (`design.md`).
class CuakColors {
  const CuakColors._();

  // Brand Core
  static const Color primary = Color(0xFFEC652B); // Signal Orange
  static const Color primaryStrong = Color(0xFFB83D0A); // Ember Orange (AA on white)
  static const Color primarySoft = Color(0xFFFFF4EE); // Warm Apricot
  static const Color navy = Color(0xFF111A4A); // Indigo Navy
  static const Color obsidian = Color(0xFF12161E);
  static const Color ink = Color(0xFF3B3E47);
  static const Color muted = Color(0xFF64748B);

  // Light Surfaces
  static const Color canvas = Color(0xFFF4F5F7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE3E4E8);

  // Dark Surfaces
  static const Color darkCanvas = Color(0xFF0E131F);
  static const Color darkSurface = Color(0xFF171E2E);
  static const Color darkBorder = Color(0xFF283247);

  // Semantic Disaster & Family Safety Status Tokens
  static const Color safe = Color(0xFF167E6C);
  static const Color safeSoft = Color(0xFFECFDF5);
  static const Color sos = Color(0xFFB91C1C);
  static const Color sosSoft = Color(0xFFFEF2F2);
  static const Color siaga = Color(0xFFB83D0A);
  static const Color siagaSoft = Color(0xFFFFF4EE);
  static const Color warn = Color(0xFFB45309);
  static const Color warnSoft = Color(0xFFFFFBEB);
  static const Color offline = Color(0xFF475569);
  static const Color offlineSoft = Color(0xFFF1F5F9);
}

class AppTheme {
  const AppTheme._();

  static TextTheme _buildTextTheme(TextTheme base, Color bodyColor) {
    return GoogleFonts.plusJakartaSansTextTheme(base).apply(
      bodyColor: bodyColor,
      displayColor: bodyColor,
    );
  }

  static TextStyle monoStyle({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static String? get primaryFontFamily =>
      GoogleFonts.plusJakartaSans().fontFamily;

  static ThemeData get light {
    final fontFamily = primaryFontFamily;
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      colorScheme: ColorScheme.fromSeed(
        seedColor: CuakColors.primary,
        brightness: Brightness.light,
        primary: CuakColors.primaryStrong,
        onPrimary: Colors.white,
        secondary: CuakColors.navy,
        onSecondary: Colors.white,
        error: CuakColors.sos,
        surface: CuakColors.surface,
      ),
      scaffoldBackgroundColor: CuakColors.canvas,
    );

    return base.copyWith(
      textTheme: _buildTextTheme(base.textTheme, CuakColors.obsidian),
      primaryTextTheme:
          _buildTextTheme(base.primaryTextTheme, CuakColors.obsidian),
      appBarTheme: const AppBarTheme(
        backgroundColor: CuakColors.surface,
        foregroundColor: CuakColors.navy,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardTheme(
        color: CuakColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: CuakColors.border),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: CuakColors.border,
        thickness: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          backgroundColor: CuakColors.primaryStrong,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: CuakColors.navy,
          side: const BorderSide(color: CuakColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: CuakColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: CuakColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: CuakColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: CuakColors.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: CuakColors.surface,
        indicatorColor: CuakColors.primarySoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.plusJakartaSans(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? CuakColors.primaryStrong : CuakColors.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? CuakColors.primaryStrong : CuakColors.muted,
          );
        }),
      ),
    );
  }

  static ThemeData get dark {
    final fontFamily = primaryFontFamily;
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      colorScheme: ColorScheme.fromSeed(
        seedColor: CuakColors.primary,
        brightness: Brightness.dark,
        primary: CuakColors.primary,
        onPrimary: CuakColors.obsidian,
        error: const Color(0xFFEF4444),
        surface: CuakColors.darkSurface,
      ),
      scaffoldBackgroundColor: CuakColors.darkCanvas,
    );

    return base.copyWith(
      textTheme: _buildTextTheme(base.textTheme, const Color(0xFFF1F5F9)),
      primaryTextTheme:
          _buildTextTheme(base.primaryTextTheme, const Color(0xFFF1F5F9)),
      appBarTheme: const AppBarTheme(
        backgroundColor: CuakColors.darkSurface,
        foregroundColor: Color(0xFFF8FAFC),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardTheme(
        color: CuakColors.darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: CuakColors.darkBorder),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: CuakColors.darkBorder,
        thickness: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: CuakColors.darkSurface,
        indicatorColor: CuakColors.primary.withValues(alpha: 0.2),
      ),
    );
  }
}
