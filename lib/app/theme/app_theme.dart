import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Token warna resmi selaras dengan Design System Web CUAK Command Center (`design.md`).
class CuakColors {
  const CuakColors._();

  // Brand Core — Orange Muda
  static const Color primary = Color(0xFFFB923C); // Soft Light Orange
  static const Color primaryStrong = Color(0xFFF97316); // Vibrant Light Orange
  static const Color primarySoft = Color(0xFFFFF5EB); // Soft Peach Cream
  static const Color navy = Color(0xFF111A4A); // Indigo Navy
  static const Color obsidian = Color(0xFF12161E);
  static const Color ink = Color(0xFF3B3E47);
  static const Color muted = Color(0xFF5B5F6A); // Steel (`design.md`)

  // Light Surfaces
  static const Color canvas = Color(0xFFF6F6F8); // Cloud Canvas (`design.md`)
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE3E4E8);

  // Dark Surfaces & AA-Compliant Adaptive Tokens (>=4.5:1)
  static const Color darkCanvas = Color(0xFF12161E); // Obsidian (`design.md`)
  static const Color darkSurface = Color(0xFF171E2E);
  static const Color darkBorder = Color(0xFF283247);
  static const Color darkText = Color(0xFFF1F5F9);
  static const Color darkMuted = Color(0xFF94A3B8);
  static const Color darkPrimaryInk = Color(0xFFFDBA74);
  static const Color darkPrimarySoft = Color(0xFF2B1C16);

  // Semantic Disaster & Family Safety Status Tokens (Light)
  static const Color safe = Color(0xFF6EE7A8);
  static const Color safeOnColor = Color(0xFF064E3B);
  static const Color safeInk = Color(0xFF158052);
  static const Color safeSoft = Color(0xFFDCFCE7);
  static const Color sos = Color(0xFFB91C1C);
  static const Color sosSoft = Color(0xFFFEF2F2);
  static const Color siaga = Color(0xFFF97316);
  static const Color siagaSoft = Color(0xFFFFF5EB);
  static const Color warn = Color(0xFFB45309);
  static const Color warnSoft = Color(0xFFFFFBEB);
  static const Color offline = Color(0xFF475569);
  static const Color offlineSoft = Color(0xFFF1F5F9);

  // Semantic Disaster & Family Safety Status Tokens (Dark AA)
  static const Color darkSafe = Color(0xFF86EFAC);
  static const Color darkSafeSoft = Color(0xFF132E24);
  static const Color darkSos = Color(0xFFFCA5A5);
  static const Color darkSosSoft = Color(0xFF2B161B);
  static const Color darkWarn = Color(0xFFFCD34D);
  static const Color darkWarnSoft = Color(0xFF2A2012);
  static const Color darkOffline = Color(0xFFCBD5E1);
  static const Color darkOfflineSoft = Color(0xFF1E293B);

  // Brightness-aware adaptive helpers
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color canvasFor(BuildContext context) =>
      isDark(context) ? darkCanvas : canvas;

  static Color surfaceFor(BuildContext context) =>
      isDark(context) ? darkSurface : surface;

  static Color borderFor(BuildContext context) =>
      isDark(context) ? darkBorder : border;

  static Color inkFor(BuildContext context) =>
      isDark(context) ? darkText : ink;

  static Color mutedFor(BuildContext context) =>
      isDark(context) ? darkMuted : muted;

  static Color navyInkFor(BuildContext context) =>
      isDark(context) ? darkText : navy;

  static Color primaryInkFor(BuildContext context) =>
      isDark(context) ? darkPrimaryInk : primaryStrong;

  static Color primarySoftFor(BuildContext context) =>
      isDark(context) ? darkPrimarySoft : primarySoft;

  static Color safeFor(BuildContext context) =>
      isDark(context) ? darkSafe : safeInk;

  static Color safeSoftFor(BuildContext context) =>
      isDark(context) ? darkSafeSoft : safeSoft;

  static Color sosFor(BuildContext context) =>
      isDark(context) ? darkSos : sos;

  static Color sosSoftFor(BuildContext context) =>
      isDark(context) ? darkSosSoft : sosSoft;

  static Color siagaFor(BuildContext context) =>
      isDark(context) ? darkPrimaryInk : siaga;

  static Color siagaSoftFor(BuildContext context) =>
      isDark(context) ? darkPrimarySoft : siagaSoft;

  static Color warnFor(BuildContext context) =>
      isDark(context) ? darkWarn : warn;

  static Color warnSoftFor(BuildContext context) =>
      isDark(context) ? darkWarnSoft : warnSoft;

  static Color offlineFor(BuildContext context) =>
      isDark(context) ? darkOffline : offline;

  static Color offlineSoftFor(BuildContext context) =>
      isDark(context) ? darkOfflineSoft : offlineSoft;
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
        primary: CuakColors.primary,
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
      cardTheme: CardThemeData(
        color: Colors.white.withValues(alpha: 0.72),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.85)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: CuakColors.primary.withValues(alpha: 0.14),
        thickness: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          backgroundColor: CuakColors.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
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
          backgroundColor: Colors.white.withValues(alpha: 0.45),
          foregroundColor: CuakColors.navy,
          side: BorderSide(color: CuakColors.primary.withValues(alpha: 0.40)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 44),
          foregroundColor: CuakColors.primaryStrong,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return CuakColors.primary.withValues(alpha: 0.18);
            }
            return Colors.white.withValues(alpha: 0.58);
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return CuakColors.primaryStrong;
            }
            return CuakColors.ink;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return BorderSide(
                color: CuakColors.primary.withValues(alpha: 0.50),
              );
            }
            return BorderSide(color: Colors.white.withValues(alpha: 0.85));
          }),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.65),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.85)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: CuakColors.primary.withValues(alpha: 0.20),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: CuakColors.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.88),
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xEBFFFFFF),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.90)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return CuakColors.muted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return CuakColors.primary;
          return CuakColors.border;
        }),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return CuakColors.primary;
          }
          return CuakColors.muted;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return CuakColors.primary;
          }
          return Colors.transparent;
        }),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: CuakColors.primary,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: CuakColors.obsidian,
        contentTextStyle: GoogleFonts.plusJakartaSans(
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: CuakColors.darkPrimaryInk,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xC9FFFFFF),
        indicatorColor: Colors.black.withValues(alpha: 0.08),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.plusJakartaSans(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? CuakColors.obsidian : CuakColors.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? CuakColors.obsidian : CuakColors.muted,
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
        secondary: CuakColors.darkPrimaryInk,
        onSecondary: CuakColors.obsidian,
        error: CuakColors.darkSos,
        onError: CuakColors.obsidian,
        surface: CuakColors.darkSurface,
        onSurface: CuakColors.darkText,
      ),
      scaffoldBackgroundColor: CuakColors.darkCanvas,
    );

    return base.copyWith(
      textTheme: _buildTextTheme(base.textTheme, CuakColors.darkText),
      primaryTextTheme:
          _buildTextTheme(base.primaryTextTheme, CuakColors.darkText),
      appBarTheme: const AppBarTheme(
        backgroundColor: CuakColors.darkSurface,
        foregroundColor: CuakColors.darkText,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xB8171E2E),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: Colors.white.withValues(alpha: 0.12),
        thickness: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          backgroundColor: CuakColors.primary,
          foregroundColor: CuakColors.obsidian,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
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
          backgroundColor: Colors.white.withValues(alpha: 0.06),
          foregroundColor: CuakColors.darkText,
          side: BorderSide(color: CuakColors.primary.withValues(alpha: 0.35)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 44),
          foregroundColor: CuakColors.darkPrimaryInk,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return CuakColors.primary.withValues(alpha: 0.26);
            }
            return Colors.white.withValues(alpha: 0.07);
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return CuakColors.darkPrimaryInk;
            }
            return CuakColors.darkText;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return BorderSide(
                color: CuakColors.primary.withValues(alpha: 0.55),
              );
            }
            return BorderSide(color: Colors.white.withValues(alpha: 0.16));
          }),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.08),
        labelStyle: const TextStyle(color: CuakColors.darkMuted),
        hintStyle: const TextStyle(color: CuakColors.darkMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: CuakColors.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xDE141B29),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xEB151C2B),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return CuakColors.obsidian;
          }
          return CuakColors.darkMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return CuakColors.primary;
          return CuakColors.darkBorder;
        }),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return CuakColors.primary;
          }
          return CuakColors.darkMuted;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return CuakColors.primary;
          }
          return Colors.transparent;
        }),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: CuakColors.primary,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: CuakColors.darkSurface,
        contentTextStyle: GoogleFonts.plusJakartaSans(
          color: CuakColors.darkText,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: CuakColors.darkPrimaryInk,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xB8181C26),
        indicatorColor: Colors.white.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.plusJakartaSans(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? Colors.white
                : Colors.white.withValues(alpha: 0.70),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? Colors.white
                : Colors.white.withValues(alpha: 0.70),
          );
        }),
      ),
    );
  }
}
