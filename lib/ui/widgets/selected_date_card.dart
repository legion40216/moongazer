import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/clock/simulation_clock.dart';
import '../theme/app_theme.dart';
import 'date_time_picker.dart';

final _pickedFmt = DateFormat('EEE, d MMM yyyy · HH:mm');

/// The date the person picked: what it is, its name when it is a preset such
/// as an eclipse, the way back to it once the clock has moved on, and a close
/// button that returns to live time.
///
/// What the Moon is showing now is the Viewing card's job. This card is only
/// shown while a date is picked.
class SelectedDateCard extends StatelessWidget {
  final ClockState clock;
  final VoidCallback onClear;
  final VoidCallback onBackToSelected;

  const SelectedDateCard({
    super.key,
    required this.clock,
    required this.onClear,
    required this.onBackToSelected,
  });

  @override
  Widget build(BuildContext context) {
    final picked = clock.selectedMoment;
    if (picked == null) return const SizedBox.shrink();

    // Amber marks a picked moment.
    const color = AppColors.playbackSelected;
    final atPick = clock.displayTime.isAtSameMomentAs(picked);
    // A preset's name stays while stopped on that exact moment, and goes once
    // simulated time moves.
    final eventTitle = atPick && !clock.isSkipping && !clock.isLivePlayback
        ? presetAt(picked.toUtc())?.label
        : null;

    return Container(
      key: const Key('selectedDateCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: color.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('SELECTED DATE',
                    style: AppTextStyles.heading(size: 13)
                        .copyWith(color: color, letterSpacing: 0.6)),
              ),
              IconButton(
                key: const Key('clearPickedDate'),
                tooltip: 'Back to live time',
                onPressed: onClear,
                icon: const Icon(Icons.close, size: 18),
                color: AppColors.textSecondary,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (eventTitle != null) ...[
            Text(eventTitle,
                key: const Key('pickedEventTitle'),
                style: AppTextStyles.heading(size: 14)
                    .copyWith(color: AppColors.accent)),
            const SizedBox(height: 4),
          ],
          Text('Picked: ${_pickedFmt.format(picked.toLocal())}',
              key: const Key('pickedDateText'),
              style: AppTextStyles.label(size: 12).copyWith(color: color)),
          // Only once the clock has moved away from the picked moment.
          if (!atPick)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextButton(
                  onPressed: onBackToSelected,
                  style: TextButton.styleFrom(
                    foregroundColor: color,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Back to selected date'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
