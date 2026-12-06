import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/clock/simulation_clock.dart';
import '../theme/app_theme.dart';

final _dateFmt = DateFormat('dd MMM yyyy');
final _timeFmt = DateFormat('HH:mm:ss');
final _nowFmt = DateFormat('HH:mm:ss  d MMM yyyy');

/// Shown while any modifier is on (a selected date, or time being run): the
/// observed date and time, followed by the controls for it.
class ObservationPanel extends StatelessWidget {
  final DateTime viewing;
  final DateTime now;

  /// Name of the famous event being looked at, if the screen is stopped on one.
  final String? eventTitle;

  final bool isRunning;
  final bool showClearDate;
  final AccelerationRate rate;
  final ValueChanged<AccelerationRate> onChangeRate;
  final VoidCallback onPauseResume;
  final VoidCallback onClearDate;
  final VoidCallback onBackToNow;

  const ObservationPanel({
    super.key,
    required this.viewing,
    required this.now,
    required this.eventTitle,
    required this.isRunning,
    required this.showClearDate,
    required this.rate,
    required this.onChangeRate,
    required this.onPauseResume,
    required this.onClearDate,
    required this.onBackToNow,
  });

  static TextStyle get _caption =>
      AppTextStyles.panel(size: 11, color: PanelColors.muted)
          .copyWith(letterSpacing: 0.8);

  Widget _readout() {
    final local = viewing.toLocal();
    final utc = viewing.toUtc();
    final localDate = _dateFmt.format(local);
    final utcDate = _dateFmt.format(utc);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('OBSERVATION DATE', style: _caption),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(localDate, style: AppTextStyles.panel(size: 22)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('LOCAL · UTC', style: _caption),
            const SizedBox(height: 8),
            Text('${_timeFmt.format(local)}  ·  ${_timeFmt.format(utc)}',
                style: AppTextStyles.panel(size: 11)),
            // The big date is the local one; say so when UTC is on another day.
            if (utcDate != localDate) ...[
              const SizedBox(height: 3),
              Text('UTC date $utcDate',
                  style: AppTextStyles.panel(
                      size: 10, color: PanelColors.muted)),
            ],
          ],
        ),
      ],
    );
  }

  Widget _rateChip(AccelerationRate r) {
    final selected = r == rate;
    return Expanded(
      child: Padding(
        padding:
            EdgeInsets.only(right: r == AccelerationRate.values.last ? 0 : 6),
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
          labelStyle: AppTextStyles.panel(
            size: 10,
            color: selected ? PanelColors.background : PanelColors.text,
          ),
          selectedColor: PanelColors.accent,
          backgroundColor: PanelColors.background,
          side: BorderSide(
              color: selected ? PanelColors.accent : PanelColors.divider),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = eventTitle;
    return Material(
      color: PanelColors.background,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: PanelColors.divider)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Text(title,
                  style: AppTextStyles.panel(
                      size: 16,
                      color: PanelColors.accent,
                      weight: FontWeight.w700)),
              const SizedBox(height: 10),
            ],
            _readout(),
            const SizedBox(height: 14),
            Row(children: [
              for (final r in AccelerationRate.values) _rateChip(r)
            ]),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: onPauseResume,
                  icon: Icon(isRunning ? Icons.pause : Icons.play_arrow,
                      size: 17),
                  label: Text(isRunning ? 'Pause' : 'Resume'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PanelColors.accent,
                    side: const BorderSide(color: PanelColors.accent),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                if (showClearDate)
                  TextButton(
                    onPressed: onClearDate,
                    style: TextButton.styleFrom(
                        foregroundColor: PanelColors.accent),
                    child: const Text('Clear date'),
                  ),
                TextButton.icon(
                  onPressed: onBackToNow,
                  style: TextButton.styleFrom(
                      foregroundColor: PanelColors.accent),
                  icon: const Icon(Icons.history, size: 17),
                  label: const Text('Back to now'),
                ),
              ],
            ),
            Text('Now: ${_nowFmt.format(now.toLocal())}',
                style:
                    AppTextStyles.panel(size: 10, color: PanelColors.muted)),
          ],
        ),
      ),
    );
  }
}
