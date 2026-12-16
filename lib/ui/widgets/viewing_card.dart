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

/// The moment the Moon is shown for, whatever put it there: a picked past or
/// future date, a time offset, a pause, normal-speed playback or Skip Time.
///
/// It reads out the time (local, with the date and UTC), tags every active
/// change (SELECTED, OFFSET, ACCELERATING, PAUSED, PLAYING), names a preset
/// date such as an eclipse, and carries the picked date with its way back.
/// It only shows the moment; how fast it runs and how far it is shifted are
/// the Time simulation card's job, and Play / Pause live on the bottom bar.
class ViewingCard extends StatelessWidget {
  final ClockState clock;
  final DateTime viewing;
  final VoidCallback onClearPickedDate;
  final VoidCallback onBackToSelected;

  const ViewingCard({
    super.key,
    required this.clock,
    required this.viewing,
    required this.onClearPickedDate,
    required this.onBackToSelected,
  });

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

  @override
  Widget build(BuildContext context) {
    final isLive = clock.isLive;
    final shifted = clock.offset != Duration.zero;
    // Keep accelerated time blue while it is running or paused.
    final clockColor = (isLive || clock.isLivePaused || clock.isLivePlayback)
        ? AppColors.accent
        : (clock.hasAcceleration ? _accelColor : _selectedColor);
    final local = viewing.toLocal();
    final utc = viewing.toUtc();
    final picked = clock.selectedMoment;
    final atPick = picked != null && clock.displayTime.isAtSameMomentAs(picked);
    // A preset's name stays while stopped on that exact moment, and goes once
    // simulated time moves.
    final eventTitle =
        picked != null && atPick && !clock.isSkipping && !clock.isLivePlayback
            ? presetAt(picked.toUtc())?.label
            : null;

    return Container(
      key: const Key('viewingCard'),
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: clockColor.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header: title and tags ──────────────────────────────────────
          // A fixed height, so a tag appearing never moves what is below.
          SizedBox(
            height: 32,
            child: Row(
              children: [
                Text('VIEWING',
                    style: AppTextStyles.heading(size: 13)
                        .copyWith(letterSpacing: 0.6)),
                // Each fact gets its own tag, so a chosen date stays marked
                // as SELECTED while time runs or is paused. Tags shrink to
                // fit rather than push past the card.
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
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
                ),
              ],
            ),
          ),

          // ── Readout: the moment on screen ───────────────────────────────
          const SizedBox(height: 4),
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

          // ── A preset's name ─────────────────────────────────────────────
          if (eventTitle != null) ...[
            const SizedBox(height: 10),
            Text(eventTitle,
                key: const Key('pickedEventTitle'),
                style: AppTextStyles.heading(size: 14)
                    .copyWith(color: AppColors.accent)),
          ],

          // ── The picked date ─────────────────────────────────────────────
          if (picked != null) ...[
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Text('Picked: ${_pickedFmt.format(picked.toLocal())}',
                      key: const Key('pickedDateText'),
                      style: AppTextStyles.label(size: 12)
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
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TextButton(
                    onPressed: onBackToSelected,
                    style: TextButton.styleFrom(
                      foregroundColor: _selectedColor,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Back to selected date'),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
