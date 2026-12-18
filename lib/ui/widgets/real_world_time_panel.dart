import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A simple return-to-live action shown above the time-source controls.
class RealWorldTimePanel extends StatelessWidget {
  final VoidCallback onReturnToLive;

  const RealWorldTimePanel({
    super.key,
    required this.onReturnToLive,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Material(
        color: AppColors.accentFaint,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          key: const Key('return-to-live-time'),
          onTap: onReturnToLive,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(
                color: AppColors.accent.withValues(alpha: .5),
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  size: 20,
                  color: AppColors.accent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Return to live time',
                    style: AppTextStyles.heading(size: 14),
                  ),
                ),
                const Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: AppColors.accentDim,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
