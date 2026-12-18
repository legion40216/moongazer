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
class TimeSimulationCard extends StatefulWidget {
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

  @override
  State<TimeSimulationCard> createState() => _TimeSimulationCardState();

  /// The Skip Time speeds, slowest first. Standard is the normal pace and is
  /// offered on its own, above these.
  static final skipRates =
      AccelerationRate.values.where((r) => r != AccelerationRate.real).toList();
}

class _TimeSimulationCardState extends State<TimeSimulationCard> {
  static const _accelColor = AppColors.playbackAccelerated;

  /// Space between the card's edge and each end of the slider track.
  static const _trackInset = 16.0;

  /// Whether the speed buttons are showing. They start folded away.
  bool _speedsOpen = false;

  ClockState get clock => widget.clock;

  Widget _adjustment(BuildContext context) {
    final offset = clock.offset;
    final shifted = offset != Duration.zero;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Shift time', style: AppTextStyles.heading(size: 13)),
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
        const SizedBox(height: 8),
        // Which way to drag.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _trackInset),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final end in ['PAST', 'FUTURE'])
                Text(end,
                    style: AppTextStyles.label(size: 11).copyWith(
                        color: AppColors.textDim, letterSpacing: 0.8)),
            ],
          ),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: AppColors.accent,
            inactiveTrackColor: AppColors.cardBorder,
            thumbColor: AppColors.accent,
            overlayColor: AppColors.accent.withValues(alpha: 0.12),
            // Fixes where the track starts, so the marks below line up.
            overlayShape:
                const RoundSliderOverlayShape(overlayRadius: _trackInset),
            trackHeight: 4,
            // Zero sits in the middle; the "NOW" label below marks it.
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
        _marks(context, shifted),
      ],
    );
  }

  /// The hour marks, each centred under its place on the track.
  Widget _marks(BuildContext context, bool shifted) {
    final limit = kMaxTimeOffset.inHours;
    final half = limit ~/ 2;
    const width = 56.0;
    Widget mark(String text) =>
        Text(text, style: AppTextStyles.label(size: 12));
    final marks = [
      mark('−${limit}h'),
      mark('−${half}h'),
      // Tapping the centre mark brings the slider back to it.
      InkWell(
        key: const Key('timeOffsetNow'),
        onTap: shifted ? () => widget.onOffsetChanged(Duration.zero) : null,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text('NOW',
              style: AppTextStyles.label(size: 12).copyWith(
                color: shifted ? AppColors.accent : AppColors.textDim,
                fontWeight: FontWeight.w700,
              )),
        ),
      ),
      mark('+${half}h'),
      mark('+${limit}h'),
    ];
    return SizedBox(
      // Grows with the system font size.
      height: MediaQuery.textScalerOf(context).scale(32),
      child: LayoutBuilder(
        builder: (context, box) {
          final track = box.maxWidth - 2 * _trackInset;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < marks.length; i++)
                Positioned(
                  left: _trackInset + track * i / 4 - width / 2,
                  width: width,
                  top: 0,
                  bottom: 0,
                  child: Center(child: marks[i]),
                ),
            ],
          );
        },
      ),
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
          onTap: () => widget.onSpeed(rate),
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

  /// The "Playback speed" row: the speed in use, and a chevron that shows or hides
  /// the buttons.
  Widget _speedHeader() {
    final current = clock.isFast
        ? clock.rate.label
        : clock.isStandardSpeed
            ? 'Standard'
            : '';
    return Semantics(
      button: true,
      expanded: _speedsOpen,
      child: InkWell(
        key: const Key('speedToggle'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _speedsOpen = !_speedsOpen),
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              // Gives way to the speed on a narrow screen or a large font.
              Expanded(
                child: Text('Playback speed',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.heading(size: 13)),
              ),
              Text(current,
                  key: const Key('speedValue'),
                  style: AppTextStyles.value(size: 13).copyWith(
                    color: clock.isFast ? _accelColor : AppColors.textDim,
                    fontWeight: FontWeight.w700,
                  )),
              const SizedBox(width: 6),
              Icon(
                _speedsOpen
                    ? Icons.keyboard_arrow_up
                    : Icons.keyboard_arrow_down,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _speeds() {
    final rates = TimeSimulationCard.skipRates;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                // The small caps label every card carries.
                Text('TIME SIMULATION',
                    style: AppTextStyles.label(size: 9).copyWith(
                      letterSpacing: 1.35,
                      color: AppColors.textDim,
                      fontWeight: FontWeight.w700,
                    )),
                const Spacer(),
                // Only when something differs from the defaults.
                if (clock.hasOffset || clock.isFast)
                  TextButton.icon(
                    key: const Key('timeSimulationReset'),
                    onPressed: widget.onReset,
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
          // The status pill is not needed: the Viewing card tags a running
          // or paused Skip, and the chosen speed stays lit.
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Column(
              children: [
                _speedHeader(),
                if (_speedsOpen) ...[
                  const SizedBox(height: 8),
                  _speeds(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
