import 'package:flutter/material.dart';

class AppColors {
  static const navy = Color(0xFF101827);
  static const navySoft = Color(0xFF182130);
  static const orange = Color(0xFFFF922B);
  static const background = Color(0xFFF5F6F8);
  static const ink = Color(0xFF202938);
  static const muted = Color(0xFF758092);
  static const green = Color(0xFF28A879);
  static const red = Color(0xFFD94F45);
  static const line = Color(0xFFE9ECF1);
  static const darkLine = Color(0xFF2A3648);
  static const darkBg = Color(0xFF0D1420);
}

class AppTheme {
  static ThemeData get light => _theme(Brightness.light);
  static ThemeData get dark => _theme(Brightness.dark);

  static ThemeData _theme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final surface = isDark ? AppColors.navySoft : Colors.white;
    final onSurface = isDark ? Colors.white : AppColors.ink;
    final divider = isDark ? AppColors.darkLine : AppColors.line;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.orange,
      brightness: brightness,
      primary: isDark ? AppColors.orange : AppColors.navy,
      secondary: AppColors.orange,
      surface: surface,
      onSurface: onSurface,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      dividerColor: divider,
      scaffoldBackgroundColor: isDark ? AppColors.darkBg : AppColors.background,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.darkBg : AppColors.background,
        foregroundColor: onSurface,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: divider.withValues(alpha: isDark ? 0.6 : 0.7)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF202B3A) : Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        hintStyle: TextStyle(
          color: isDark ? Colors.white54 : AppColors.muted,
          fontSize: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.orange, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        elevation: 0,
        indicatorColor: AppColors.orange.withValues(alpha: isDark ? 0.24 : 0.16),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? (isDark ? AppColors.orange : AppColors.navy)
                : AppColors.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            color: states.contains(WidgetState.selected)
                ? onSurface
                : AppColors.muted,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      textTheme: (isDark
              ? Typography.material2021().white
              : Typography.material2021().black)
          .apply(bodyColor: onSurface, displayColor: onSurface),
    );
  }
}
