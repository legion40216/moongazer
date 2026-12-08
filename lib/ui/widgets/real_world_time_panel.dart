import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

final _realTimeDateFmt = DateFormat('d MMM yyyy');
final _realTimeClockFmt = DateFormat('HH:mm:ss');

/// A reference to device time while the astronomy clock is away from live
/// time. Tapping it resets the simulation to the current real-world time.
class RealWorldTimePanel extends StatelessWidget {
  final DateTime now;
  final VoidCallback onReturnToLive;

  const RealWorldTimePanel({
    super.key,
    required this.now,
    required this.onReturnToLive,
  });

  @override
  Widget build(BuildContext context) {
    final localNow = now.toLocal();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('return-to-live-time'),
        onTap: onReturnToLive,
        borderRadius: BorderRadius.circular(5),
        child: Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.card.withValues(alpha: 0.72),
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'REAL-WORLD TIME',
                style: AppTextStyles.label(size: 9).copyWith(
                  color: AppColors.textSecondary.withValues(alpha: 0.85),
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                'LIVE',
                style: AppTextStyles.label(size: 9).copyWith(
                  color: AppColors.accentDim,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _realTimeClockFmt.format(localNow),
                style: AppTextStyles.value(size: 16).copyWith(
                  color: AppColors.textPrimary.withValues(alpha: 0.9),
                ),
              ),
              Text(
                _realTimeDateFmt.format(localNow),
                style: AppTextStyles.label(size: 11).copyWith(
                  color: AppColors.textSecondary.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'TAP TO RETURN TO LIVE  →',
              style: AppTextStyles.label(size: 9).copyWith(
                color: AppColors.accentDim,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.35,
              ),
            ),
          ),
        ],
      ),
        ),
      ),
    );
  }
}
