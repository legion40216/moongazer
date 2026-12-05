import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/astronomy/moon_calculator.dart';
import '../../core/models/hemisphere.dart';
import '../../core/models/moon_state.dart';
import '../../providers/providers.dart';
import '../../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/star_field_widget.dart';
import '../widgets/moon_canvas_widget.dart';
import '../widgets/date_time_picker.dart';
import '../widgets/info_cards.dart';
import '../widgets/location_sheet.dart';
import '../widgets/reminders_sheet.dart';
import '../../providers/reminder_providers.dart';

final _localFmt = DateFormat('HH:mm:ss  d MMM yyyy');
final _utcFmt = DateFormat('HH:mm  d MMM yyyy');
final _modifierDateFmt = DateFormat('EEE, d MMM yyyy · HH:mm');
final _simulatedDateFmt = DateFormat('EEE, d MMM yyyy · HH:mm:ss');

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

                        // ── Time display ────────────────────────────────
                        _TimeCard(
                          localTime: realTime,
                          utcTime: realTime.toUtc(),
                          pinnedDateTime: state.displayTime,
                          hasAcceleration: clock.hasAcceleration,
                          isAccelerationPaused: clock.isAccelerationPaused,
                          isPinned: state.isPinned,
                          accelerationMultiplier: clock.accelerationMultiplier,
                          onChangeAccelerationMultiplier: (multiplier) => ref
                              .read(simulationClockProvider.notifier)
                              .setAccelerationMultiplier(multiplier),
                          onRemoveCustomDateTime: () => ref
                              .read(simulationClockProvider.notifier)
                              .clearCustomDateTime(),
                          onPauseResumeAcceleration: () {
                            final notifier = ref.read(simulationClockProvider.notifier);
                            if (clock.isAccelerationPaused) {
                              notifier.resumeSkip();
                            } else {
                              notifier.pauseSkip();
                            }
                          },
                          onStopAcceleration: () => ref
                              .read(simulationClockProvider.notifier)
                              .stopSkip(),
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

// ── Time card ──────────────────────────────────────────────────────────────────

class _TimeCard extends StatelessWidget {
  final DateTime localTime;
  final DateTime utcTime;
  final DateTime pinnedDateTime;
  final bool hasAcceleration;
  final bool isAccelerationPaused;
  final bool isPinned;
  final int accelerationMultiplier;
  final ValueChanged<int> onChangeAccelerationMultiplier;
  final VoidCallback onRemoveCustomDateTime;
  final VoidCallback onPauseResumeAcceleration;
  final VoidCallback onStopAcceleration;

  const _TimeCard({
    required this.localTime,
    required this.utcTime,
    required this.pinnedDateTime,
    required this.hasAcceleration,
    required this.isAccelerationPaused,
    required this.isPinned,
    required this.accelerationMultiplier,
    required this.onChangeAccelerationMultiplier,
    required this.onRemoveCustomDateTime,
    required this.onPauseResumeAcceleration,
    required this.onStopAcceleration,
  });

  static const _pinnedColor = Color(0xFFFFC46B);
  static const _skipColor = Color(0xFF75C9FF);

  Widget _modifierRow({
    required IconData icon,
    required Color color,
    required String title,
    required String description,
    required String status,
    required VoidCallback onRemove,
    required String removeTooltip,
    Widget? footer,
    Widget? body,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        border: Border.all(color: color.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, style: AppTextStyles.heading(size: 11).copyWith(
                  color: color, letterSpacing: 0.5,
                )),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(status, style: AppTextStyles.label(size: 9).copyWith(
                  color: color, fontWeight: FontWeight.w700,
                )),
              ),
              IconButton(
                tooltip: removeTooltip,
                onPressed: onRemove,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.close, color: Color(0xFF9A9A9A), size: 17),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 27),
            child: body ?? Text(description, style: AppTextStyles.label(size: 10).copyWith(
              color: const Color(0xFFE2DCCF),
            )),
          ),
          if (footer != null) ...[
            const SizedBox(height: 12),
            footer,
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final modifierCards = <Widget>[];

    if (isPinned) {
      modifierCards.add(_modifierRow(
        icon: Icons.event_available_outlined,
        color: _pinnedColor,
        title: 'CUSTOM DATE & TIME',
        description: _modifierDateFmt.format(pinnedDateTime),
        status: 'ACTIVE',
        onRemove: onRemoveCustomDateTime,
        removeTooltip: 'Remove custom date',
      ));
    }

    if (hasAcceleration) {
      modifierCards.add(_modifierRow(
        icon: Icons.fast_forward_rounded,
        color: _skipColor,
        title: 'TIME ACCELERATION',
        description: '',
        status: isAccelerationPaused ? 'PAUSED' : 'RUNNING',
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('SIMULATED TIME',
              style: AppTextStyles.label(size: 9).copyWith(
                color: _skipColor,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 3),
            Text(_simulatedDateFmt.format(pinnedDateTime),
              style: AppTextStyles.hero(size: 18).copyWith(
                color: _skipColor,
              ),
            ),
            const SizedBox(height: 3),
            Text('${accelerationMultiplier} simulated hour${accelerationMultiplier == 1 ? '' : 's'} / real second',
              style: AppTextStyles.label(size: 10).copyWith(
                color: const Color(0xFFE2DCCF),
              ),
            ),
          ],
        ),
        onRemove: onStopAcceleration,
        removeTooltip: 'Remove time acceleration',
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ACCELERATION SPEED',
              style: AppTextStyles.label(size: 9).copyWith(
                color: _skipColor,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final multiplier in const [1, 2, 3]) ...[
                  Expanded(
                    child: ChoiceChip(
                      label: Text('${multiplier}×  ${['Standard', 'Double', 'Triple'][multiplier - 1]}'),
                      selected: accelerationMultiplier == multiplier,
                      onSelected: (_) => onChangeAccelerationMultiplier(multiplier),
                      showCheckmark: false,
                      labelStyle: AppTextStyles.label(size: 10).copyWith(
                        color: accelerationMultiplier == multiplier
                            ? const Color(0xFF101010)
                            : _skipColor,
                        fontWeight: FontWeight.w700,
                      ),
                      selectedColor: _skipColor,
                      backgroundColor: _skipColor.withValues(alpha: 0.08),
                      side: BorderSide(
                        color: accelerationMultiplier == multiplier
                            ? _skipColor
                            : _skipColor.withValues(alpha: 0.35),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  if (multiplier != 3) const SizedBox(width: 6),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: onPauseResumeAcceleration,
                icon: Icon(isAccelerationPaused ? Icons.play_arrow : Icons.pause, size: 17),
                label: Text(isAccelerationPaused ? 'Resume' : 'Pause'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _skipColor,
                  side: BorderSide(color: _skipColor.withValues(alpha: 0.55)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                ),
              ),
            ),
          ],
        ),
      ));
    }

    return Column(
      children: [
        if (modifierCards.isNotEmpty) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 2),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.card,
              border: Border.all(color: AppColors.cardBorder),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('TIME MODIFIERS',
                        style: AppTextStyles.heading(size: 11).copyWith(
                          color: AppColors.textPrimary,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    Text('${modifierCards.length} ACTIVE',
                      style: AppTextStyles.label(size: 9).copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < modifierCards.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  modifierCards[i],
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.card,
            border: Border.all(color: AppColors.cardBorder),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Local time:', style: AppTextStyles.label()),
              const SizedBox(height: 3),
              Text(_localFmt.format(localTime),
                style: AppTextStyles.hero(size: 17).copyWith(
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(height: 8),
              Text('Universal time (GMT):', style: AppTextStyles.label()),
              const SizedBox(height: 2),
              Text('${_utcFmt.format(utcTime)} UTC', style: AppTextStyles.value()),
            ],
          ),
        ),
      ],
    );
  }
}
