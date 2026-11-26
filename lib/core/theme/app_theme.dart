import 'package:flutter/material.dart';

/// Minimalist Dark Mode design system for RepRage
class AppTheme {
  // Primary color palette
  static const Color primaryBackground = Color(0xFF0B0F17);
  static const Color surfaceCard = Color(0xFF121316);
  static const Color surfaceCardElevated = Color(0xFF1A1D24);
  static const Color primaryAccent = Color(0xFFFF6B00); // Warm orange
  static const Color secondaryAccent = Color(0xFFFF8533);
  static const Color accentSubtle = Color(0x26FF6B00); // 15% opacity

  // Escalation level palette
  static const Color levelCompleted = Color(0xFF1E3A8A); // Calm Blue
  static const Color level1 = Color(0xFF1E293B); // Dark Slate Blue
  static const Color level2 = Color(0xFF1E3A3A); // Muted Teal
  static const Color level3 = Color(0xFF4A3B10); // Dark Amber/Gold
  static const Color level4 = Color(0xFF9A3412); // Burnt Orange
  static const Color level5 = Color(0xFF7F1D1D); // Deep Crimson
  static const Color level6Bg = Color(0xFF1C0A00); // Dark Fire Base
  static const Color level6Gradient = Color(0xFFEA580C); // Fire Gradient

  // Text colors
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  // Border & Divider
  static const Color borderSubtle = Color(0xFF262C36);
  static const Color borderHighlight = Color(0x33FF6B00);

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: primaryBackground,
      primaryColor: primaryAccent,
      canvasColor: surfaceCard,
      cardColor: surfaceCard,
      colorScheme: const ColorScheme.dark(
        primary: primaryAccent,
        secondary: secondaryAccent,
        surface: surfaceCard,
        error: Color(0xFFEF4444),
        onPrimary: Colors.white,
        onSurface: textPrimary,
      ),
      fontFamily: 'sans-serif',
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryBackground,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        iconTheme: IconThemeData(color: textPrimary),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surfaceCard,
        selectedItemColor: primaryAccent,
        unselectedItemColor: textMuted,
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
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}
