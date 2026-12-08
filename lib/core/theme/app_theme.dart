import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const background = Color(0xFFFAF7F4);
  static const ink = Color(0xFF342335);
  static const muted = Color(0xFF6E5D6D);
  static const plum = Color(0xFF632F49);
  static const rose = Color(0xFFA33B62);
  static const flow = Color(0xFFB23F63);
  static const flowSoft = Color(0xFFF9DCE5);
  static const fertile = Color(0xFF256D67);
  static const fertileSoft = Color(0xFFDCEFE9);
  static const lavender = Color(0xFFE9E0F3);
  static const lilacInk = Color(0xFF5F4977);
  static const peach = Color(0xFFF6E1D5);
  static const border = Color(0xFFECE2E5);
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF8E6EA), Color(0xFFF6EEE9), Color(0xFFF4E7DC)],
  );

  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: plum).copyWith(
        primary: plum,
        secondary: fertile,
        surface: Colors.white,
        onSurface: ink,
        onSurfaceVariant: muted,
        outline: const Color(0xFF8B7788),
        outlineVariant: border,
      ),
      scaffoldBackgroundColor: background,
    );
    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        displaySmall: const TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.w600,
          letterSpacing: -2,
          color: ink,
        ),
        headlineMedium: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
          color: ink,
        ),
        titleLarge: const TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.45,
          color: ink,
        ),
        titleMedium: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
        bodyMedium: const TextStyle(fontSize: 14, height: 1.44, color: muted),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: border),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: lavender,
        elevation: 0,
        height: 66,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: ink),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: background,
        showDragHandle: true,
      ),
    );
  }
}
