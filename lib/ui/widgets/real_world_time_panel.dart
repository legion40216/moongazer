import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

final _realTimeDateFmt = DateFormat('d MMM yyyy');
final _realTimeClockFmt = DateFormat('HH:mm:ss');

/// A compact return-to-live action shown beside the time-source controls.
/// It displays the actual device time while the Moon is showing another moment.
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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Return to live time',
                        style: AppTextStyles.heading(size: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_realTimeClockFmt.format(localNow)} · '
                        '${_realTimeDateFmt.format(localNow)}',
                        style: AppTextStyles.label(size: 10),
                      ),
                    ],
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
