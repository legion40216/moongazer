import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/astronomy/moon_calculator.dart';
import '../../core/astronomy/moon_orientation.dart';
import '../../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/lunar_radiance.dart';
import '../widgets/moon_sphere.dart';
import '../widgets/radiance_tuner_sheet.dart';
import '../widgets/star_field_widget.dart';

/// The route to the 3D Moon viewer (opened from the home moon and the
/// Explore sheet).
Route<void> moonViewerRoute() =>
    MaterialPageRoute<void>(builder: (_) => const MoonViewerScreen());

/// Full-screen Moon you can turn with a finger. Shows the date and time the
/// app is currently showing, so Pick Date and Skip Time carry over.
class MoonViewerScreen extends ConsumerWidget {
  const MoonViewerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(moonStateProvider);
    return MoonViewerView(
      phase: state.phase,
      illumination: state.illumination,
      elongation: state.elongation,
      isNorthernHemisphere: state.isNorthernHemisphere,
      displayTime: state.displayTime,
    );
  }
}

/// The viewer's layout and gestures, separated from the providers so it can
/// be tested with plain values.
class MoonViewerView extends StatefulWidget {
  final MoonPhase phase;
  final double illumination;
  final double elongation;
  final bool isNorthernHemisphere;
  final DateTime displayTime;

  const MoonViewerView({
    super.key,
    required this.phase,
    required this.illumination,
    required this.elongation,
    required this.isNorthernHemisphere,
    required this.displayTime,
  });

  @override
  State<MoonViewerView> createState() => _MoonViewerViewState();
}

class _MoonViewerViewState extends State<MoonViewerView> {
  MoonOrientation _orientation = MoonOrientation.sky;

  static final _dateFmt = DateFormat('d MMM yyyy  HH:mm');

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final percent = (widget.illumination * 100).toStringAsFixed(1);
    final label = 'Moon ${widget.phase.label}, $percent percent illuminated';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: StarFieldWidget(numStars: 600, height: height),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        key: const Key('close-moon-viewer'),
                        tooltip: 'Close',
                        icon: const Icon(Icons.close,
                            color: AppColors.textPrimary),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Long-press opens the glow tuner (debug builds only:
                            // sliders for the rim, corona and haze).
                            GestureDetector(
                              key: const Key('moon-viewer-title'),
                              behavior: HitTestBehavior.opaque,
                              onLongPress:
                                  kRadianceTuner ? () => showRadianceTuner(context) : null,
                              child: Text(
                                '3D Moon',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.heading(size: 18),
                              ),
                            ),
                            Text(
                              _dateFmt.format(widget.displayTime),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.mono(
                                  size: 12, color: AppColors.textDim),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      // Leave room around the Moon for the radiance (about half a
                      // radius each side) so it is not cut off on a narrow phone.
                      final size = [
                        box.maxWidth / LunarRadiance.viewerWidthDivisor,
                        box.maxHeight - 16,
                        420.0
                      ]
                          .reduce((a, b) => a < b ? a : b)
                          .clamp(120.0, 420.0)
                          .toDouble();
                      return Center(
                        child: GestureDetector(
                          key: const Key('moon-viewer-drag'),
                          behavior: HitTestBehavior.opaque,
                          // One radius of finger travel turns the surface one
                          // radian, so the point under the finger follows it.
                          onPanUpdate: (d) => setState(() {
                            _orientation = _orientation.dragged(
                              d.delta.dx / (size / 2),
                              d.delta.dy / (size / 2),
                            );
                          }),
                          child: MoonSphere(
                            size: size,
                            illumination: widget.illumination,
                            elongation: widget.elongation,
                            isNorthernHemisphere: widget.isNorthernHemisphere,
                            orientation: _orientation,
                            semanticLabel: '$label. Drag to rotate.',
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Text(widget.phase.label,
                    style: AppTextStyles.heading(size: 20)),
                const SizedBox(height: 4),
                Text('$percent% lit',
                    style: AppTextStyles.mono(
                        size: 14, color: AppColors.textSecondary)),
                const SizedBox(height: 10),
                Text('Drag to rotate',
                    style: AppTextStyles.label(size: 12)),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('reset-sky-view'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accent,
                    minimumSize: const Size(48, 48),
                    side: BorderSide(
                      color: _orientation.isSky
                          ? AppColors.cardBorder
                          : AppColors.accent,
                    ),
                  ),
                  onPressed: _orientation.isSky
                      ? null
                      : () => setState(
                          () => _orientation = MoonOrientation.sky),
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Reset to sky view'),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
