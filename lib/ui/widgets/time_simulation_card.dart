import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/clock/simulation_clock.dart';
import '../theme/app_theme.dart';

// Amber marks a picked moment; blue marks accelerated time; green is live time.
const _selectedColor = AppColors.playbackSelected;
const _accelColor = AppColors.playbackAccelerated;

final _clockFmt = DateFormat('HH:mm:ss');
final _dateFmt = DateFormat('EEE, d MMM yyyy');
final _utcFmt = DateFormat('HH:mm');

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
/// A large readout of the moment the Moon is shown for, then (below it) the
/// time adjustment slider and the Skip time speeds. Every active change is
/// tagged in the header: SELECTED, OFFSET, ACCELERATING, PAUSED, PLAYING.
/// The chevron collapses the card down to the header and readout.
class TimeSimulationCard extends StatefulWidget {
  final ClockState clock;
  final DateTime viewing;
  final ValueChanged<Duration> onOffsetChanged;
  final ValueChanged<AccelerationRate> onChangeRate;
  final VoidCallback onStopSkip;
  final VoidCallback onClearPickedDate;
  final VoidCallback onBackToSelected;

  const TimeSimulationCard({
    super.key,
    required this.clock,
    required this.viewing,
    required this.onOffsetChanged,
    required this.onChangeRate,
    required this.onStopSkip,
    required this.onClearPickedDate,
    required this.onBackToSelected,
  });

  /// The Skip Time speeds, slowest first. "1x" is the normal pace, not a
  /// Skip speed.
  static final skipRates =
      AccelerationRate.values.where((r) => r != AccelerationRate.real).toList();

  @override
  State<TimeSimulationCard> createState() => _TimeSimulationCardState();
}

class _TimeSimulationCardState extends State<TimeSimulationCard> {
  bool _expanded = true;

  Widget _badge(String text, Color color) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          border: Border.all(color: color.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(text,
            style: AppTextStyles.label(size: 10)
                .copyWith(color: color, fontWeight: FontWeight.w700)),
      );

  Widget _adjustment(BuildContext context) {
    final clock = widget.clock;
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
            onChanged: (v) =>
                widget.onOffsetChanged(Duration(minutes: v.round())),
          ),
        ),
        Row(
          children: [
            Text('\u2212$limit hours', style: AppTextStyles.label(size: 12)),
            // Tapping the centre label brings the slider back to it.
            Expanded(
              child: Center(
                child: InkWell(
                  key: const Key('timeOffsetNow'),
                  onTap: shifted
                      ? () => widget.onOffsetChanged(Duration.zero)
                      : null,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Text(baseLabel,
                        style: AppTextStyles.label(size: 12).copyWith(
                          color: shifted
                              ? AppColors.accent
                              : AppColors.textDim,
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

  @override
  Widget build(BuildContext context) {
    final clock = widget.clock;
    final isLive = clock.isLive;
    final isIdle = isLive && !clock.hasOffset;
    final shifted = clock.offset != Duration.zero;
    // Keep accelerated time blue while it is running or paused.
    final clockColor = (isLive || clock.isLivePaused || clock.isLivePlayback)
        ? AppColors.accent
        : (clock.hasAcceleration ? _accelColor : _selectedColor);
    final local = widget.viewing.toLocal();
    final utc = widget.viewing.toUtc();

    return Container(
      key: const Key('timeOffsetCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 16),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(
          color: isIdle
              ? AppColors.cardBorder
              : clockColor.withValues(alpha: 0.55),
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header: title, tags, collapse ───────────────────────────────
          // A fixed height, so a tag appearing never moves what is below.
          SizedBox(
            height: 32,
            child: Row(
              children: [
                Text('TIME SIMULATION',
                    style: AppTextStyles.heading(size: 13)
                        .copyWith(letterSpacing: 0.6)),
                // Each fact gets its own tag, so a chosen date stays marked
                // as SELECTED while time runs or is paused. Tags shrink to
                // fit rather than push the chevron off the card.
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if ((isLive ||
                                  clock.isLivePlayback ||
                                  clock.isLivePaused) &&
                              shifted)
                            _badge('OFFSET', AppColors.accent),
                          if (clock.isPinned)
                            _badge('SELECTED', _selectedColor),
                          if (clock.hasAcceleration)
                            _badge(
                                clock.isAccelerationPaused
                                    ? 'PAUSED'
                                    : 'ACCELERATING',
                                _accelColor),
                          if (clock.isLivePlayback)
                            _badge('PLAYING', AppColors.accent),
                          if (clock.isLivePaused && !clock.hasAcceleration)
                            _badge('PAUSED', AppColors.accent),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('timeSimulationToggle'),
                  tooltip: _expanded ? 'Collapse' : 'Expand',
                  onPressed: () => setState(() => _expanded = !_expanded),
                  visualDensity: VisualDensity.compact,
                  icon: AnimatedRotation(
                    turns: _expanded ? 0 : 0.5,
                    duration: const Duration(milliseconds: 150),
                    child: const Icon(Icons.keyboard_arrow_down,
                        color: AppColors.accent, size: 26),
                  ),
                ),
              ],
            ),
          ),

          // ── Readout: the moment on screen ───────────────────────────────
          const SizedBox(height: 6),
          Text(_clockFmt.format(local),
              key: const Key('timeReadout'),
              style: AppTextStyles.hero(size: 32)
                  .copyWith(color: clockColor, height: 1.15)),
          const SizedBox(height: 4),
          Text('${_dateFmt.format(local)} · ${_utcFmt.format(utc)} UTC',
              key: const Key('timeReadoutDate'),
              style: AppTextStyles.label(size: 12)
                  .copyWith(color: AppColors.textDim)),
          const SizedBox(height: 2),
          Text('Current observation date and time',
              style: AppTextStyles.label(size: 12)),

          if (_expanded)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 14),
                  _adjustment(context),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
