import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// App name on the left, the northern / southern sky switch on the right.
class AppHeader extends StatelessWidget {
  final bool isNorthern;

  /// Called with true for north, false for south.
  final ValueChanged<bool> onSelectHemisphere;

  const AppHeader({
    super.key,
    required this.isNorthern,
    required this.onSelectHemisphere,
  });

  @override
  Widget build(BuildContext context) {
    final title = AppTextStyles.panel(size: 22, weight: FontWeight.w500);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      decoration: const BoxDecoration(
        color: PanelColors.background,
        border: Border(bottom: BorderSide(color: PanelColors.divider)),
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: PanelColors.accent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  style: title,
                  children: const [
                    TextSpan(text: 'Moon'),
                    TextSpan(
                      text: 'Gazer',
                      style: TextStyle(color: PanelColors.accent),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              border: Border.all(color: PanelColors.divider),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _segment(north: true),
                _segment(north: false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _segment({required bool north}) {
    final selected = north == isNorthern;
    return Semantics(
      button: true,
      selected: selected,
      label: north ? 'Northern hemisphere view' : 'Southern hemisphere view',
      excludeSemantics: true,
      onTap: () => onSelectHemisphere(north),
      child: GestureDetector(
        key: Key(north ? 'hemisphere-north' : 'hemisphere-south'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelectHemisphere(north),
        child: Container(
          width: 40,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? PanelColors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            north ? 'N ↑' : 'S ↓',
            style: AppTextStyles.panel(
              size: 13,
              color: selected ? PanelColors.background : PanelColors.text,
            ),
          ),
        ),
      ),
    );
  }
}
