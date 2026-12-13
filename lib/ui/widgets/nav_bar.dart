import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The app's navigation tabs. They are deliberately unboxed, so they don't
/// read as more of the playback buttons underneath.
class MainNavBar extends StatelessWidget {
  final VoidCallback onHome;
  final VoidCallback onCalendar;
  final VoidCallback onExplore;
  final VoidCallback onSettings;

  const MainNavBar({
    super.key,
    required this.onHome,
    required this.onCalendar,
    required this.onExplore,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.cardBorder)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Row(
          children: [
            // The other tabs open over this screen and close back onto it,
            // so Home is always the current one.
            _NavItem(
              key: const Key('navHome'),
              label: 'Home',
              icon: Icons.dark_mode_outlined,
              selected: true,
              onTap: onHome,
            ),
            _NavItem(
              key: const Key('navCalendar'),
              label: 'Calendar',
              icon: Icons.calendar_month_outlined,
              onTap: onCalendar,
            ),
            _NavItem(
              key: const Key('navExplore'),
              label: 'Explore',
              icon: Icons.explore_outlined,
              onTap: onExplore,
            ),
            _NavItem(
              key: const Key('navSettings'),
              label: 'Settings',
              icon: Icons.settings_outlined,
              onTap: onSettings,
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accent : AppColors.textSecondary;
    return Expanded(
      child: MergeSemantics(
        child: Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 22, color: color),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: AppTextStyles.label(size: 11).copyWith(
                          color: color,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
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
