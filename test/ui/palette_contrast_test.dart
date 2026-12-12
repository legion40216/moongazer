import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/ui/theme/app_theme.dart';

/// WCAG 2 contrast ratio between two opaque colors.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final text = {
    'textPrimary': AppColors.textPrimary,
    'textSecondary': AppColors.textSecondary,
    'textDim': AppColors.textDim,
    'accent': AppColors.accent,
    'accentDim': AppColors.accentDim,
    'apogee': AppColors.apogee,
    'playbackSelected': AppColors.playbackSelected,
    'playbackAccelerated': AppColors.playbackAccelerated,
  };
  final surfaces = {'card': AppColors.card, 'surface': AppColors.surface};

  for (final s in surfaces.entries) {
    for (final t in text.entries) {
      test('${t.key} is readable (AA, 4.5:1) on ${s.key}', () {
        expect(contrast(t.value, s.value), greaterThanOrEqualTo(4.5));
      });
    }
  }

  test('tertiary text is still quieter than secondary, and secondary than primary',
      () {
    final l = AppColors.card;
    expect(contrast(AppColors.textPrimary, l),
        greaterThan(contrast(AppColors.textSecondary, l)));
    expect(contrast(AppColors.textSecondary, l),
        greaterThan(contrast(AppColors.textDim, l)));
  });
}
