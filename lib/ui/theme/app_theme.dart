import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  AppColors._();

  // MoonGazer's original retro identity, with only three text/accent colors.
  static const background = Color(0xFF000000);
  static const surface = Color(0xFF0A0F0A);
  static const card = Color(0xFF080D08);
  static const cardBorder = Color(0xFF1A2A1A);

  static const accent = Color(0xFF00FF00); // electric green: brand and active state
  static const textPrimary = Color(0xFFE4EBDD); // soft off-white: primary reading
  static const textSecondary = Color(0xFF91A58A); // muted sage: labels and support

  // Kept as restrained structural/functional tokens used by existing widgets.
  static const accentDim = Color(0xFF00AA00);
  static const accentFaint = Color(0xFF102010);
  static const textDim = Color(0xFF335533);
  static const dateSelected = accent;
  static const apogee = Color(0xFF6FB1FF); // cool blue: distinct from Earth (sage) and perigee (green)
  // Functional colors: each marks one meaning, so they live here and nowhere else.
  static const playbackSelected = Color(0xFFFFC46B); // manually chosen / frozen moment
  static const playbackAccelerated = Color(0xFF75C9FF); // accelerated (Skip) time
  static const inkOnAccent = Color(0xFF101010); // text on a filled accent chip
  static const sun = Color(0xFFFFD36B);
  static const eclipseShadow = Color(0xFF1B261B); // Earth's shadow on the Moon
  static const moonSurface = Color(0xFFE8E0C8);
  static const moonShadow = Color(0xFF050A15);
  static const moonGlow = Color(0xFFFFFFAA);
}

class AppTextStyles {
  AppTextStyles._();

  // Instrument readouts: numbers, distances, dates and times.
  static TextStyle mono({
    double size = 13,
    Color color = AppColors.textPrimary,
    FontWeight weight = FontWeight.w400,
  }) => GoogleFonts.spaceMono(
        fontSize: size,
        color: color,
        fontWeight: weight,
      );

  // Supporting labels and descriptions.
  static TextStyle label({double size = 11}) => GoogleFonts.inter(
        fontSize: size,
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w500,
      );

  static TextStyle value({double size = 13}) => mono(
        size: size,
        color: AppColors.textPrimary,
        weight: FontWeight.w600,
      );

  // Section and phase headings.
  static TextStyle heading({double size = 15}) => GoogleFonts.manrope(
        fontSize: size,
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w700,
        height: 1.2,
      );

  static TextStyle hero({double size = 22}) => mono(
        size: size,
        color: AppColors.accent,
        weight: FontWeight.w700,
      );

  static TextStyle cardValue({double size = 13}) => value(size: size);
  static TextStyle cardEmphasis({double size = 22}) => hero(size: size);
}

class AppTheme {
  AppTheme._();

  static ThemeData get dark {
    final base = ThemeData.dark();
    return base.copyWith(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accent,
        secondary: AppColors.textSecondary,
        surface: AppColors.surface,
      ),
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      cardTheme: const CardThemeData(
        color: AppColors.card,
        margin: EdgeInsets.zero,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.cardBorder,
        thickness: 1,
      ),
      iconTheme: const IconThemeData(color: AppColors.accent),
    );
  }
}
