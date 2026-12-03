import 'package:flutter/material.dart';

/// Dark-surface design system for Maxxi
class AppTheme {
  // Primary color palette (matching #10141A / #1C2026 / #2D3137 / #F97316 system)
  static const Color primaryBackground = Color(0xFF10141A);
  static const Color surfaceCardLowest = Color(0xFF0A0E14);
  static const Color surfaceCardLow = Color(0xFF181C22);
  static const Color surfaceCard = Color(0xFF1C2026);
  static const Color surfaceCardElevated = Color(0xFF262A31);
  static const Color primaryAccent = Color(0xFFF97316); // Brand Orange
  static const Color secondaryAccent = Color(0xFFFFB690);
  static const Color accentSubtle = Color(0x26F97316); // 15% opacity
  static const Color brandEmerald = Color(0xFF10B981);
  static const Color brandBlue = Color(0xFF3B82F6);
  static const Color brandCrimson = Color(0xFFEF4444);

  // Escalation level palette
  static const Color levelCompleted = Color(0xFF1E3A8A); // Calm Blue
  static const Color level1 = Color(0xFF1E293B); // Dark Slate Blue
  static const Color level2 = Color(0xFF1E3A3A); // Muted Teal
  static const Color level3 = Color(0xFF4A3B10); // Dark Amber/Gold
  static const Color level4 = Color(0xFF9A3412); // Burnt Orange
  static const Color level5 = Color(0xFF7F1D1D); // Deep Crimson
  static const Color level6Bg = Color(0xFF1C0A00);
  static const Color level6Gradient = Color(0xFFEA580C);

  // Text colors
  static const Color textPrimary = Color(0xFFDFE2EB);
  static const Color textSecondary = Color(0xFFA8ABB3);
  static const Color textMuted = Color(0xFF8D9199);

  // Border & Divider
  static const Color borderSubtle = Color(0xFF2D3137);
  static const Color borderHighlight = Color(0x44F97316);

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: primaryBackground,
      primaryColor: primaryAccent,
      canvasColor: surfaceCard,
      cardColor: surfaceCard,
      colorScheme: const ColorScheme.dark(
        primary: primaryAccent,
        secondary: brandBlue,
        surface: surfaceCard,
        error: brandCrimson,
        onPrimary: primaryBackground,
        onSurface: textPrimary,
      ),
      fontFamily: 'Instrument Sans',
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryBackground,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        iconTheme: IconThemeData(color: textPrimary),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surfaceCard,
        selectedItemColor: primaryAccent,
        unselectedItemColor: textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
      cardTheme: CardThemeData(
        color: surfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: borderSubtle, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryAccent,
          foregroundColor: primaryBackground,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
      ),
    );
  }
}
