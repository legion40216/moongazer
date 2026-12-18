import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/clock/simulation_clock.dart';
import '../theme/app_theme.dart';
import 'date_time_picker.dart';

final _pickedFmt = DateFormat('d MMM yyyy · HH:mm');

/// The date the person picked: its name (the preset's, or "Custom date and
/// time"), the moment in UTC, a close button that returns to live time, and,
/// once the clock has moved off the pick, Reset, which goes back to it.
///
/// The ACTIVE tag shows only while the clock is exactly on the picked moment.
/// The card is only shown while a date is picked.
class SelectedDateCard extends StatelessWidget {
  final ClockState clock;
  final VoidCallback onClear;
  final VoidCallback onReset;

  const SelectedDateCard({
    super.key,
    required this.clock,
    required this.onClear,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final picked = clock.selectedMoment;
    if (picked == null) return const SizedBox.shrink();

    // Amber marks a picked moment.
    const color = AppColors.playbackSelected;
    final atPick = clock.displayTime.isAtSameMomentAs(picked);
    final title = presetAt(picked.toUtc())?.label ?? 'Custom date and time';

    return Container(
      key: const Key('selectedDateCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: EdgeInsets.fromLTRB(16, 8, 8, atPick ? 12 : 4),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: color.withValues(alpha: 0.8)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    key: const Key('pickedEventTitle'),
                    style: AppTextStyles.heading(size: 18)),
              ),
              if (atPick)
                Container(
                  key: const Key('activeTag'),
                  margin: const EdgeInsets.only(left: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    border: Border.all(color: color),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('ACTIVE',
                      style: AppTextStyles.label(size: 11).copyWith(
                          color: color, fontWeight: FontWeight.w700)),
                ),
              IconButton(
                key: const Key('clearPickedDate'),
                tooltip: 'Back to live time',
                onPressed: onClear,
                icon: const Icon(Icons.close, size: 18),
                color: color,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          Text('${_pickedFmt.format(picked.toUtc())} UTC',
              key: const Key('pickedDateText'),
              style: AppTextStyles.label(size: 13)
                  .copyWith(color: AppColors.textSecondary)),
          // Only once the clock has moved off the pick; right on it there is
          // nothing to go back to.
          if (!atPick) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, right: 8),
              child: Divider(height: 1, color: color.withValues(alpha: 0.4)),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const Key('returnToPicked'),
                onPressed: onReset,
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('Reset'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.accent,
                  textStyle: AppTextStyles.label(size: 13)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
