import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const canvas = Color(0xFFF8F6FD);
  static const canvasDark = Color(0xFF171520);
  static const surfaceDark = Color(0xFF231F31);
  static const borderLight = Color(0xFFECE7F6);
  static const borderDark = Color(0xFF352F47);

  static const lavender = Color(0xFF7561D8);
  static const lavenderDeep = Color(0xFF5E4AC2);
  static const lavenderSoft = Color(0xFFEDE9FC);
  static const ink = Color(0xFF29243D);
  static const muted = Color(0xFF817B91);
  static const mint = Color(0xFFE4F4EC);
  static const mintInk = Color(0xFF4A9A72);
  static const peach = Color(0xFFFFEEE7);
  static const peachInk = Color(0xFFCB7659);
  static const amberSoft = Color(0xFFFFF4D9);
  static const amberInk = Color(0xFFA97B1C);

  static ThemeData get light => _buildTheme(Brightness.light);
  static ThemeData get dark => _buildTheme(Brightness.dark);

  static Color cardColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.light
        ? Colors.white
        : surfaceDark;
  }

  static Color cardBorderColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.light
        ? borderLight
        : borderDark;
  }

  static ThemeData _buildTheme(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final foreground = isLight ? ink : const Color(0xFFF5F1FF);
    final secondaryText = isLight ? muted : const Color(0xFFB6B0C4);
    final surface = isLight ? canvas : canvasDark;
    final card = isLight ? Colors.white : surfaceDark;
    final border = isLight ? borderLight : borderDark;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: lavender,
      brightness: brightness,
      primary: lavender,
      surface: surface,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surface,
      cardColor: card,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: foreground,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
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
        bodySmall: TextStyle(color: secondaryText, fontSize: 12.5, height: 1.35),
        labelLarge: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        labelSmall: TextStyle(
          color: secondaryText,
          fontWeight: FontWeight.w700,
          fontSize: 11.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
          borderSide: BorderSide(color: lavender, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        elevation: 0,
        indicatorColor: isLight
            ? lavenderSoft
            : lavender.withValues(alpha: 0.25),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          return IconThemeData(
            color: states.contains(WidgetState.selected)
                ? lavender
                : secondaryText,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            color: states.contains(WidgetState.selected)
                ? lavender
                : secondaryText,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: card,
        indicatorColor: isLight
            ? lavenderSoft
            : lavender.withValues(alpha: 0.25),
        selectedIconTheme: const IconThemeData(color: lavender),
        unselectedIconTheme: IconThemeData(color: secondaryText),
        selectedLabelTextStyle: const TextStyle(
          color: lavender,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: secondaryText,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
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
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          side: BorderSide(color: border),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: lavender,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        side: BorderSide.none,
      ),
    );
  }
}
