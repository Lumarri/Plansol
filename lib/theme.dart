import 'package:flutter/material.dart';

abstract final class Palette {
  static const paper = Color(0xFFFAFAF7);
  static const ink = Color(0xFF232724);
  static const muted = Color(0xFF59615B);
  static const line = Color(0xFFE4E7E2);
  static const olive = Color(0xFF485449);
  static const sage = Color(0xFFF0F3EF);
  static const clay = Color(0xFFB75133);
  static const peach = Color(0xFFFAEEE8);
  static const yellow = Color(0xFFE8D9C4);
  static const white = Colors.white;
  static const success = Color(0xFF2D633B);
  static const successSurface = Color(0xFFEDF5EE);
  static const error = Color(0xFFAD302A);
}

abstract final class AppLayout {
  static const gutter = 20.0;
  static const section = 24.0;
  static const radius = 10.0;
  static const touch = 48.0;
  static const contentWidth = 720.0;
}

Duration motionDuration(BuildContext context, [int milliseconds = 180]) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

ThemeData buildTheme() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: Palette.ink,
    primary: Palette.ink,
    secondary: Palette.clay,
    surface: Palette.paper,
    error: Palette.error,
  ),
  scaffoldBackgroundColor: Palette.paper,
  fontFamily: 'DM Sans',
  textTheme: const TextTheme(
    headlineSmall: TextStyle(
      fontSize: 26,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: -.7,
      color: Palette.ink,
    ),
    titleLarge: TextStyle(
      fontSize: 21,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: Palette.ink,
    ),
    bodyMedium: TextStyle(fontSize: 14, color: Palette.ink, height: 1.5),
    bodyLarge: TextStyle(fontSize: 16, color: Palette.ink, height: 1.5),
    titleMedium: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w600,
      color: Palette.ink,
    ),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: Palette.paper,
    foregroundColor: Palette.ink,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    elevation: 0,
    centerTitle: false,
    titleTextStyle: TextStyle(
      fontFamily: 'DM Sans',
      fontSize: 17,
      fontWeight: FontWeight.w600,
      color: Palette.ink,
    ),
  ),
  dividerColor: Palette.line,
  dividerTheme: const DividerThemeData(color: Palette.line, thickness: 1),
  iconTheme: const IconThemeData(color: Palette.ink, size: 21),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: Palette.white,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    indicatorColor: Colors.transparent,
    iconTheme: WidgetStateProperty.resolveWith(
      (states) => IconThemeData(
        size: 22,
        color: states.contains(WidgetState.selected)
            ? Palette.clay
            : Palette.muted,
      ),
    ),
    labelTextStyle: WidgetStateProperty.resolveWith(
      (states) => TextStyle(
        fontFamily: 'DM Sans',
        fontSize: 11,
        height: 1.2,
        fontWeight: states.contains(WidgetState.selected)
            ? FontWeight.w700
            : FontWeight.w500,
        color: states.contains(WidgetState.selected)
            ? Palette.ink
            : Palette.muted,
      ),
    ),
  ),
  chipTheme: ChipThemeData(
    backgroundColor: Palette.sage,
    selectedColor: Palette.sage,
    side: const BorderSide(color: Palette.line),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    labelStyle: const TextStyle(
      fontFamily: 'DM Sans',
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: Palette.ink,
    ),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: Palette.ink,
      foregroundColor: Palette.white,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      textStyle: const TextStyle(
        fontFamily: 'DM Sans',
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: Palette.ink,
      minimumSize: const Size(0, AppLayout.touch),
      side: const BorderSide(color: Palette.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      textStyle: const TextStyle(
        fontFamily: 'DM Sans',
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      minimumSize: const Size(AppLayout.touch, AppLayout.touch),
      foregroundColor: Palette.ink,
      textStyle: const TextStyle(
        fontFamily: 'DM Sans',
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
    ),
  ),
  iconButtonTheme: IconButtonThemeData(
    style: IconButton.styleFrom(
      minimumSize: const Size(AppLayout.touch, AppLayout.touch),
      tapTargetSize: MaterialTapTargetSize.padded,
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    errorMaxLines: 4,
    helperMaxLines: 4,
    filled: true,
    fillColor: Palette.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    hintStyle: const TextStyle(color: Palette.muted, fontSize: 14),
    labelStyle: const TextStyle(color: Palette.muted, fontSize: 14),
    floatingLabelStyle: const TextStyle(color: Palette.ink, fontSize: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Palette.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Palette.line),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Palette.ink, width: 1.4),
    ),
  ),
  snackBarTheme: SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: Palette.ink,
    contentTextStyle: const TextStyle(
      fontFamily: 'DM Sans',
      color: Colors.white,
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  ),
  bottomSheetTheme: const BottomSheetThemeData(
    surfaceTintColor: Colors.transparent,
  ),
  tooltipTheme: const TooltipThemeData(
    waitDuration: Duration(milliseconds: 500),
  ),
);

TextStyle heading(double size, {Color color = Palette.ink}) => TextStyle(
  fontFamily: 'DM Sans',
  fontSize: size,
  fontWeight: FontWeight.w700,
  height: 1.18,
  letterSpacing: size >= 28 ? -.9 : -.4,
  color: color,
);
