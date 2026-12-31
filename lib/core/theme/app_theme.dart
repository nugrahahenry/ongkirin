import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';

class AppTheme {
  static ThemeData get light {
    final actionShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.button),
    );
    return ThemeData(
      useMaterial3: true,
      // Inter is a design token. Licensed local font files are not part of
      // this repository yet, so Flutter uses the platform sans fallback.
      scaffoldBackgroundColor: AppColors.slate50,
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: AppColors.teal700,
            brightness: Brightness.light,
          ).copyWith(
            primary: AppColors.teal700,
            onPrimary: Colors.white,
            secondary: AppColors.amber500,
            onSecondary: AppColors.navy900,
            surface: Colors.white,
            onSurface: AppColors.navy900,
            error: AppColors.error,
            onError: Colors.white,
          ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.navy900,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: const BorderSide(color: AppColors.slate200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: const BorderSide(color: AppColors.slate200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: const BorderSide(color: AppColors.teal700, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: const BorderSide(color: AppColors.coral600),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 15,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: const BorderSide(color: AppColors.slate200),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: actionShape,
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: actionShape,
          minimumSize: const Size(48, 48),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: AppColors.teal700.withAlpha(50),
        cursorColor: AppColors.teal700,
        selectionHandleColor: AppColors.teal700,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.teal700,
      ),
      visualDensity: VisualDensity.standard,
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
