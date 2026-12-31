import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const canvas = Color(0xFFF8F6FD);
  static const lavender = Color(0xFF7561D8);
  static const lavenderSoft = Color(0xFFEDE9FC);
  static const ink = Color(0xFF29243D);
  static const muted = Color(0xFF817B91);
  static const mint = Color(0xFFE4F4EC);
  static const peach = Color(0xFFFFEEE7);

  static ThemeData get light => _buildTheme(Brightness.light);
  static ThemeData get dark => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final foreground = isLight ? ink : const Color(0xFFF5F1FF);
    final secondaryText = isLight ? muted : const Color(0xFFB6B0C4);
    final surface = isLight ? canvas : const Color(0xFF191722);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: lavender,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surface,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: foreground,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: foreground,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          color: foreground,
          fontSize: 34,
          fontWeight: FontWeight.w800,
          height: 1.12,
          letterSpacing: -0.8,
        ),
        headlineMedium: TextStyle(
          color: foreground,
          fontSize: 27,
          fontWeight: FontWeight.w800,
          height: 1.18,
          letterSpacing: -0.5,
        ),
        titleLarge: TextStyle(
          color: foreground,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          color: foreground,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: TextStyle(color: foreground, fontSize: 16, height: 1.45),
        bodyMedium: TextStyle(color: secondaryText, fontSize: 14, height: 1.45),
        labelLarge: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight ? Colors.white : const Color(0xFF252230),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          borderSide: BorderSide(
            color: isLight
                ? const Color(0xFFE9E5F1)
                : const Color(0xFF403A4D),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          borderSide: BorderSide(color: lavender, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isLight ? Colors.white : surface,
        indicatorColor: lavenderSoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            color: states.contains(WidgetState.selected) ? lavender : muted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: lavender,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
