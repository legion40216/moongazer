import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/clock/simulation_clock.dart';
import '../theme/app_theme.dart';
import 'date_time_picker.dart';

// Amber marks a picked moment; blue marks accelerated time; green is live time.
const _selectedColor = AppColors.playbackSelected;
const _accelColor = AppColors.playbackAccelerated;

final _localFmt = DateFormat('HH:mm:ss  d MMM yyyy');
final _utcFmt = DateFormat('HH:mm  d MMM yyyy');
final _pickedFmt = DateFormat('EEE, d MMM yyyy · HH:mm');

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

/// Everything about the time on screen, in one card.
///
/// The slider changes WHICH moment is shown (a shift from now, the picked
/// date, or where Skip Time began); the speed slider decides HOW FAST time
/// advances while Skip Time runs. The card also reads out the moment the Moon
/// is shown for (hidden on plain live time, where the top strip says it) and
/// tags every active change: SELECTED, OFFSET, ACCELERATING, PAUSED, PLAYING.
///
/// The slider sits at the top of the card and the readout, picked date and
/// speed are added below it, so nothing moves under a finger that is dragging.
class TimeSimulationCard extends StatelessWidget {
  final ClockState clock;
  final DateTime viewing;
  final ValueChanged<Duration> onOffsetChanged;
  final ValueChanged<Duration> onNudge;
  final ValueChanged<AccelerationRate> onChangeRate;
  final VoidCallback onStopSkip;
  final VoidCallback onClearPickedDate;
  final VoidCallback onBackToSelected;

  const TimeSimulationCard({
    super.key,
    required this.clock,
    required this.viewing,
    required this.onOffsetChanged,
    required this.onNudge,
    required this.onChangeRate,
    required this.onStopSkip,
    required this.onClearPickedDate,
    required this.onBackToSelected,
  });

  static const _step = Duration(hours: 1);
  static const _fineStep = Duration(minutes: 5);

  /// The Skip Time speeds, slowest first. "1x" is the normal pace, not a
  /// Skip speed.
  static final skipRates =
      AccelerationRate.values.where((r) => r != AccelerationRate.real).toList();

  Widget _badge(String text, Color color) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          border: Border.all(color: color.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(text,
            style: AppTextStyles.label(size: 9)
                .copyWith(color: color, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final isLive = clock.isLive;
    final isIdle = isLive && !clock.hasOffset;
    final offset = clock.offset;
    final shifted = offset != Duration.zero;
    // Keep accelerated time blue while it is running or paused.
    final clockColor = (isLive || clock.isLivePaused || clock.isLivePlayback)
        ? AppColors.accent
        : (clock.hasAcceleration ? _accelColor : _selectedColor);
    final picked = clock.selectedMoment;
    final atPick = picked != null && clock.displayTime.isAtSameMomentAs(picked);
    // The preset's name stays while stopped on that exact moment, and
    // disappears once simulated time moves.
    final eventTitle = picked != null &&
            atPick &&
            !clock.isSkipping &&
            !clock.isLivePlayback
        ? presetAt(picked.toUtc())?.label
        : null;

    final baseLabel = clock.isPinned
        ? 'FROM PICKED'
        : clock.hasAcceleration
            ? 'FROM RUN START'
            : 'NOW';
    final caption = clock.isPinned
        ? 'Shifts from your picked date'
        : clock.hasAcceleration
            ? 'Shifts the running time'
            : 'Moves the Moon, not your device clock';

    return Container(
      key: const Key('timeOffsetCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(
          color: isIdle
              ? AppColors.cardBorder
              : clockColor.withValues(alpha: 0.55),
        ),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header and tags ─────────────────────────────────────────────
          // A fixed height, so a tag appearing never moves the slider below.
          SizedBox(
            height: 26,
            child: Row(
            children: [
              Expanded(
                child: Text('TIME SIMULATION',
                    style: AppTextStyles.heading(size: 11).copyWith(
                      color: AppColors.textPrimary,
                      letterSpacing: 0.6,
                    )),
              ),
              // Each fact gets its own tag, so a chosen date stays marked
              // as SELECTED while time runs or is paused.
              if ((isLive || clock.isLivePlayback || clock.isLivePaused) &&
                  shifted)
                _badge('OFFSET', AppColors.accent),
              if (clock.isPinned) _badge('SELECTED', _selectedColor),
              if (clock.hasAcceleration)
                _badge(clock.isAccelerationPaused ? 'PAUSED' : 'ACCELERATING',
                    _accelColor),
              if (clock.isLivePlayback) _badge('PLAYING', AppColors.accent),
              if (clock.isLivePaused && !clock.hasAcceleration)
                _badge('PAUSED', AppColors.accent),
            ],
          ),
          ),

          // ── Explore time: which moment ──────────────────────────────────
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('TIME OFFSET', style: AppTextStyles.label(size: 9)),
              Text(
                formatTimeOffset(offset),
                key: const Key('timeOffsetValue'),
                style: AppTextStyles.value(size: 13).copyWith(
                  color: shifted ? AppColors.accent : AppColors.textDim,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(caption,
              key: const Key('timeOffsetCaption'),
              style: AppTextStyles.label(size: 9)
                  .copyWith(color: AppColors.textDim)),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.accent,
              inactiveTrackColor: AppColors.cardBorder,
              thumbColor: AppColors.accent,
              overlayColor: AppColors.accent.withValues(alpha: 0.12),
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
              onChanged: (v) => onOffsetChanged(Duration(minutes: v.round())),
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
                onTap: shifted ? () => onOffsetChanged(Duration.zero) : null,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Text(baseLabel,
                      style: AppTextStyles.label(size: 9).copyWith(
                        color: shifted
                            ? AppColors.accent
                            : AppColors.textSecondary,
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
          // together in the middle, under the centre mark.
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _NudgeButton(
                key: const Key('timeOffsetBack'),
                label: '← 1h',
                onTap: offset > -kMaxTimeOffset ? () => onNudge(-_step) : null,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _NudgeButton(
                    key: const Key('timeOffsetBack5m'),
                    label: '← 5m',
                    onTap: offset > -kMaxTimeOffset
                        ? () => onNudge(-_fineStep)
                        : null,
                  ),
                  const SizedBox(width: 6),
                  _NudgeButton(
                    key: const Key('timeOffsetForward5m'),
                    label: '5m →',
                    onTap: offset < kMaxTimeOffset
                        ? () => onNudge(_fineStep)
                        : null,
                  ),
                ],
              ),
              _NudgeButton(
                key: const Key('timeOffsetForward'),
                label: '1h →',
                onTap: offset < kMaxTimeOffset ? () => onNudge(_step) : null,
              ),
            ],
          ),

          // ── The moment on screen, under the slider so it never moves it ──
          if (!isIdle) ...[
            const SizedBox(height: 4),
            const Divider(height: 1),
            if (eventTitle != null) ...[
              const SizedBox(height: 8),
              Text(eventTitle,
                  style: AppTextStyles.heading(size: 13)
                      .copyWith(color: AppColors.accent)),
            ],
            const SizedBox(height: 8),
            Text('Local time:', style: AppTextStyles.label()),
            const SizedBox(height: 3),
            Text(_localFmt.format(viewing.toLocal()),
                style:
                    AppTextStyles.hero(size: 17).copyWith(color: clockColor)),
            const SizedBox(height: 8),
            Text('Universal time (GMT):', style: AppTextStyles.label()),
            const SizedBox(height: 2),
            Text('${_utcFmt.format(viewing.toUtc())} UTC',
                style: AppTextStyles.value()),
          ],

          // ── The picked date ─────────────────────────────────────────────
          if (picked != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text('Picked: ${_pickedFmt.format(picked.toLocal())}',
                      key: const Key('pickedDateText'),
                      style: AppTextStyles.label()
                          .copyWith(color: _selectedColor)),
                ),
                IconButton(
                  key: const Key('clearPickedDate'),
                  tooltip: 'Back to live time',
                  onPressed: onClearPickedDate,
                  icon: const Icon(Icons.close, size: 18),
                  color: AppColors.textSecondary,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            // Only once the clock has moved away from the picked moment.
            if (!atPick)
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

          // ── Simulation speed: how fast, while Skip Time runs ───────────
          if (clock.isFast) ...[
            const SizedBox(height: 4),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Row(
              children: [
                Text('SIMULATION SPEED',
                    style: AppTextStyles.label(size: 9).copyWith(
                      color: _accelColor,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    )),
                const Spacer(),
                Text(clock.rate.label,
                    key: const Key('speedValue'),
                    style: AppTextStyles.value(size: 13).copyWith(
                      color: _accelColor,
                      fontWeight: FontWeight.w700,
                    )),
                IconButton(
                  key: const Key('stopSkipTime'),
                  tooltip: 'Stop Skip Time',
                  onPressed: onStopSkip,
                  icon: const Icon(Icons.close, size: 18),
                  color: AppColors.textSecondary,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: _accelColor,
                inactiveTrackColor: AppColors.cardBorder,
                thumbColor: _accelColor,
                overlayColor: _accelColor.withValues(alpha: 0.12),
                trackHeight: 3,
                activeTickMarkColor: _accelColor,
                inactiveTickMarkColor: AppColors.textDim,
              ),
              child: Slider(
                key: const Key('speedSlider'),
                min: 0,
                max: (skipRates.length - 1).toDouble(),
                divisions: skipRates.length - 1,
                value: skipRates.indexOf(clock.rate).clamp(0, skipRates.length - 1).toDouble(),
                onChanged: (v) => onChangeRate(skipRates[v.round()]),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _endLabel(skipRates.first.label, 'SLOWEST',
                    CrossAxisAlignment.start),
                _endLabel(
                    skipRates.last.label, 'FASTEST', CrossAxisAlignment.end),
              ],
            ),
            const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }
}

Widget _endLabel(String top, String side, CrossAxisAlignment align) => Column(
      crossAxisAlignment: align,
      children: [
        Text(top,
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
