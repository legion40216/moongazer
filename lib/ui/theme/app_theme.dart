import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  AppColors._();

  // One cool neutral family (blue-grey on bluish-black) plus the brand green.
  // Rule: neutrals + green for active state + a few functional colors that each
  // mean one thing (apogee, selected/accelerated time, sun, eclipse shadow).
  // Add a color only if it carries a meaning none of these already does.
  // Every text color is at least 4.5:1 against [card] and [surface] (WCAG AA);
  // check new text colors the same way before adding them.
  static const background = Color(0xFF000000); // behind the star field
  static const surface = Color(0xFF0F1628); // sheets and dialogs
  static const card = Color(0xFF0B1020); // cards: bluish black
  static const cardBorder = Color(0xFF1F2A47);

  static const accent = Color(0xFF00FF00); // electric green: brand and active state, 13.8:1
  static const textPrimary = Color(0xFFE6ECF5); // headings and readouts, 15.9:1
  static const textSecondary = Color(0xFFA9B7CE); // descriptions and support, 9.3:1
  static const textDim = Color(0xFF8696B5); // eyebrows, captions, hints, 6.3:1

  static const accentDim = Color(0xFF00B300); // 6.7:1
  static const accentFaint = Color(0xFF0D2620); // tinted fill behind green
  static const dateSelected = accent;
  static const apogee = Color(0xFF6FB1FF); // cool blue: distinct from Earth (sage) and perigee (green)
  // Functional colors: each marks one meaning, so they live here and nowhere else.
  static const playbackSelected = Color(0xFFFFC46B); // manually chosen / frozen moment
  static const playbackAccelerated = Color(0xFF75C9FF); // accelerated (Skip) time
  static const inkOnAccent = Color(0xFF101010); // text on a filled accent chip
  static const sun = Color(0xFFFFD36B);
  static const eclipseShadow = Color(0xFF1A2438); // Earth's shadow on the Moon
  static const moonSurface = Color(0xFFE8E0C8);
  static const moonShadow = Color(0xFF050A15);
  static const moonGlow = Color(0xFFFFFFAA);
}

class AppTextStyles {
  AppTextStyles._();

  /// The smallest text the app draws, before the system font scale is applied.
  /// Anything asked for below this is raised to it, so a label cannot be
  /// written at 8 or 9 and become unreadable. Sizes at or above it are
  /// untouched, so the hierarchy between headings and readouts is unchanged.
  static const double minSize = 11;

  static double _floored(double size) => size < minSize ? minSize : size;

  // Instrument readouts: numbers, distances, dates and times.
  static TextStyle mono({
    double size = 13,
    Color color = AppColors.textPrimary,
    FontWeight weight = FontWeight.w400,
  }) => GoogleFonts.spaceMono(
        fontSize: _floored(size),
        color: color,
        fontWeight: weight,
      );

  // Supporting labels and descriptions.
  static TextStyle label({double size = 11}) => GoogleFonts.inter(
        fontSize: _floored(size),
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
        fontSize: _floored(size),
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
