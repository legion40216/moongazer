import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Joined two-state control for choosing the viewing hemisphere.
class HemisphereToggle extends StatelessWidget {
  final bool isNorthern;
  final ValueChanged<bool> onChanged;
  const HemisphereToggle({super.key, required this.isNorthern, required this.onChanged});

  void _select(bool north) {
    if (north == isNorthern) return;
    HapticFeedback.selectionClick();
    onChanged(north);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Hemisphere',
      child: Container(
        height: 44,
        // Drawn over the segments, so each keeps the full 44 to tap.
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: AppColors.separator),
          borderRadius: BorderRadius.circular(3),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _HemisphereSegment(
              key: const Key('hemisphere-toggle-north'),
              label: 'N',
              tooltip: 'Northern Hemisphere',
              selected: isNorthern,
              icon: Icons.arrow_upward,
              onTap: () => _select(true),
            ),
            Container(width: 1, height: 44, color: AppColors.separator),
            _HemisphereSegment(
              key: const Key('hemisphere-toggle-south'),
              label: 'S',
              tooltip: 'Southern Hemisphere',
              selected: !isNorthern,
              icon: Icons.arrow_downward,
              onTap: () => _select(false),
            ),
          ]),
        ),
      ),
    );
  }
}

class _HemisphereSegment extends StatelessWidget {
  final String label, tooltip;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;
  const _HemisphereSegment({super.key, required this.label, required this.tooltip, required this.selected, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true, selected: selected, label: '$tooltip view', onTap: onTap, excludeSemantics: true,
    child: Tooltip(message: tooltip, excludeFromSemantics: true,
      child: Material(
        color: selected
            ? (label == 'N'
                ? AppColors.accent.withValues(alpha: .18)
                : AppColors.cardBorder)
            : AppColors.surface,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(label, style: AppTextStyles.label(size: 12).copyWith(
                color: selected && label == 'N'
                    ? AppColors.accent
                    : AppColors.textDim,
                fontWeight: FontWeight.w800,
              )),
              const SizedBox(width: 1),
              Icon(
                icon,
                size: 12,
                color: selected && label == 'N'
                    ? AppColors.accent
                    : AppColors.textDim,
              ),
            ]),
          ),
        ),
      ),
    ),
  );
}
