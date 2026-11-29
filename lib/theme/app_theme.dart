import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  // Paleta
  static const Color background = Color(0xFF080B12);
  static const Color surface = Color(0xFF111827);
  static const Color surfaceHigh = Color(0xFF1A2333);
  static const Color cyan = Color(0xFF00E5FF);
  static const Color cyanDim = Color(0xFF0097A7);
  static const Color textPrimary = Color(0xFFE8F1F8);
  static const Color textSecondary = Color(0xFF8A9BB0);

  // Raios padrão
  static const double radiusSmall = 12;
  static const double radiusMedium = 20;
  static const double radiusLarge = 28;

  static ThemeData get dark {
    const colorScheme = ColorScheme.dark(
      primary: cyan,
      onPrimary: Color(0xFF00252B),
      secondary: cyanDim,
      onSecondary: Colors.white,
      surface: surface,
      onSurface: textPrimary,
      error: Color(0xFFFF5252),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: textPrimary,
          fontSize: 26,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        bodyMedium: TextStyle(color: textPrimary, fontSize: 14),
        bodySmall: TextStyle(color: textSecondary, fontSize: 12),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          side: BorderSide(color: cyan.withOpacity(0.12)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceHigh,
        hintStyle: const TextStyle(color: textSecondary),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusLarge),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusLarge),
          borderSide: const BorderSide(color: cyan, width: 1.4),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: cyan,
          foregroundColor: const Color(0xFF00252B),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusLarge),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: cyan,
        inactiveTrackColor: cyan.withOpacity(0.2),
        thumbColor: cyan,
        overlayColor: cyan.withOpacity(0.15),
        trackHeight: 3,
      ),
      iconTheme: const IconThemeData(color: textPrimary),
      dividerTheme: DividerThemeData(
        color: cyan.withOpacity(0.1),
        thickness: 1,
      ),
    );
  }

  // Decoração com brilho ciano reutilizável
  static BoxDecoration glowBox({double radius = radiusMedium}) {
    return BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: cyan.withOpacity(0.25)),
      boxShadow: [
        BoxShadow(
          color: cyan.withOpacity(0.12),
          blurRadius: 18,
          spreadRadius: 1,
        ),
      ],
    );
  }
}
