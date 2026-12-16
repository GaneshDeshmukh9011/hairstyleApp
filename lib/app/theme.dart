import 'package:flutter/material.dart';

class AppColors {
  static const gold = Color(0xFFD4AF37);
  static const goldDark = Color(0xFFB8932B);
  static const black = Color(0xFF0B0B0B);
  static const charcoal = Color(0xFF1C1C1E);
  static const grey = Color(0xFF9E9E9E);
}

class AppTheme {
  static ThemeData dark() {
    return _base(
      ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.black,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.gold,
          onPrimary: Colors.black,
          secondary: AppColors.gold,
          surface: AppColors.charcoal,
          onSurface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.black,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        drawerTheme: const DrawerThemeData(backgroundColor: AppColors.charcoal),
      ),
      AppColors.charcoal,
    );
  }

  static ThemeData light() {
    return _base(
      ThemeData(
        brightness: Brightness.light,
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F5F0),
        colorScheme: const ColorScheme.light(
          primary: AppColors.goldDark,
          onPrimary: Colors.black,
          secondary: AppColors.goldDark,
          surface: Colors.white,
          onSurface: Colors.black87,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF7F5F0),
          foregroundColor: Colors.black87,
          elevation: 0,
        ),
      ),
      Colors.white,
    );
  }

  static ThemeData _base(ThemeData t, Color fill) {
    return t.copyWith(
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.gold, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: Colors.black,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.gold),
      ),
    );
  }
}
