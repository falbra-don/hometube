import 'package:flutter/material.dart';

class AppTheme {
  static const Color bgDark = Color(0xFF0F0F0F);
  static const Color surfaceDark = Color(0xFF212121);
  static const Color chipDark = Color(0xFF272727);
  static const Color borderDark = Color(0xFF303030);
  static const Color textDark = Color(0xFFF1F1F1);
  static const Color mutedDark = Color(0xFFAAAAAA);
  static const Color bgLight = Color(0xFFFFFFFF);
  static const Color surfaceLight = Color(0xFFF5F5F5);
  static const Color chipLight = Color(0xFFEFEFEF);
  static const Color borderLight = Color(0xFFE0E0E0);
  static const Color textLight = Color(0xFF0F0F0F);
  static const Color mutedLight = Color(0xFF606060);

  static const Color red = Color(0xFFFF0000);
  static const Color danger = Color(0xFFF87171);
  static const Color green = Color(0xFF4ADE80);
  static const Color amber = Color(0xFFFBBF24);
  static const Color blue = Color(0xFF2563EB);
  static const Color blueSoft = Color(0xFF60A5FA);

  static ThemeData darkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      cardColor: surfaceDark,
      dividerColor: borderDark,
      primaryColor: red,
      colorScheme: const ColorScheme.dark(
        primary: red,
        secondary: blue,
        surface: surfaceDark,
        background: bgDark,
        onPrimary: Colors.white,
        onSurface: textDark,
        onBackground: textDark,
        error: danger,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgDark,
        foregroundColor: textDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardTheme(
        color: surfaceDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderDark),
        ),
        margin: EdgeInsets.zero,
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: textDark),
        bodyMedium: TextStyle(color: textDark),
        bodySmall: TextStyle(color: mutedDark),
        titleLarge: TextStyle(color: textDark, fontWeight: FontWeight.bold),
        titleMedium: TextStyle(color: textDark, fontWeight: FontWeight.bold),
        titleSmall: TextStyle(color: textDark, fontWeight: FontWeight.w600),
        labelLarge: TextStyle(color: textDark, fontWeight: FontWeight.w600),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: red,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textDark,
          side: const BorderSide(color: borderDark),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: textDark),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceDark,
        labelStyle: const TextStyle(color: mutedDark),
        hintStyle: const TextStyle(color: mutedDark),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF808080)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        contentTextStyle: TextStyle(color: Colors.white),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: surfaceDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: surfaceDark),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surfaceDark,
        selectedItemColor: red,
        unselectedItemColor: mutedDark,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }

  static ThemeData lightTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: bgLight,
      cardColor: surfaceLight,
      dividerColor: borderLight,
      primaryColor: red,
      colorScheme: const ColorScheme.light(
        primary: red,
        secondary: blue,
        surface: surfaceLight,
        background: bgLight,
        onPrimary: Colors.white,
        onSurface: textLight,
        onBackground: textLight,
        error: Color(0xFFDC2626),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgLight,
        foregroundColor: textLight,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardTheme(
        color: surfaceLight,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderLight),
        ),
        margin: EdgeInsets.zero,
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: textLight),
        bodyMedium: TextStyle(color: textLight),
        bodySmall: TextStyle(color: mutedLight),
        titleLarge: TextStyle(color: textLight, fontWeight: FontWeight.bold),
        titleMedium: TextStyle(color: textLight, fontWeight: FontWeight.bold),
        titleSmall: TextStyle(color: textLight, fontWeight: FontWeight.w600),
        labelLarge: TextStyle(color: textLight, fontWeight: FontWeight.w600),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: red,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textLight,
          side: const BorderSide(color: borderLight),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: textLight),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgLight,
        labelStyle: const TextStyle(color: mutedLight),
        hintStyle: const TextStyle(color: mutedLight),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF606060)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        contentTextStyle: TextStyle(color: Colors.white),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: bgLight,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: bgLight),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surfaceLight,
        selectedItemColor: red,
        unselectedItemColor: mutedLight,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }
}

bool isDarkMode(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

Color mutedColor(BuildContext context) =>
    isDarkMode(context) ? AppTheme.mutedDark : AppTheme.mutedLight;

Color chipColor(BuildContext context) =>
    isDarkMode(context) ? AppTheme.chipDark : AppTheme.chipLight;

Color borderColor(BuildContext context) =>
    isDarkMode(context) ? AppTheme.borderDark : AppTheme.borderLight;
