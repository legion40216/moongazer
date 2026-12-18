import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/clock/simulation_clock.dart';
import '../theme/app_theme.dart';
import 'date_time_picker.dart';

final _pickedFmt = DateFormat('d MMM yyyy · HH:mm');

/// The date the person picked: its name (the preset's, or "Custom date and
/// time"), the moment in UTC, Clear selection (back to live time) and, once
/// the clock has moved off the pick, Back to selected date.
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

    const green = AppColors.accent;
    final atPick = clock.displayTime.isAtSameMomentAs(picked);
    final title = presetAt(picked.toUtc())?.label ?? 'Custom date and time';

    return Container(
      key: const Key('selectedDateCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.fromLTRB(16, 13, 8, 4),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                // The small caps label every card carries.
                Expanded(
                  child: Text('SELECTED DATE',
                      style: AppTextStyles.label(size: 9).copyWith(
                        letterSpacing: 1.35,
                        color: AppColors.textDim,
                        fontWeight: FontWeight.w700,
                      )),
                ),
                if (atPick)
                  Container(
                    key: const Key('activeTag'),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    // The same shape as the tags on the Viewing card.
                    decoration: BoxDecoration(
                      color: green.withValues(alpha: 0.14),
                      border: Border.all(color: green.withValues(alpha: 0.55)),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text('ACTIVE',
                        style: AppTextStyles.label(size: 9).copyWith(
                            color: green, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(title,
              key: const Key('pickedEventTitle'),
              style: AppTextStyles.heading(size: 18)),
          const SizedBox(height: 3),
          Text('${_pickedFmt.format(picked.toUtc())} UTC',
              key: const Key('pickedDateText'),
              style: AppTextStyles.label(size: 13)
                  .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Divider(height: 1, color: AppColors.separator),
          ),
          Row(
            children: [
              // Only once the clock has moved off the pick.
              if (!atPick)
                TextButton.icon(
                  key: const Key('returnToPicked'),
                  onPressed: onReset,
                  icon: const Icon(Icons.arrow_back, size: 14),
                  label: const Text('Back to selected date'),
                  style: _linkStyle(green),
                ),
              const Spacer(),
              TextButton(
                key: const Key('clearPickedDate'),
                onPressed: onClear,
                style: _linkStyle(green),
                child: const Text('Clear selection'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static ButtonStyle _linkStyle(Color color) => TextButton.styleFrom(
        foregroundColor: color,
        visualDensity: VisualDensity.compact,
        textStyle:
            AppTextStyles.label(size: 11).copyWith(fontWeight: FontWeight.w700),
      );
}
