import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';

final _dateFmt = DateFormat('dd MMM yyyy');
final _timeFmt = DateFormat('HH:mm:ss');
final _utcDateFmt = DateFormat('d MMM');

/// A single joined observation strip for the viewed date and its local/UTC time.
class MomentHeader extends StatelessWidget {
  final DateTime viewing;
  final bool isLive;
  const MomentHeader({super.key, required this.viewing, this.isLive = false});

  @override
  Widget build(BuildContext context) {
    final local = viewing.toLocal();
    final utc = viewing.toUtc();
    final caption = AppTextStyles.label(size: 9).copyWith(
      color: AppColors.textDim,
      letterSpacing: 1,
      fontWeight: FontWeight.w700,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Container(
        key: const Key('observationDatePanel'),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: .82),
          border: Border.all(color: AppColors.separator),
          borderRadius: BorderRadius.circular(3),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Scales down on a narrow screen or with large text.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('OBSERVATION DATE', style: caption),
                          if (isLive) ...[
                            const SizedBox(width: 6),
                            Text('LIVE', style: caption),
                          ],
                        ]),
                      ),
                      const SizedBox(height: 5),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _dateFmt.format(local),
                          key: const Key('header-date'),
                          style: AppTextStyles.value(size: 19),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(width: 1, color: AppColors.separator),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('LOCAL  ·  UTC', style: caption),
                      const SizedBox(height: 5),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(_timeFmt.format(local), key: const Key('header-local'), style: AppTextStyles.value(size: 14)),
                          Text('  ·  ', style: caption),
                          Text(_timeFmt.format(utc), key: const Key('header-utc'), style: AppTextStyles.value(size: 14)),
                        ]),
                      ),
                      if (local.day != utc.day)
                        Text('UTC ${_utcDateFmt.format(utc)}', style: caption),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
