import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The centred green link at the foot of a card.
class CardLink extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const CardLink({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(foregroundColor: AppColors.accent),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: AppTextStyles.label(size: 12).copyWith(
                    color: AppColors.accent, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.arrow_forward_rounded, size: 16),
          ],
        ),
      ),
    );
  }
}
