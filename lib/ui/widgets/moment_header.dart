import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';

final _dateFmt = DateFormat('dd MMM yyyy');
final _timeFmt = DateFormat('HH:mm:ss');
final _utcDateFmt = DateFormat('d MMM');

/// One strip for the date on screen and its local and UTC times.
class MomentHeader extends StatelessWidget {
  final DateTime viewing;
  final bool isLive;

  /// Away from live time the strip shows the device clock, not the moment
  /// being viewed (the Time simulation card carries that one).
  final bool realWorld;
  const MomentHeader({
    super.key,
    required this.viewing,
    this.isLive = false,
    this.realWorld = false,
  });

  @override
  Widget build(BuildContext context) {
    final local = viewing.toLocal();
    final utc = viewing.toUtc();
    final caption = AppTextStyles.label(size: 9).copyWith(
      color: AppColors.textDim,
      letterSpacing: 1,
      fontWeight: FontWeight.w700,
    );
    final time = AppTextStyles.value(size: 13);
    // The UTC date is named only when it isn't the local one.
    final timeCaption = local.day == utc.day
        ? 'LOCAL · UTC'
        : 'LOCAL · UTC ${_utcDateFmt.format(utc).toUpperCase()}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Container(
        key: const Key('observationDatePanel'),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: .82),
          border: Border.all(color: AppColors.separator),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Column(
          children: [
            _SpreadRow(
              left: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(realWorld ? 'REAL-WORLD TIME' : 'OBSERVATION DATE',
                    style: caption),
                if (isLive) ...[
                  const SizedBox(width: 8),
                  const SizedBox.square(
                    dimension: 6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text('LIVE',
                      style: caption.copyWith(color: AppColors.textPrimary)),
                ],
              ]),
              right: Text(timeCaption, style: caption),
            ),
            const SizedBox(height: 7),
            _SpreadRow(
              left: Text(
                _dateFmt.format(local),
                key: const Key('header-date'),
                style: AppTextStyles.value(size: 22),
              ),
              right: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(_timeFmt.format(local),
                      key: const Key('header-local'), style: time),
                  Text(' · ', style: caption),
                  Text(_timeFmt.format(utc),
                      key: const Key('header-utc'), style: time),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Puts [left] and [right] at the two ends of a line, on a shared baseline.
/// Both scale down together on a narrow screen or with large text.
class _SpreadRow extends StatelessWidget {
  final Widget left, right;
  const _SpreadRow({required this.left, required this.right});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                left,
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: right,
                ),
              ],
            ),
          ),
        ),
      );
}
