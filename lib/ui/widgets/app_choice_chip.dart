import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A choice chip whose selected state is unmistakable: green outline, tinted
/// fill, bold label and a green check. Unselected chips are quiet on purpose.
///
/// Use this for every "pick one of these" row in the sheets so the same
/// control looks the same everywhere. (The Skip Time rate buttons are a
/// different control, a compact blue button group, and keep their own style.)
class AppChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;
  const AppChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: AppTextStyles.label(size: 12).copyWith(
          color: selected ? AppColors.textPrimary : AppColors.textSecondary,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: true,
      checkmarkColor: AppColors.accent,
      backgroundColor: Colors.transparent,
      selectedColor: AppColors.accent.withValues(alpha: .18),
      side: BorderSide(
        color: selected ? AppColors.accent : AppColors.textDim,
        width: selected ? 1.5 : 1,
      ),
    );
  }
}
