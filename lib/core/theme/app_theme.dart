import 'package:flutter/material.dart';

/// Design system "Candy Pastel": Rosa #FC91B4 -> Roxo #A18CF5.
class AppColors {
  static const pink = Color(0xFFFC91B4);
  static const purple = Color(0xFFA18CF5);
  static const ink = Color(0xFF2E2547);
  static const surface = Color(0xFFFFF8FC);
}

class AppGradients {
  static const candy = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.pink, AppColors.purple],
  );
}

class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.purple,
      primary: AppColors.purple,
      secondary: AppColors.pink,
      surface: AppColors.surface,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.surface,
      fontFamily: 'Frutiger', // Fonte global para toda a aplicação
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Frutiger', 
          fontSize: 20, 
          fontWeight: FontWeight.bold,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.purple,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          textStyle: const TextStyle(fontFamily: 'Frutiger', fontWeight: FontWeight.bold),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.purple, width: 2),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
      }),
    );
  }

  // Estilo específico para falas e alertas da Jacy
  static const TextStyle falaJacy = TextStyle(
    fontFamily: 'Gotham',
    fontSize: 14,
    color: Colors.white,
  );

  // Estilo específico para o logótipo
  static const TextStyle logoYkera = TextStyle(
    fontFamily: 'Bemirs',
    fontSize: 32,
    color: AppColors.purple,
  );
}