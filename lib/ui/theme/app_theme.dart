import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shared design tokens. The original electric green remains the brand accent;
/// softer greens are derived accents for a calmer, more readable hierarchy.
class AppColors {
  AppColors._();

  static const background = Color(0xFF050906);
  static const surface = Color(0xFF0A110C);
  static const card = Color(0xFF0D1710);
  static const cardElevated = Color(0xFF111D14);
  static const cardBorder = Color(0xFF26382A);

  static const accent = Color(0xFF00FF00); // original MoonGazer green
  static const accentDim = Color(0xFF79B879);
  static const accentSoft = Color(0xFFB8E986); // softened green, not a new brand color
  static const accentFaint = Color(0xFF142719);
  static const dateSelected = Color(0xFFFFB85C);

  static const textPrimary = Color(0xFFE7EDE5);
  static const textBright = Color(0xFFF1F5EF);
  static const textSecondary = Color(0xFF9AAE98);
  static const textDim = Color(0xFF647765);

  static const moonSurface = Color(0xFFE8E0C8);
  static const moonShadow = Color(0xFF050A15);
  static const moonGlow = Color(0xFFFFFFAA);
}

class AppTextStyles {
  AppTextStyles._();

  // Numeric readouts retain MoonGazer's technical / instrument character.
  static TextStyle mono({
    double size = 13,
    Color color = AppColors.textPrimary,
    FontWeight weight = FontWeight.w400,
  }) =>
      GoogleFonts.spaceMono(
        fontSize: size,
        color: color,
        fontWeight: weight,
      );

  // Labels and headings use a cleaner humanist sans-serif for faster scanning.
  static TextStyle label({double size = 11}) => GoogleFonts.inter(
        fontSize: size,
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w500,
      );

  static TextStyle value({double size = 13}) => mono(
        size: size,
        color: AppColors.accentSoft,
        weight: FontWeight.w700,
      );

  static TextStyle heading({double size = 15}) => GoogleFonts.manrope(
        fontSize: size,
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w700,
        height: 1.2,
      );

  static TextStyle hero({double size = 22}) => mono(
        size: size,
        color: AppColors.accentSoft,
        weight: FontWeight.w700,
      );

  static TextStyle cardValue({double size = 13}) => mono(
        size: size,
        color: AppColors.textBright,
        weight: FontWeight.w500,
      );

  static TextStyle cardEmphasis({double size = 22}) => mono(
        size: size,
        color: AppColors.accentSoft,
        weight: FontWeight.w700,
      );
}

class AppTheme {
  AppTheme._();

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    final textTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accent,
        onPrimary: Color(0xFF061006),
        secondary: AppColors.accentSoft,
        onSecondary: Color(0xFF10180F),
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        titleTextStyle: headingStyle,
      ),
      cardTheme: CardThemeData(
        color: AppColors.card,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.cardBorder,
        thickness: 1,
      ),
      iconTheme: const IconThemeData(color: AppColors.accentDim),
      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.accentDim,
        inactiveTrackColor: AppColors.cardBorder,
        thumbColor: AppColors.accentSoft,
        overlayColor: AppColors.accent.withValues(alpha: .12),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.cardElevated,
        labelStyle: labelStyle,
        hintStyle: labelStyle.copyWith(color: AppColors.textDim),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.accentDim),
        ),
      ),
    );
  }

  static TextStyle get headingStyle => GoogleFonts.manrope(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w700,
      );

  static TextStyle get labelStyle => GoogleFonts.inter(
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w500,
      );
}
