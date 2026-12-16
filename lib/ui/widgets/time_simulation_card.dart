import 'package:flutter/material.dart';

import '../../core/clock/simulation_clock.dart';
import '../theme/app_theme.dart';

/// "-6h" … "+6h" as shown beside the slider; zero reads "0h".
String formatTimeOffset(Duration offset) {
  if (offset == Duration.zero) return '0h';
  final sign = offset.isNegative ? '-' : '+';
  final total = offset.abs().inMinutes;
  final h = total ~/ 60;
  final m = total % 60;
  if (h == 0) return '$sign${m}m';
  return m == 0 ? '$sign${h}h' : '$sign${h}h ${m}m';
}

/// The controls for time: WHICH moment (the adjustment slider) and HOW FAST
/// it runs (Standard, or a Skip time speed).
///
/// What the time is right now is the Viewing card's job, not this card's, so
/// a picked date can show it without Skip time being involved. Standard is a
/// playback speed: it keeps the moment on screen and runs it at 1x, and it is
/// not a way back to live time. Stop, which rolls a Skip session back, stays
/// on the bottom bar. Reset puts the controls back (offset zero, Standard
/// speed) without leaving a picked date or going back to live time.
class TimeSimulationCard extends StatelessWidget {
  final ClockState clock;
  final ValueChanged<Duration> onOffsetChanged;
  final ValueChanged<AccelerationRate> onSpeed;
  final VoidCallback onReset;

  const TimeSimulationCard({
    super.key,
    required this.clock,
    required this.onOffsetChanged,
    required this.onSpeed,
    required this.onReset,
  });

  /// The Skip Time speeds, slowest first. Standard is the normal pace and is
  /// offered on its own, above these.
  static final skipRates =
      AccelerationRate.values.where((r) => r != AccelerationRate.real).toList();

  static const _accelColor = AppColors.playbackAccelerated;

  Widget _adjustment(BuildContext context) {
    final offset = clock.offset;
    final shifted = offset != Duration.zero;
    final baseLabel = clock.isPinned
        ? 'From picked'
        : clock.hasAcceleration
            ? 'From run start'
            : 'Now';
    final caption = clock.isPinned
        ? 'Shifts from your picked date'
        : clock.hasAcceleration
            ? 'Shifts the running time'
            : 'Moves the Moon, not your device clock';
    final limit = kMaxTimeOffset.inHours;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Time adjustment', style: AppTextStyles.heading(size: 16)),
            Text(
              formatTimeOffset(offset),
              key: const Key('timeOffsetValue'),
              style: AppTextStyles.value(size: 14).copyWith(
                color: shifted ? AppColors.accent : AppColors.textDim,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(caption,
            key: const Key('timeOffsetCaption'),
            style: AppTextStyles.label(size: 12)
                .copyWith(color: AppColors.textDim)),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: AppColors.accent,
            inactiveTrackColor: AppColors.cardBorder,
            thumbColor: AppColors.accent,
            overlayColor: AppColors.accent.withValues(alpha: 0.12),
            trackHeight: 4,
            // Zero sits in the middle; the "Now" label below marks it.
            activeTickMarkColor: Colors.transparent,
            inactiveTickMarkColor: Colors.transparent,
          ),
          child: Slider(
            key: const Key('timeOffsetSlider'),
            min: -kMaxTimeOffset.inMinutes.toDouble(),
            max: kMaxTimeOffset.inMinutes.toDouble(),
            divisions: kMaxTimeOffset.inMinutes * 2 ~/ 5,
            value: offset.inMinutes.toDouble(),
            onChanged: (v) => onOffsetChanged(Duration(minutes: v.round())),
          ),
        ),
        Row(
          children: [
            Text('−$limit hours', style: AppTextStyles.label(size: 12)),
            // Tapping the centre label brings the slider back to it.
            Expanded(
              child: Center(
                child: InkWell(
                  key: const Key('timeOffsetNow'),
                  onTap: shifted ? () => onOffsetChanged(Duration.zero) : null,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Text(baseLabel,
                        style: AppTextStyles.label(size: 12).copyWith(
                          color:
                              shifted ? AppColors.accent : AppColors.textDim,
                          fontWeight: FontWeight.w700,
                        )),
                  ),
                ),
              ),
            ),
            Text('+$limit hours', style: AppTextStyles.label(size: 12)),
          ],
        ),
      ],
    );
  }

  Widget _speedButton(AccelerationRate rate) {
    final standard = rate == AccelerationRate.real;
    final selected =
        standard ? clock.isStandardSpeed : clock.isFast && clock.rate == rate;
    final label = standard ? 'Standard' : rate.label;
    const radius = BorderRadius.all(Radius.circular(10));
    return Semantics(
      button: true,
      selected: selected,
      label: standard ? 'Standard speed' : 'Skip time at ${rate.label}',
      excludeSemantics: true,
      child: Material(
        color:
            selected ? _accelColor.withValues(alpha: 0.18) : AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? _accelColor : AppColors.cardBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          key: Key('rate-${rate.name}'),
          borderRadius: radius,
          // One tap picks the speed and runs it. Standard keeps the moment
          // and plays it at 1x; the others start Skip time, and the bottom
          // bar's Skip button turns into Stop because it follows the clock.
          onTap: () => onSpeed(rate),
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                label,
                style: AppTextStyles.label(size: 13).copyWith(
                  color: selected
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _skipPanel() {
    final rates = skipRates;
    final status = !clock.isFast
        ? 'Off'
        : clock.isAccelerationPaused
            ? 'Paused'
            : 'Running';
    final statusColor = clock.isFast ? _accelColor : AppColors.textSecondary;

    return Container(
      key: const Key('skipTimePanel'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Skip time', style: AppTextStyles.heading(size: 16)),
              Container(
                key: const Key('skipStatus'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: clock.isFast
                      ? _accelColor.withValues(alpha: 0.14)
                      : AppColors.cardBorder,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(status,
                    style: AppTextStyles.label(size: 11).copyWith(
                        color: statusColor, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text('Speed', style: AppTextStyles.label(size: 12)),
          const SizedBox(height: 8),
          // Standard on its own, first: it is the pace every date runs at
          // until a faster one is chosen.
          _speedButton(AccelerationRate.real),
          const SizedBox(height: 8),
          // Two to a row: four across would crush the labels on a phone.
          for (var i = 0; i < rates.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _speedButton(rates[i])),
                const SizedBox(width: 8),
                Expanded(
                  child: i + 1 < rates.length
                      ? _speedButton(rates[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('timeOffsetCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 16),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // A fixed height, so Reset appearing never moves what is below.
          SizedBox(
            height: 32,
            child: Row(
              children: [
                Text('TIME SIMULATION',
                    style: AppTextStyles.heading(size: 13)
                        .copyWith(letterSpacing: 0.6)),
                const Spacer(),
                // Only when something differs from the defaults.
                if (clock.hasOffset || clock.isFast)
                  TextButton.icon(
                    key: const Key('timeSimulationReset'),
                    onPressed: onReset,
                    icon: const Icon(Icons.restart_alt, size: 18),
                    label: const Text('Reset'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.accent,
                      visualDensity: VisualDensity.compact,
                      textStyle: AppTextStyles.label(size: 13)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _adjustment(context),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),
          _skipPanel(),
          const SizedBox(height: 12),
          Text(
            'The slider changes the selected time. The speed control '
            'decides how fast it advances.',
            style: AppTextStyles.label(size: 12)
                .copyWith(color: AppColors.textDim, height: 1.4),
          ),
        ],
      ),
    );
  }
}
