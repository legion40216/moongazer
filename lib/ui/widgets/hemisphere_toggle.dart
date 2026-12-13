import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Two-segment hemisphere switch: `N ↑ | S ↓`.
///
/// The selected segment is a filled accent pill that slides to the other side
/// when switched. The control looks about 28 dp tall but every segment has a
/// 48 dp tall tap area. Tapping the segment that is already selected does
/// nothing.
class HemisphereToggle extends StatelessWidget {
  final bool isNorthern;
  final ValueChanged<bool> onChanged;

  const HemisphereToggle({
    super.key,
    required this.isNorthern,
    required this.onChanged,
  });

  static const double _segmentWidth = 52;
  static const double _visualHeight = 28;
  static const double _hitHeight = 48;
  static const double _inset = 2;
  static const double _border = 1;

  void _select(bool north) {
    if (north == isNorthern) return;
    HapticFeedback.selectionClick();
    onChanged(north);
  }

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    const edge = _inset + _border;

    return SizedBox(
      width: _segmentWidth * 2 + edge * 2,
      height: _hitHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Track + sliding selection pill.
          Container(
            width: double.infinity,
            height: _visualHeight,
            padding: const EdgeInsets.all(_inset),
            decoration: BoxDecoration(
              color: AppColors.accentFaint,
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.5),
                width: _border,
              ),
              borderRadius: BorderRadius.circular(7),
            ),
            child: AnimatedAlign(
              duration: duration,
              curve: Curves.easeOutCubic,
              alignment:
                  isNorthern ? Alignment.centerLeft : Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
            ),
          ),
          // Labels and tap areas sit on top of the track.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: edge),
            child: Row(
              children: [
                Expanded(
                  child: _Segment(
                    key: const Key('hemisphere-toggle-north'),
                    north: true,
                    selected: isNorthern,
                    duration: duration,
                    onTap: () => _select(true),
                  ),
                ),
                Expanded(
                  child: _Segment(
                    key: const Key('hemisphere-toggle-south'),
                    north: false,
                    selected: !isNorthern,
                    duration: duration,
                    onTap: () => _select(false),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  final bool north;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  const _Segment({
    super.key,
    required this.north,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = north ? 'Northern Hemisphere' : 'Southern Hemisphere';
    final color = selected ? AppColors.inkOnAccent : AppColors.accentDim;

    return Semantics(
      button: true,
      selected: selected,
      label: '$name view',
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: name,
        excludeFromSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            height: HemisphereToggle._hitHeight,
            child: Center(
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: color),
                duration: duration,
                builder: (context, c, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      north ? 'N' : 'S',
                      style: AppTextStyles.label(size: 11)
                          .copyWith(color: c, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      north ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 12,
                      color: c,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
