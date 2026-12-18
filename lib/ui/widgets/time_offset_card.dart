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

/// Shifts live time a few hours either way ("what will the Moon look like
/// later tonight?"). The shift is a property of live time, not a clock mode,
/// so it is only available while the clock is following the real clock (or
/// is paused on it); it shifts a picked date or a running Skip Time too.
///
/// The card only explores past and future times. The real time, and the way
/// back to it, belong to the REAL-WORLD TIME panel above the Moon: there is no
/// second reset control here. The card is a fixed height whatever the offset
/// is, so nothing around it moves while the slider is being dragged. The
/// nudge buttons share one row (1h at the edges, 5m in the middle) to keep
/// the card short.
class TimeOffsetCard extends StatelessWidget {
  final Duration offset;

  final bool enabled;

  /// What the shift is measured from, in words; null for live time.
  final String? caption;

  /// The centre mark of the slider: what a tap on it returns to.
  final String baseLabel;
  final ValueChanged<Duration> onChanged;
  final ValueChanged<Duration> onNudge;

  const TimeOffsetCard({
    super.key,
    required this.offset,
    required this.enabled,
    this.caption,
    this.baseLabel = 'NOW',
    required this.onChanged,
    required this.onNudge,
  });

  static const _step = Duration(hours: 1);
  static const _fineStep = Duration(minutes: 5);

  @override
  Widget build(BuildContext context) {
    final active = offset != Duration.zero;
    final accent = enabled ? AppColors.accent : AppColors.textDim;
    final canBack = enabled && offset > -kMaxTimeOffset;
    final canForward = enabled && offset < kMaxTimeOffset;

    final captionText = caption ??
        (enabled
            ? 'Moves the Moon, not your device clock'
            : 'Available on live time only');

    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Container(
        key: const Key('timeOffsetCard'),
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        decoration: BoxDecoration(
          color: AppColors.card,
          border: Border.all(
            color: active && enabled
                ? AppColors.accent.withValues(alpha: 0.55)
                : AppColors.cardBorder,
          ),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('TIME SOURCE',
                    style: AppTextStyles.heading(size: 11).copyWith(
                      color: AppColors.textPrimary,
                      letterSpacing: 0.6,
                    )),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('TIME OFFSET',
                        style: AppTextStyles.label(size: 9)),
                    const SizedBox(width: 8),
                    Text(
                      formatTimeOffset(offset),
                      key: const Key('timeOffsetValue'),
                      style: AppTextStyles.value(size: 13).copyWith(
                        color: active ? accent : AppColors.textDim,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(captionText,
                key: const Key('timeOffsetCaption'),
                style: AppTextStyles.label(size: 9)
                    .copyWith(color: AppColors.textDim)),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: accent,
                inactiveTrackColor: AppColors.cardBorder,
                thumbColor: accent,
                overlayColor: accent.withValues(alpha: 0.12),
                trackHeight: 3,
                // Zero sits in the middle; a tick there is enough.
                activeTickMarkColor: Colors.transparent,
                inactiveTickMarkColor: Colors.transparent,
              ),
              child: Slider(
                key: const Key('timeOffsetSlider'),
                min: -kMaxTimeOffset.inMinutes.toDouble(),
                max: kMaxTimeOffset.inMinutes.toDouble(),
                divisions: kMaxTimeOffset.inMinutes * 2 ~/ 5,
                value: offset.inMinutes.toDouble(),
                onChanged: enabled
                    ? (v) => onChanged(Duration(minutes: v.round()))
                    : null,
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: _endLabel('-6h', 'PAST', CrossAxisAlignment.start)),
                // Tapping the centre mark brings the slider back to it.
                InkWell(
                  key: const Key('timeOffsetNow'),
                  onTap: enabled && active
                      ? () => onChanged(Duration.zero)
                      : null,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Text(baseLabel,
                        style: AppTextStyles.label(size: 9).copyWith(
                          color: active ? AppColors.accent : accent,
                          fontWeight: FontWeight.w700,
                        )),
                  ),
                ),
                Expanded(
                    child: _endLabel('+6h', 'FUTURE', CrossAxisAlignment.end)),
              ],
            ),
            const SizedBox(height: 4),
            // One row: the 1h steps stay at the edges, the 5m steps sit
            // together in the middle, under the NOW mark.
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _NudgeButton(
                  key: const Key('timeOffsetBack'),
                  label: '← 1h',
                  onTap: canBack ? () => onNudge(-_step) : null,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _NudgeButton(
                      key: const Key('timeOffsetBack5m'),
                      label: '← 5m',
                      onTap: canBack ? () => onNudge(-_fineStep) : null,
                    ),
                    const SizedBox(width: 6),
                    _NudgeButton(
                      key: const Key('timeOffsetForward5m'),
                      label: '5m →',
                      onTap: canForward ? () => onNudge(_fineStep) : null,
                    ),
                  ],
                ),
                _NudgeButton(
                  key: const Key('timeOffsetForward'),
                  label: '1h →',
                  onTap: canForward ? () => onNudge(_step) : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Widget _endLabel(String hours, String side, CrossAxisAlignment align) => Column(
      crossAxisAlignment: align,
      children: [
        Text(hours,
            style: AppTextStyles.label(size: 9)
                .copyWith(color: AppColors.textSecondary)),
        Text(side,
            style: AppTextStyles.label(size: 8)
                .copyWith(color: AppColors.textDim)),
      ],
    );

class _NudgeButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _NudgeButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accent,
        disabledForegroundColor: AppColors.textDim,
        minimumSize: const Size(56, 32),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: BorderSide(
          color: onTap == null ? AppColors.cardBorder : AppColors.accentDim,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      ),
      child: Text(label, style: AppTextStyles.label(size: 11)),
    );
  }
}
