import 'package:flutter/material.dart';

/// Colours of the approved mockup. Yellow is too pale on white to stand alone:
/// yellow bars, chips and checkboxes always get a thin [ink] outline.
abstract final class AppColors {
  static const ink = Color(0xFF15171A);
  static const yellow = Color(0xFFFFC629);
  static const soft = Color(0xFFF4F3F0);
  static const line = Color(0xFFDDDAD3);
  static const muted = Color(0xFF5F5D57);
  static const danger = Color(0xFFA3161B);
}

TextStyle _text(
  double size,
  FontWeight weight, {
  Color? color,
  double? height,
}) => TextStyle(
  fontFamily: 'HankenGrotesk',
  fontSize: size,
  fontWeight: weight,
  height: height ?? 1.4,
  color: color ?? AppColors.ink,
  letterSpacing: size >= 26 ? -0.02 * size : 0,
  fontFeatures: const [FontFeature.tabularFigures()],
);

OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(12),
  borderSide: BorderSide(color: color, width: width),
);

final appTheme = ThemeData(
  colorScheme: const ColorScheme.light(
    primary: AppColors.yellow,
    onPrimary: AppColors.ink,
    secondary: AppColors.ink,
    onSecondary: Colors.white,
    surface: Colors.white,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    outline: AppColors.line,
    error: AppColors.danger,
  ),
  fontFamily: 'HankenGrotesk',
  scaffoldBackgroundColor: Colors.white,
  textTheme: TextTheme(
    displayLarge: _text(60, FontWeight.w700, height: 1.05),
    headlineLarge: _text(34, FontWeight.w700, height: 1.1),
    headlineMedium: _text(28, FontWeight.w700, height: 1.1),
    titleMedium: _text(18, FontWeight.w700, height: 1.25),
    titleSmall: _text(16, FontWeight.w700, height: 1.25),
    bodyLarge: _text(16, FontWeight.w400),
    bodyMedium: _text(16, FontWeight.w400),
    bodySmall: _text(14, FontWeight.w400, color: AppColors.muted),
    labelLarge: _text(15, FontWeight.w600, height: 1.2),
    labelSmall: _text(12.5, FontWeight.w500, height: 1.2),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(54),
      textStyle: _text(17, FontWeight.w700, height: 1.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  ),
  // Ink, because yellow text cannot be read on white.
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: AppColors.ink,
      minimumSize: const Size(48, 48),
      textStyle: _text(16, FontWeight.w700, height: 1.2),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      backgroundColor: AppColors.soft,
      foregroundColor: AppColors.ink,
      side: BorderSide.none,
      minimumSize: const Size.fromHeight(50),
      textStyle: _text(16, FontWeight.w600, height: 1.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  ),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: Colors.white,
    dragHandleColor: AppColors.line,
    showDragHandle: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
  ),
  datePickerTheme: const DatePickerThemeData(
    backgroundColor: Colors.white,
    todayForegroundColor: WidgetStatePropertyAll(AppColors.ink),
    todayBorder: BorderSide(color: AppColors.ink),
  ),
  textSelectionTheme: const TextSelectionThemeData(
    cursorColor: AppColors.ink,
    selectionHandleColor: AppColors.ink,
    selectionColor: AppColors.yellow,
  ),
  inputDecorationTheme: InputDecorationThemeData(
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    enabledBorder: _border(AppColors.line, 1.5),
    focusedBorder: _border(AppColors.ink, 2),
    errorBorder: _border(AppColors.danger, 1.5),
    focusedErrorBorder: _border(AppColors.danger, 2),
    errorMaxLines: 3,
  ),
  switchTheme: SwitchThemeData(
    thumbColor: const WidgetStatePropertyAll(AppColors.ink),
    trackColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.selected) ? AppColors.yellow : Colors.white,
    ),
    trackOutlineColor: const WidgetStatePropertyAll(AppColors.ink),
  ),
  snackBarTheme: SnackBarThemeData(
    actionTextColor: AppColors.ink,
    backgroundColor: AppColors.yellow,
    contentTextStyle: _text(16, FontWeight.w600),
    behavior: SnackBarBehavior.floating,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  ),
);
