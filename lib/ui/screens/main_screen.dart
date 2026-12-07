import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/astronomy/moon_calculator.dart';
import '../../core/clock/simulation_clock.dart';
import '../../core/models/hemisphere.dart';
import '../../core/models/moon_state.dart';
import '../../providers/providers.dart';
import '../../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/star_field_widget.dart';
import 'calendar_screen.dart';
import '../widgets/moon_canvas_widget.dart';
import '../widgets/date_time_picker.dart';
import '../widgets/info_cards.dart';
import '../widgets/location_sheet.dart';
import '../widgets/reminders_sheet.dart';
import '../../providers/reminder_providers.dart';

final _localFmt = DateFormat('HH:mm:ss  d MMM yyyy');
final _utcFmt = DateFormat('HH:mm  d MMM yyyy');

class MainScreen extends ConsumerWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(moonStateProvider);
    final realTime = ref.watch(realTimeProvider).value ?? DateTime.now();
    final settings = ref.watch(settingsProvider);
    final clock = ref.watch(simulationClockProvider);
    final screenSize = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // ── Persistent star field fills entire screen ──────────────────
          Positioned.fill(
            child: StarFieldWidget(
              numStars: 1000,
              height: screenSize.height,
            ),
          ),

          // ── Scrollable content on top ──────────────────────────────────
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: Theme.of(context).platform == TargetPlatform.iOS
                        ? const BouncingScrollPhysics()
                        : const ClampingScrollPhysics(),
                    child: Column(
                      children: [
                        // ── Hero section: moon + time + hemisphere ──────
                        _HeroSection(state: state),

                        const SizedBox(height: 8),

                        // ── Which moment the screen shows ───────────────
                        _ViewingCard(
                          viewing: state.displayTime,
                          now: realTime,
                          isPinned: clock.isPinned,
                          hasAcceleration: clock.hasAcceleration,
                          isAccelerationPaused: clock.isAccelerationPaused,
                          rate: clock.rate,
                          onChangeRate: (rate) => ref
                              .read(simulationClockProvider.notifier)
                              .setAccelerationRate(rate),
                          onPauseResume: () {
                            final notifier =
                                ref.read(simulationClockProvider.notifier);
                            if (clock.isAccelerationPaused) {
                              notifier.resumeSkip();
                            } else {
                              notifier.pauseSkip();
                            }
                          },
                          onClearDate: () => ref
                              .read(simulationClockProvider.notifier)
                              .clearCustomDateTime(),
                          onBackToNow: () => ref
                              .read(simulationClockProvider.notifier)
                              .returnToLive(),
                        ),

                        const SizedBox(height: 4),

                        // ── Data cards ──────────────────────────────────
                        MoonStatusCard(state: state),
                        MoonTimesCard(
                          state: state,
                          onEditLocation: () => showLocationSheet(context),
                        ),
                        LunarEventsCard(state: state),
                        PeriapsisCard(state: state),
                        EclipseCard(state: state),
                        RemindersCard(
                          prefs: ref.watch(reminderPrefsProvider),
                          onManage: () => showRemindersSheet(context),
                        ),

                        const SizedBox(height: 80), // space above bottom bar
                      ],
                    ),
                  ),
                ),

                // ── Sticky bottom controls ───────────────────────────────
                BottomControls(
                  hasAcceleration: clock.hasAcceleration,
                  isPinned: clock.isPinned,
                  isNorthern: state.isNorthernHemisphere,
                  soundOn: settings.soundEnabled,
                  onToggleSkip: () {
                    final notifier = ref.read(simulationClockProvider.notifier);
                    if (clock.hasAcceleration) {
                      notifier.stopSkip();
                    } else {
                      notifier.startSkip();
                    }
                  },
                  onPickDate: () => pickMoonDateTime(context, ref),
                  // A quick tap picks the opposite hemisphere explicitly;
                  // "Auto" can be restored from the location sheet.
                  onToggleHemisphere: () => ref
                      .read(settingsProvider.notifier)
                      .setHemisphereMode(state.isNorthernHemisphere
                          ? HemisphereMode.south
                          : HemisphereMode.north),
                  onToggleSound: () async {
                    await ref.read(settingsProvider.notifier).toggleSound();
                    final enabled =
                        ref.read(settingsProvider).soundEnabled;
                    if (enabled) {
                      AudioService.instance.play();
                    } else {
                      AudioService.instance.stop();
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Hero: moon canvas + hemisphere badge ───────────────────────────────────────

class _HeroSection extends StatelessWidget {
  final MoonState state;

  const _HeroSection({required this.state});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 280,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        // The moon's glow is deliberately larger than the moon; don't let the
        // stack's edge cut it off into a visible box.
        clipBehavior: Clip.none,
        children: [
          // Moon
          MoonCanvasWidget(
            illumination: state.illumination,
            elongation: state.elongation,
            isNorthernHemisphere: state.isNorthernHemisphere,
            size: 220,
          ),

          // Phase calendar – top left
          Positioned(
            top: 12,
            left: 16,
            child: Tooltip(
              message: 'Phase calendar',
              child: InkWell(
                key: const Key('open-calendar'),
                borderRadius: BorderRadius.circular(3),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const CalendarScreen()),
                ),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.accentFaint,
                    border: Border.all(
                        color: AppColors.accent.withValues(alpha: 0.5)),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: const Icon(Icons.calendar_month_outlined,
                      size: 16, color: AppColors.accentDim),
                ),
              ),
            ),
          ),

          // Hemisphere badge – top right
          Positioned(
            top: 12,
            right: 16,
            child: _HemisphereBadge(isNorthern: state.isNorthernHemisphere),
          ),

          // Phase label – bottom centre, over the moon
          Positioned(
            bottom: 12,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.75),
                border: Border.all(color: AppColors.cardBorder),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                '${state.phase.emoji}  ${state.phase.label}  '
                '· ${(state.illumination * 100).toStringAsFixed(0)}%',
                style: AppTextStyles.value(size: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HemisphereBadge extends StatelessWidget {
  final bool isNorthern;
  const _HemisphereBadge({required this.isNorthern});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.accentFaint,
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        isNorthern ? '🌐  N' : '🌐  S',
        style: AppTextStyles.label(size: 11)
            .copyWith(color: AppColors.accentDim),
      ),
    );
  }
}

// ── Viewing card ───────────────────────────────────────────────────────────────

/// The one place that says *which moment* the whole screen is about.
///
/// The big clock is always the moment being viewed (local and UTC), exactly as
/// in the original program. When that is not the real time, a small "Now" line
/// shows the real time for reference and the badges say why they differ.
class _ViewingCard extends StatelessWidget {
  final DateTime viewing;
  final DateTime now;
  final bool isPinned;
  final bool hasAcceleration;
  final bool isAccelerationPaused;
  final AccelerationRate rate;
  final ValueChanged<AccelerationRate> onChangeRate;
  final VoidCallback onPauseResume;
  final VoidCallback onClearDate;
  final VoidCallback onBackToNow;

  const _ViewingCard({
    required this.viewing,
    required this.now,
    required this.isPinned,
    required this.hasAcceleration,
    required this.isAccelerationPaused,
    required this.rate,
    required this.onChangeRate,
    required this.onPauseResume,
    required this.onClearDate,
    required this.onBackToNow,
  });

  static const _selectedColor = Color(0xFFFFC46B);
  static const _accelColor = Color(0xFF75C9FF);

  bool get _isLive => !isPinned && !hasAcceleration;

  Color get _clockColor => _isLive
      ? AppColors.accent
      : (hasAcceleration && !isAccelerationPaused ? _accelColor : _selectedColor);

  Widget _badge(String text, Color color) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          border: Border.all(color: color.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text(text,
            style: AppTextStyles.label(size: 9)
                .copyWith(color: color, fontWeight: FontWeight.w700)),
      );

  Widget _rateChip(AccelerationRate r) {
    final selected = r == rate;
    return Expanded(
      child: Padding(
        padding: EdgeInsets.only(right: r == AccelerationRate.values.last ? 0 : 6),
        child: ChoiceChip(
          label: SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(r.label),
            ),
          ),
          selected: selected,
          onSelected: (_) => onChangeRate(r),
          showCheckmark: false,
          labelPadding: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          labelStyle: AppTextStyles.label(size: 10).copyWith(
            color: selected ? const Color(0xFF101010) : _accelColor,
            fontWeight: FontWeight.w700,
          ),
          selectedColor: _accelColor,
          backgroundColor: _accelColor.withValues(alpha: 0.08),
          side: BorderSide(
              color: _accelColor.withValues(alpha: selected ? 1 : 0.35)),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(
          color: _isLive
              ? AppColors.cardBorder
              : _clockColor.withValues(alpha: 0.55),
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('VIEWING',
                    style: AppTextStyles.heading(size: 11).copyWith(
                      color: AppColors.textPrimary,
                      letterSpacing: 0.6,
                    )),
              ),
              if (_isLive) _badge('LIVE', AppColors.accent),
              if (isPinned) _badge('SELECTED', _selectedColor),
              if (hasAcceleration)
                _badge(isAccelerationPaused ? 'PAUSED' : 'ACCELERATING',
                    _accelColor),
            ],
          ),
          const SizedBox(height: 8),
          Text('Local time:', style: AppTextStyles.label()),
          const SizedBox(height: 3),
          Text(_localFmt.format(viewing.toLocal()),
              style: AppTextStyles.hero(size: 17).copyWith(color: _clockColor)),
          const SizedBox(height: 8),
          Text('Universal time (GMT):', style: AppTextStyles.label()),
          const SizedBox(height: 2),
          Text('${_utcFmt.format(viewing.toUtc())} UTC',
              style: AppTextStyles.value()),
          if (!_isLive) ...[
            const SizedBox(height: 10),
            // This is the universal reset: tapping the real-world clock clears
            // both a selected date and any running/paused time acceleration.
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const Key('return-to-live-time'),
                onTap: onBackToNow,
                borderRadius: BorderRadius.circular(5),
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.accentFaint.withValues(alpha: 0.45),
                    border: Border.all(
                        color: AppColors.accent.withValues(alpha: 0.28)),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.schedule,
                          size: 17, color: AppColors.accentDim),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('REAL WORLD TIME',
                                style: AppTextStyles.label(size: 9).copyWith(
                                  color: AppColors.accentDim,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.55,
                                )),
                            const SizedBox(height: 2),
                            Text(_localFmt.format(now.toLocal()),
                                style: AppTextStyles.label(size: 11).copyWith(
                                  color: AppColors.textPrimary,
                                )),
                          ],
                        ),
                      ),
                      Text('Tap to return to live',
                          style: AppTextStyles.label(size: 9).copyWith(
                            color: AppColors.accentDim,
                          )),
                      const SizedBox(width: 3),
                      const Icon(Icons.arrow_forward_ios,
                          size: 11, color: AppColors.accentDim),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (hasAcceleration) ...[
            const SizedBox(height: 10),
            Text('SPEED',
                style: AppTextStyles.label(size: 9).copyWith(
                  color: _accelColor,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                )),
            const SizedBox(height: 6),
            Row(children: [for (final r in AccelerationRate.values) _rateChip(r)]),
          ],
          if (!_isLive) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (hasAcceleration)
                  OutlinedButton.icon(
                    onPressed: onPauseResume,
                    icon: Icon(
                        isAccelerationPaused ? Icons.play_arrow : Icons.pause,
                        size: 17),
                    label: Text(isAccelerationPaused ? 'Play' : 'Pause'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accelColor,
                      side: BorderSide(
                          color: _accelColor.withValues(alpha: 0.55)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                if (isPinned && hasAcceleration)
                  TextButton(
                    onPressed: onClearDate,
                    child: const Text('Clear date'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
