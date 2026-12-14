import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';

final _dateFmt = DateFormat('dd MMM yyyy');
final _timeFmt = DateFormat('HH:mm:ss');
final _utcDateFmt = DateFormat('d MMM');

/// Compact observation readouts styled like the outlined thumb-bar controls.
class MomentHeader extends StatelessWidget {
  final DateTime viewing;
  final bool isLive;
  const MomentHeader({super.key, required this.viewing, this.isLive = false});

  @override
  Widget build(BuildContext context) {
    final local = viewing.toLocal();
    final utc = viewing.toUtc();
    final caption = AppTextStyles.label(size: 9).copyWith(color: AppColors.textDim, letterSpacing: 1, fontWeight: FontWeight.w700);
    BoxDecoration panelDecoration({bool active = false}) => BoxDecoration(
      color: AppColors.card.withValues(alpha: .72),
      border: Border.all(color: active ? AppColors.accent : AppColors.cardBorder),
      borderRadius: BorderRadius.circular(3),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: Container(
          key: const Key('observationDatePanel'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: panelDecoration(active: isLive),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(children: [Text('OBSERVATION DATE', style: caption), if (isLive) ...[const SizedBox(width: 6), Text('LIVE', style: caption.copyWith(color: AppColors.accent))]]),
            const SizedBox(height: 5),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(_dateFmt.format(local), key: const Key('header-date'), style: AppTextStyles.value(size: 19))),
          ]),
        )),
        const SizedBox(width: 8),
        Expanded(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: panelDecoration(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('LOCAL  ·  UTC', style: caption),
            const SizedBox(height: 5),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(_timeFmt.format(local), key: const Key('header-local'), style: AppTextStyles.value(size: 14)),
              Text('  ·  ', style: caption),
              Text(_timeFmt.format(utc), key: const Key('header-utc'), style: AppTextStyles.value(size: 14)),
            ])),
            if (local.day != utc.day) Text('UTC ${_utcDateFmt.format(utc)}', style: caption),
          ]),
        )),
      ]),
    );
  }
}
