import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/next_lunar_event.dart';
import '../../providers/providers.dart';
import '../format.dart';
import '../screens/moon_viewer_screen.dart';
import '../theme/app_theme.dart';
import 'detail_sheet.dart';
import 'eclipse_sheet.dart';
import 'orbit_sheet.dart';
import 'phase_sheet.dart';

/// The Explore tab: one place to reach each of the detail sheets. They open
/// on top, so closing one comes back here.
Future<void> showExploreSheet(BuildContext context) {
  return showCompactSheet(
    context,
    Consumer(
      builder: (context, ref, _) {
        final state = ref.watch(moonStateProvider);
        final phase = nextPhase(state);
        final eclipses = [
          (name: 'Next solar eclipse', event: state.nextSolarEclipse),
          (name: 'Next lunar eclipse', event: state.nextLunarEclipse),
        ];
        return DetailSheetBody(
          children: [
            Text('Explore', style: AppTextStyles.heading(size: 18)),
            const SizedBox(height: 6),
            if (phase != null)
              _ExploreRow(
                key: const Key('explorePhase'),
                icon: Icons.dark_mode_outlined,
                title: 'Next lunar phase',
                detail:
                    '${phase.kind.label} · ${formatEventDateTime(phase.time)}',
                onTap: () => showPhaseSheet(context, phase),
              ),
            _ExploreRow(
              key: const Key('exploreMoonViewer'),
              icon: Icons.public,
              title: '3D Moon',
              detail: 'Turn the Moon and see it lit for this date',
              onTap: () {
                // Close the sheet, then open the viewer on the same navigator.
                final nav = Navigator.of(context);
                nav.pop();
                nav.push(moonViewerRoute());
              },
            ),
            _ExploreRow(
              key: const Key('exploreOrbit'),
              icon: Icons.track_changes,
              title: 'Lunar orbit',
              detail: 'Perigee, apogee and how big the Moon looks',
              onTap: () => showOrbitSheet(context),
            ),
            // Eclipses are searched for after the first frame.
            for (final e in eclipses)
              if (e.event != null)
                _ExploreRow(
                  key: Key(e.event!.isSolar
                      ? 'exploreSolar'
                      : 'exploreLunar'),
                  icon: e.event!.isSolar
                      ? Icons.wb_sunny_outlined
                      : Icons.brightness_2_outlined,
                  title: e.name,
                  detail: '${e.event!.typeLabel} · '
                      '${formatEventDateTime(e.event!.date)}',
                  onTap: () => showEclipseSheet(context, e.event!),
                ),
          ],
        );
      },
    ),
  );
}

class _ExploreRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  const _ExploreRow({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: AppColors.accentDim),
      title: Text(title, style: AppTextStyles.value(size: 13)),
      subtitle: Text(detail, style: AppTextStyles.label(size: 11)),
      trailing: const Icon(Icons.chevron_right, color: AppColors.textDim),
      onTap: onTap,
    );
  }
}
