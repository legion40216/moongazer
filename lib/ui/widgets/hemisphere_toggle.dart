import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Two independent square hemisphere buttons, styled like the thumb bar.
class HemisphereToggle extends StatelessWidget {
  final bool isNorthern;
  final ValueChanged<bool> onChanged;
  const HemisphereToggle({super.key, required this.isNorthern, required this.onChanged});
  void _select(bool north) { if (north == isNorthern) return; HapticFeedback.selectionClick(); onChanged(north); }

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    _HemisphereButton(key: const Key('hemisphere-toggle-north'), label: 'N', tooltip: 'Northern Hemisphere', selected: isNorthern, icon: Icons.north, onTap: () => _select(true)),
    const SizedBox(width: 6),
    _HemisphereButton(key: const Key('hemisphere-toggle-south'), label: 'S', tooltip: 'Southern Hemisphere', selected: !isNorthern, icon: Icons.south, onTap: () => _select(false)),
  ]);
}

class _HemisphereButton extends StatelessWidget {
  final String label, tooltip;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;
  const _HemisphereButton({super.key, required this.label, required this.tooltip, required this.selected, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? AppColors.inkOnAccent : AppColors.accent;
    return Semantics(button: true, selected: selected, label: '$tooltip view', onTap: onTap, excludeSemantics: true,
      child: Tooltip(message: tooltip, excludeFromSemantics: true,
        child: Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(3), onTap: onTap,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
            width: 40, height: 40,
            decoration: BoxDecoration(color: selected ? AppColors.accent : AppColors.card.withValues(alpha: .72), border: Border.all(color: AppColors.accent), borderRadius: BorderRadius.circular(3)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(label, style: AppTextStyles.label(size: 12).copyWith(color: foreground, fontWeight: FontWeight.w800)),
              const SizedBox(width: 1), Icon(icon, size: 12, color: foreground),
            ]),
          ),
        )),
      ),
    );
  }
}
