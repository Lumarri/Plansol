import 'package:flutter/material.dart';

abstract final class Palette {
  static const paper = Color(0xFFF8F7F2);
  static const ink = Color(0xFF263E32);
  static const muted = Color(0xFF7B8075);
  static const line = Color(0xFFE5E7DD);
  static const olive = Color(0xFF59704C);
  static const sage = Color(0xFFEAF0E3);
  static const clay = Color(0xFFB96543);
  static const peach = Color(0xFFF8EAE0);
  static const yellow = Color(0xFFF0CB76);
  static const white = Color(0xFFFFFEFA);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.ink,
    primary: Palette.ink,
    secondary: Palette.clay,
    surface: Palette.paper,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.paper,
    fontFamily: 'DM Sans',
    textTheme: const TextTheme(
      bodyMedium: TextStyle(fontSize: 14, color: Palette.ink, height: 1.5),
      bodyLarge: TextStyle(fontSize: 16, color: Palette.ink, height: 1.5),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: Palette.ink,
      ),
    ),
    dividerColor: Palette.line,
    iconTheme: const IconThemeData(color: Palette.ink, size: 22),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.ink,
        foregroundColor: Palette.white,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontFamily: 'DM Sans',
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.ink,
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: Palette.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: const TextStyle(color: Palette.muted, fontSize: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Palette.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Palette.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Palette.olive, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.ink,
      contentTextStyle: const TextStyle(
        fontFamily: 'DM Sans',
        color: Colors.white,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    tooltipTheme: const TooltipThemeData(
      waitDuration: Duration(milliseconds: 500),
    ),
  );
}

TextStyle editorial(
  double size, {
  Color color = Palette.ink,
  bool italic = false,
}) => TextStyle(
  fontFamily: 'Lora',
  fontSize: size,
  height: 1.16,
  letterSpacing: -1,
  color: color,
  fontStyle: italic ? FontStyle.italic : FontStyle.normal,
);
