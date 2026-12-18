import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/clock/simulation_clock.dart';
import '../theme/app_theme.dart';
import 'date_time_picker.dart';

// Amber marks a picked moment; blue marks accelerated time.
const _selectedColor = AppColors.playbackSelected;
const _accelColor = AppColors.playbackAccelerated;

final _pickedFmt = DateFormat('EEE, d MMM yyyy · HH:mm');

/// One time modifier: a titled card with a state tag and a ✕ that switches
/// just that modifier off. Each card only describes its own setting; the
/// moment the Moon is shown for is read from the VIEWING card.
class _ModifierCard extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String tag;
  final Key clearKey;
  final String clearLabel;
  final VoidCallback onClear;
  final List<Widget> children;

  const _ModifierCard({
    super.key,
    required this.color,
    required this.icon,
    required this.title,
    required this.tag,
    required this.clearKey,
    required this.clearLabel,
    required this.onClear,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        border: Border.all(color: color.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: AppTextStyles.heading(size: 11).copyWith(
                      color: color,
                      letterSpacing: 0.6,
                    )),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  border: Border.all(color: color.withValues(alpha: 0.55)),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(tag,
                    style: AppTextStyles.label(size: 9)
                        .copyWith(color: color, fontWeight: FontWeight.w700)),
              ),
              IconButton(
                key: clearKey,
                tooltip: clearLabel,
                onPressed: onClear,
                icon: const Icon(Icons.close, size: 18),
                color: AppColors.textSecondary,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// The date the person picked, and the way back to it once time has moved on.
/// The ✕ leaves the picked date for live time.
class PickedDateCard extends StatelessWidget {
  final ClockState clock;
  final VoidCallback onClear;
  final VoidCallback onBackToSelected;

  const PickedDateCard({
    super.key,
    required this.clock,
    required this.onClear,
    required this.onBackToSelected,
  });

  @override
  Widget build(BuildContext context) {
    final picked = clock.selectedMoment;
    if (picked == null) return const SizedBox.shrink();
    final atPick = clock.displayTime.isAtSameMomentAs(picked);
    // The preset's name stays while stopped on that exact moment, and
    // disappears once simulated time moves.
    final eventTitle = atPick && !clock.isSkipping && !clock.isLivePlayback
        ? presetAt(picked.toUtc())?.label
        : null;

    return _ModifierCard(
      key: const ValueKey('picked-date-card'),
      color: _selectedColor,
      icon: Icons.event_available_outlined,
      title: 'CUSTOM DATE & TIME',
      tag: 'SELECTED',
      clearKey: const Key('clearPickedDate'),
      clearLabel: 'Back to live time',
      onClear: onClear,
      children: [
        if (eventTitle != null) ...[
          const SizedBox(height: 6),
          Text(eventTitle,
              style: AppTextStyles.heading(size: 13)
                  .copyWith(color: AppColors.accent)),
        ],
        const SizedBox(height: 6),
        Text(_pickedFmt.format(picked.toLocal()),
            key: const Key('pickedDateText'),
            style: AppTextStyles.value()),
        // Only once the clock has moved away from the picked moment.
        if (!atPick) ...[
          const SizedBox(height: 6),
          const Divider(height: 1),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onBackToSelected,
              style: TextButton.styleFrom(
                foregroundColor: _selectedColor,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Back to selected date'),
            ),
          ),
        ],
      ],
    );
  }
}

/// Skip Time: how fast time runs. The ✕ stops it.
class SkipTimeCard extends StatelessWidget {
  final ClockState clock;
  final ValueChanged<AccelerationRate> onChangeRate;
  final VoidCallback onStop;

  const SkipTimeCard({
    super.key,
    required this.clock,
    required this.onChangeRate,
    required this.onStop,
  });

  // The Skip Time speeds. "1x" is the normal pace, not a Skip speed.
  static final _skipRates =
      AccelerationRate.values.where((r) => r != AccelerationRate.real).toList();

  Widget _rateChip(AccelerationRate r) {
    final selected = r == clock.rate;
    return Expanded(
      child: Padding(
        padding: EdgeInsets.only(right: r == _skipRates.last ? 0 : 6),
        child: ChoiceChip(
          label: SizedBox(
            width: double.infinity,
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(r.label)),
          ),
          selected: selected,
          onSelected: (_) => onChangeRate(r),
          showCheckmark: false,
          labelPadding: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          labelStyle: AppTextStyles.label(size: 10).copyWith(
            color: selected ? AppColors.inkOnAccent : _accelColor,
            fontWeight: FontWeight.w700,
          ),
          selectedColor: _accelColor,
          backgroundColor: _accelColor.withValues(alpha: 0.08),
          side: BorderSide(
              color: _accelColor.withValues(alpha: selected ? 1 : 0.35)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ModifierCard(
      key: const ValueKey('skip-time-card'),
      color: _accelColor,
      icon: Icons.fast_forward,
      title: 'TIME ACCELERATION',
      tag: clock.isAccelerationPaused ? 'PAUSED' : 'ACCELERATING',
      clearKey: const Key('stopSkipTime'),
      clearLabel: 'Stop Skip Time',
      onClear: onStop,
      children: [
        const SizedBox(height: 8),
        Text('SPEED',
            style: AppTextStyles.label(size: 9).copyWith(
              color: _accelColor,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            )),
        const SizedBox(height: 6),
        Row(children: [for (final r in _skipRates) _rateChip(r)]),
      ],
    );
  }
}
