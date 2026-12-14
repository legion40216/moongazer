import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

final _dateFmt = DateFormat('dd MMM yyyy');
final _timeFmt = DateFormat('HH:mm:ss');
final _utcDateFmt = DateFormat('d MMM');

/// The moment on screen, above the Moon: its date on the left, its local and
/// UTC times on the right.
class MomentHeader extends StatelessWidget {
  final DateTime viewing;

  /// True when the screen is simply following the real clock. The VIEWING card
  /// is hidden then, so the header carries its LIVE tag.
  final bool isLive;

  const MomentHeader({super.key, required this.viewing, this.isLive = false});

  @override
  Widget build(BuildContext context) {
    final local = viewing.toLocal();
    final utc = viewing.toUtc();
    final time = AppTextStyles.value(size: 12);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: _Readout(
              label: 'OBSERVATION DATE',
              tag: isLive ? 'LIVE' : null,
              alignment: CrossAxisAlignment.start,
              value: Text(
                _dateFmt.format(local),
                key: const Key('header-date'),
                style: AppTextStyles.value(size: 20),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: _Readout(
              label: 'LOCAL · UTC',
              alignment: CrossAxisAlignment.end,
              value: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_timeFmt.format(local),
                      key: const Key('header-local'), style: time),
                  Text('  ·  ',
                      style: time.copyWith(color: AppColors.textDim)),
                  Text(_timeFmt.format(utc),
                      key: const Key('header-utc'), style: time),
                ],
              ),
              // Around midnight the UTC time belongs to another day.
              note: local.day == utc.day
                  ? null
                  : 'UTC date ${_utcDateFmt.format(utc)}',
            ),
          ),
        ],
      ),
    );
  }
}

class _Readout extends StatelessWidget {
  final String label;
  final Widget value;
  final CrossAxisAlignment alignment;
  final String? note;
  final String? tag;

  const _Readout({
    required this.label,
    required this.value,
    required this.alignment,
    this.note,
    this.tag,
  });

  @override
  Widget build(BuildContext context) {
    final caption = AppTextStyles.label(size: 9).copyWith(
      color: AppColors.textDim,
      letterSpacing: 1.1,
    );
    return Column(
      crossAxisAlignment: alignment,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: Text(label, style: caption)),
            if (tag != null) ...[
              const SizedBox(width: 6),
              Text(tag!,
                  style: caption.copyWith(
                      color: AppColors.accent, fontWeight: FontWeight.w700)),
            ],
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, child: value),
        if (note != null) Text(note!, style: caption),
      ],
    );
  }
}
