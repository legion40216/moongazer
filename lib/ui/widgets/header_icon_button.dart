import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Square outlined header action, matching the thumb-bar control buttons.
class HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool showDot;
  const HeaderIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed, this.showDot = false});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true, label: tooltip, onTap: onPressed, excludeSemantics: true,
    child: Tooltip(message: tooltip, excludeFromSemantics: true,
      child: Material(color: Colors.transparent, child: InkWell(
        borderRadius: BorderRadius.circular(3), onTap: onPressed,
        child: SizedBox.square(dimension: 40, child: Center(child: Stack(clipBehavior: Clip.none, children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(
            color: AppColors.card.withValues(alpha: .72),
            border: Border.all(color: AppColors.accent),
            borderRadius: BorderRadius.circular(3),
          ), child: Icon(icon, size: 19, color: AppColors.accent)),
          if (showDot) const Positioned(key: Key('notificationDot'), top: -3, right: -3,
            child: SizedBox.square(dimension: 9, child: DecoratedBox(decoration: BoxDecoration(color: AppColors.alert, shape: BoxShape.circle)))),
        ]))),
      )),
    ),
  );
}
