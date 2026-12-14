import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A small boxed icon beside the hemisphere toggle. It looks 28 dp square but
/// has a 48 dp tall tap area, like the toggle's segments.
class HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const HeaderIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      onTap: onPressed,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: onPressed,
          child: SizedBox(
            width: 40,
            height: 48,
            child: Center(
              child: Container(
                width: 30,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.accentFaint,
                  border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.5)),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(icon, size: 16, color: AppColors.accentDim),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
