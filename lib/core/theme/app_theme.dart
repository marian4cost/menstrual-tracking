import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const background = Color(0xFFFAF9F6);
  static const ink = Color(0xFF342335);
  static const muted = Color(0xFF6E5D6D);
  static const plum = Color(0xFF632F49);
  static const rose = Color(0xFFA33B62);
  static const flow = Color(0xFFAD2B4D);
  static const flowAccent = Color(0xFFFF4D6D);
  static const flowSoft = Color(0xFFFFF0F3);
  static const follicular = Color(0xFF176851);
  static const follicularAccent = Color(0xFF10B981);
  static const follicularSoft = Color(0xFFECFDF5);
  static const fertile = Color(0xFF0E697D);
  static const fertileAccent = Color(0xFF06B6D4);
  static const fertileSoft = Color(0xFFECFEFF);
  static const lavender = Color(0xFFF5F3FF);
  static const lutealAccent = Color(0xFF8B5CF6);
  static const lilacInk = Color(0xFF60459B);
  static const peach = Color(0xFFF6E1D5);
  static const border = Color(0xFFEDE6E8);
  static const softShadow = BoxShadow(
    color: Color(0x0F48283C),
    blurRadius: 24,
    offset: Offset(0, 8),
  );
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFF5F4), Color(0xFFFFFCFA), Color(0xFFF3EAF9)],
  );

  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Outfit',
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
      textTheme: base.textTheme
          .copyWith(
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
            bodyMedium: const TextStyle(
              fontSize: 14,
              height: 1.44,
              color: muted,
            ),
          )
          .apply(fontFamily: 'Outfit'),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 1,
        shadowColor: const Color(0x175F354C),
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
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
        backgroundColor: Colors.transparent,
        indicatorColor: Color(0xFFF1E8F8),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 65,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'Outfit',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: ink,
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        side: const BorderSide(color: border),
        shape: const StadiumBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Outfit',
            fontWeight: FontWeight.w700,
          ),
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
