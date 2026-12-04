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

class MainScreen extends ConsumerWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(moonStateProvider);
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
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        // ── Hero section: moon + time + hemisphere ──────
                        _HeroSection(state: state),

                        const SizedBox(height: 8),

                        // ── Time display ────────────────────────────────
                        _TimeCard(
                          localTime: state.displayTime,
                          utcTime: state.utcTime,
                          isSkipping: state.isSkippingTime,
                          isPinned: state.isPinned,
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
                  isSkipping: clock.isSkipping,
                  isPinned: clock.isPinned,
                  isNorthern: state.isNorthernHemisphere,
                  soundOn: settings.soundEnabled,
                  onToggleSkip: () =>
                      ref.read(simulationClockProvider.notifier).toggleSkip(),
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
      child: Stack(
        alignment: Alignment.center,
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
  final bool isSkipping;
  final bool isPinned;
  final VoidCallback onBackToNow;

  const _TimeCard({
    required this.localTime,
    required this.utcTime,
    required this.isSkipping,
    required this.isPinned,
    required this.onBackToNow,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(isPinned ? 'Selected time (local):' : 'Local time:',
                  style: AppTextStyles.label()),
              const Spacer(),
              if (isSkipping) const _ModeBadge('⏩ SKIP'),
              if (isPinned) const _ModeBadge('📅 PINNED'),
            ],
          ),
          const SizedBox(height: 2),
          Text(_localFmt.format(localTime),
              style: AppTextStyles.hero(size: 16)),
          const SizedBox(height: 6),
          Text('Universal time (GMT):',
              style: AppTextStyles.label()),
          const SizedBox(height: 2),
          Text(
            '${_utcFmt.format(utcTime)} UTC',
            style: AppTextStyles.value(),
          ),
          if (isPinned) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onBackToNow,
                icon: const Icon(Icons.schedule_rounded, size: 20),
                label: Text(
                  'RETURN TO LIVE TIME',
                  style: AppTextStyles.value(size: 12).copyWith(
                    color: AppColors.background,
                    letterSpacing: 0.4,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: AppColors.background,
                  minimumSize: const Size.fromHeight(48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ModeBadge extends StatelessWidget {
  final String text;
  const _ModeBadge(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.accentFaint,
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(text,
          style: AppTextStyles.label(size: 9)
              .copyWith(color: AppColors.accent)),
    );
  }
}
