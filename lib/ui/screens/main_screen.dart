import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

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
import '../widgets/app_header.dart';
import '../widgets/observation_panel.dart';
import '../widgets/location_sheet.dart';
import '../widgets/reminders_sheet.dart';
import '../../providers/reminder_providers.dart';

final _localFmt = DateFormat('HH:mm:ss  d MMM yyyy');
final _utcFmt = DateFormat('HH:mm  d MMM yyyy');

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(moonStateProvider);
    final realTime = ref.watch(realTimeProvider).value ?? DateTime.now();
    final settings = ref.watch(settingsProvider);
    final clock = ref.watch(simulationClockProvider);
    final notifier = ref.read(simulationClockProvider.notifier);
    final screenSize = MediaQuery.of(context).size;

    // The observation panel sits at the top, so bring it into view when a
    // modifier is switched on or another moment is chosen.
    ref.listen(simulationClockProvider, (previous, next) {
      if (previous == null || next.isLive || !_scroll.hasClients) return;
      if (previous.isLive || previous.jumpCount != next.jumpCount) {
        _scroll.jumpTo(0);
      }
    });

    // Keyed so the moon keeps its state when the panel appears above it.
    final hero = _HeroSection(key: const ValueKey('hero'), state: state);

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
                AppHeader(
                  isNorthern: state.isNorthernHemisphere,
                  // Picks a hemisphere explicitly; "Auto" can be restored
                  // from the location sheet.
                  onSelectHemisphere: (north) => ref
                      .read(settingsProvider.notifier)
                      .setHemisphereMode(
                          north ? HemisphereMode.north : HemisphereMode.south),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scroll,
                    physics: Theme.of(context).platform == TargetPlatform.iOS
                        ? const BouncingScrollPhysics()
                        : const ClampingScrollPhysics(),
                    child: Column(
                      children: [
                        // ── Which moment the screen shows ───────────────
                        // Live: moon, then the VIEWING card. With a modifier:
                        // the observation panel comes first.
                        if (clock.isLive) ...[
                          hero,
                          const SizedBox(height: 8),
                          _ViewingCard(viewing: state.displayTime),
                        ] else ...[
                          ObservationPanel(
                            viewing: state.displayTime,
                            now: realTime,
                            // Only while standing still on the event itself.
                            eventTitle: clock.isSkipping
                                ? null
                                : presetAt(clock.displayTime)?.label,
                            isRunning: clock.isSkipping,
                            showClearDate: clock.isPinned && clock.isFast,
                            rate: clock.rate,
                            onChangeRate: notifier.setAccelerationRate,
                            onPauseResume: () => clock.isSkipping
                                ? notifier.pauseSkip()
                                : notifier.play(),
                            onClearDate: notifier.clearCustomDateTime,
                            onBackToNow: notifier.returnToLive,
                          ),
                          hero,
                          const SizedBox(height: 8),
                        ],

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
                  isFast: clock.isFast,
                  isPinned: clock.isPinned,
                  soundOn: settings.soundEnabled,
                  onToggleSkip: () {
                    if (clock.isFast) {
                      notifier.stopSkip();
                    } else {
                      notifier.startSkip();
                    }
                  },
                  onPickDate: () => pickMoonDateTime(context, ref),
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

  const _HeroSection({super.key, required this.state});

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

// ── Viewing card (live) ────────────────────────────────────────────────────────

/// The live clock, local and UTC. As soon as a date is selected or time is
/// being run, [ObservationPanel] takes its place.
class _ViewingCard extends StatelessWidget {
  final DateTime viewing;

  const _ViewingCard({required this.viewing});

  @override
  Widget build(BuildContext context) {
    return Container(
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
          Row(
            children: [
              Expanded(
                child: Text('VIEWING',
                    style: AppTextStyles.heading(size: 11).copyWith(
                      color: AppColors.textPrimary,
                      letterSpacing: 0.6,
                    )),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.14),
                  border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.55)),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                    isLive
                        ? 'LIVE'
                        : isRunning
                            ? 'ACCELERATING'
                            : clock.isAccelerationPaused
                                ? 'PAUSED'
                                : 'SELECTED',
                    style: AppTextStyles.label(size: 9).copyWith(
                        color: AppColors.accent, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('Local time:', style: AppTextStyles.label()),
          const SizedBox(height: 3),
          Text(_localFmt.format(viewing.toLocal()),
              style: AppTextStyles.hero(size: 17)),
          const SizedBox(height: 8),
          Text('Universal time (GMT):', style: AppTextStyles.label()),
          const SizedBox(height: 2),
          Text('${_utcFmt.format(viewing.toUtc())} UTC',
              style: AppTextStyles.value()),
        ],
      ),
    );
  }
}
