import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/clock/simulation_clock.dart';
import '../theme/app_theme.dart';
import 'date_time_picker.dart';

// Amber marks a picked moment; blue marks accelerated time; green is live time.
const _selectedColor = AppColors.playbackSelected;
const _accelColor = AppColors.playbackAccelerated;

final _clockFmt = DateFormat('HH:mm:ss');
final _dateFmt = DateFormat('EEE, d MMM yyyy');
final _utcFmt = DateFormat('HH:mm');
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
/// A large readout of the moment the Moon is shown for, then (below it) the
/// time adjustment slider and the Skip time speeds. Every active change is
/// tagged in the header: SELECTED, OFFSET, ACCELERATING, PAUSED, PLAYING.
/// The chevron collapses the card down to the header and readout.
class TimeSimulationCard extends StatefulWidget {
  final ClockState clock;
  final DateTime viewing;
  final ValueChanged<Duration> onOffsetChanged;
  final ValueChanged<AccelerationRate> onSkipAt;
  final VoidCallback onClearPickedDate;
  final VoidCallback onBackToSelected;

  const TimeSimulationCard({
    super.key,
    required this.clock,
    required this.viewing,
    required this.onOffsetChanged,
    required this.onSkipAt,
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

  Widget _rateButton(AccelerationRate rate) {
    final selected = widget.clock.isFast && widget.clock.rate == rate;
    const radius = BorderRadius.all(Radius.circular(10));
    return Semantics(
      button: true,
      selected: selected,
      label: 'Skip time at ${rate.label}',
      excludeSemantics: true,
      child: Material(
        color: selected
            ? _accelColor.withValues(alpha: 0.18)
            : AppColors.card,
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
          // One tap picks the speed and starts skipping; the bottom bar's
          // Skip button turns into Stop because it follows the clock.
          onTap: () => widget.onSkipAt(rate),
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                rate.label,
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
    final clock = widget.clock;
    final rates = TimeSimulationCard.skipRates;
    final status = !clock.isFast
        ? 'Off'
        : clock.isAccelerationPaused
            ? 'Paused'
            : 'Running';
    final statusColor =
        clock.isFast ? _accelColor : AppColors.textSecondary;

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
          // Two to a row: four across would crush the labels on a phone.
          for (var i = 0; i < rates.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _rateButton(rates[i])),
                const SizedBox(width: 8),
                Expanded(
                  child: i + 1 < rates.length
                      ? _rateButton(rates[i + 1])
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
    final picked = clock.selectedMoment;
    final atPick = picked != null && clock.displayTime.isAtSameMomentAs(picked);
    // A preset's name stays while stopped on that exact moment, and goes once
    // simulated time moves.
    final eventTitle =
        picked != null && atPick && !clock.isSkipping && !clock.isLivePlayback
            ? presetAt(picked.toUtc())?.label
            : null;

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

                  // ── The picked date ──────────────────────────────────
                  // Below the controls, so it appearing or going never moves
                  // a slider that is being dragged.
                  if (picked != null) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    if (eventTitle != null) ...[
                      const SizedBox(height: 10),
                      Text(eventTitle,
                          key: const Key('pickedEventTitle'),
                          style: AppTextStyles.heading(size: 14)
                              .copyWith(color: AppColors.accent)),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                              'Picked: ${_pickedFmt.format(picked.toLocal())}',
                              key: const Key('pickedDateText'),
                              style: AppTextStyles.label(size: 12)
                                  .copyWith(color: _selectedColor)),
                        ),
                        IconButton(
                          key: const Key('clearPickedDate'),
                          tooltip: 'Back to live time',
                          onPressed: widget.onClearPickedDate,
                          icon: const Icon(Icons.close, size: 18),
                          color: AppColors.textSecondary,
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    // Only once the clock has moved away from the picked
                    // moment.
                    if (!atPick)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: widget.onBackToSelected,
                          style: TextButton.styleFrom(
                            foregroundColor: _selectedColor,
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Back to selected date'),
                        ),
                      ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
