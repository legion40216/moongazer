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
                          onEditDateTime: () => pickMoonDateTime(context, ref),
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
  final VoidCallback onEditDateTime;
  final VoidCallback onBackToNow;

  const _TimeCard({
    required this.localTime,
    required this.utcTime,
    required this.isSkipping,
    required this.isPinned,
    required this.onEditDateTime,
    required this.onBackToNow,
  });

  static const _modifierColor = Color(0xFFFFC46B);
  static const _pinnedColor = Color(0xFFFFC46B);
  static const _skipColor = Color(0xFF75C9FF);

  Widget _modifierRow({
    required IconData icon,
    required Color color,
    required String title,
    required String description,
    required String status,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.28)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.heading(size: 11).copyWith(
                  color: color, letterSpacing: 0.4,
                )),
                const SizedBox(height: 3),
                Text(description, style: AppTextStyles.label(size: 10).copyWith(
                  color: const Color(0xFFE2DCCF),
                )),
              ],
            ),
          ),
          const SizedBox(width: 8),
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
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasModifier = isPinned || isSkipping;
    final activeCount = (isPinned ? 1 : 0) + (isSkipping ? 1 : 0);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: hasModifier ? const Color(0xFF151923) : AppColors.card,
        border: Border.all(
          color: hasModifier ? _modifierColor.withValues(alpha: 0.8) : AppColors.cardBorder,
          width: hasModifier ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasModifier) ...[
            Row(
              children: [
                const Icon(Icons.layers_outlined, color: _modifierColor, size: 19),
                const SizedBox(width: 7),
                Expanded(
                  child: Text('TIME MODIFIERS',
                    style: AppTextStyles.heading(size: 12).copyWith(
                      color: _modifierColor, letterSpacing: 0.8,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: _modifierColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text('$activeCount ACTIVE',
                    style: AppTextStyles.label(size: 9).copyWith(
                      color: _modifierColor, fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text('Changes MoonGazer time, not your device clock',
              style: AppTextStyles.label(size: 10).copyWith(
                color: const Color(0xFFD1C7B5),
              ),
            ),
            const SizedBox(height: 12),
            if (isPinned) ...[
              _modifierRow(
                icon: Icons.event_available_outlined,
                color: _pinnedColor,
                title: 'CUSTOM DATE & TIME',
                description: _modifierDateFmt.format(localTime),
                status: 'ACTIVE',
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onEditDateTime,
                  icon: const Icon(Icons.edit_calendar_outlined, size: 15),
                  label: Text('EDIT DATE & TIME',
                    style: AppTextStyles.label(size: 10).copyWith(
                      color: _pinnedColor, fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
              if (isSkipping) const SizedBox(height: 8),
            ],
            if (isSkipping)
              _modifierRow(
                icon: Icons.fast_forward_rounded,
                color: _skipColor,
                title: 'TIME ACCELERATION',
                description: 'Advancing one simulated hour per real second',
                status: 'RUNNING',
              ),
            const SizedBox(height: 12),
          ],
          Text(hasModifier ? 'Displayed local time:' : 'Local time:',
            style: AppTextStyles.label(),
          ),
          const SizedBox(height: 3),
          Text(_localFmt.format(localTime),
            style: AppTextStyles.hero(size: 17).copyWith(
              color: isSkipping ? _skipColor : (isPinned ? _pinnedColor : AppColors.accent),
            ),
          ),
          const SizedBox(height: 8),
          Text('Universal time (GMT):', style: AppTextStyles.label()),
          const SizedBox(height: 2),
          Text('${_utcFmt.format(utcTime)} UTC', style: AppTextStyles.value()),
          if (hasModifier) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onBackToNow,
                icon: const Icon(Icons.my_location, size: 17),
                label: Text('CLEAR MODIFIERS · RETURN TO LIVE TIME',
                  style: AppTextStyles.label(size: 10).copyWith(
                    color: const Color(0xFF101010), fontWeight: FontWeight.w700,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _modifierColor,
                  foregroundColor: const Color(0xFF101010),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
