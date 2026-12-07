import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/clock/simulation_clock.dart';
import '../../core/models/hemisphere.dart';
import '../../core/models/moon_state.dart';
import '../../core/astronomy/moon_calculator.dart';
import '../../providers/providers.dart';
import '../../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/star_field_widget.dart';
import 'calendar_screen.dart';
import '../widgets/moon_canvas_widget.dart';
import '../widgets/date_time_picker.dart';
import '../widgets/info_cards.dart';
import '../widgets/real_world_time_panel.dart';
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

class _MainScreenState extends ConsumerState<MainScreen> with WidgetsBindingObserver {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final clock = ref.read(simulationClockProvider.notifier);
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.hidden) {
      clock.onBackground();
    } else if (state == AppLifecycleState.resumed) {
      clock.onForeground();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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

    // The real-world time strip sits at the top; reveal it when a modifier
    // is switched on or another moment is chosen.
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
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scroll,
                    physics: Theme.of(context).platform == TargetPlatform.iOS
                        ? const BouncingScrollPhysics()
                        : const ClampingScrollPhysics(),
                    child: Column(
                      children: [
                        // The real-world reference appears only while the
                        // user is away from live time. The Moon remains first
                        // in the main content, followed by the primary VIEWING
                        // panel and its simulation controls.
                        if (!clock.isLive) ...[
                          RealWorldTimePanel(now: realTime),
                          const SizedBox(height: 8),
                        ],
                        hero,
                        const SizedBox(height: 8),
                        _ViewingCard(
                          viewing: state.displayTime,
                          clock: clock,
                          onChangeRate: notifier.setAccelerationRate,
                          onPauseResume: () => clock.isSkipping || clock.isLive ? notifier.pause() : notifier.play(),
                          onClearDate: notifier.clearCustomDateTime,
                          onBackToNow: notifier.returnToLive,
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
                  isFast: clock.isFast,
                  isPinned: clock.isPinned,
                  isPlaying: clock.isLive || clock.isSkipping,
                  isNorthern: state.isNorthernHemisphere,
                  soundOn: settings.soundEnabled,
                  onToggleSkip: () {
                    if (clock.isFast) {
                      notifier.stopSkip();
                    } else {
                      notifier.startSkip();
                    }
                  },
                  onTogglePlayback: () { if (clock.isLive || clock.isSkipping) { notifier.pause(); } else { notifier.play(); } },
                  onSelectHemisphere: (north) => ref.read(settingsProvider.notifier).setHemisphereMode(north ? HemisphereMode.north : HemisphereMode.south),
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

// ── Primary viewing card ────────────────────────────────────────────────────

/// Displays the selected/simulated moment and owns all simulation controls.
/// The real-world reference above the Moon is intentionally informational only.
class _ViewingCard extends StatelessWidget {
  final DateTime viewing;
  final ClockState clock;
  final ValueChanged<AccelerationRate> onChangeRate;
  final VoidCallback onPauseResume;
  final VoidCallback onClearDate;
  final VoidCallback onBackToNow;

  const _ViewingCard({
    required this.viewing,
    required this.clock,
    required this.onChangeRate,
    required this.onPauseResume,
    required this.onClearDate,
    required this.onBackToNow,
  });

  Widget _rateChip(AccelerationRate rate) {
    final selected = rate == clock.rate;
    return Expanded(
      child: Padding(
        padding: EdgeInsets.only(
            right: rate == AccelerationRate.values.last ? 0 : 4),
        child: ChoiceChip(
          label: SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(rate.label),
            ),
          ),
          selected: selected,
          onSelected: (_) => onChangeRate(rate),
          showCheckmark: false,
          labelPadding: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(horizontal: 3),
          labelStyle: AppTextStyles.mono(
            size: 9,
            color: selected ? AppColors.background : AppColors.textSecondary,
            weight: FontWeight.w700,
          ),
          selectedColor: AppColors.accentDim,
          backgroundColor: AppColors.background,
          side: BorderSide(
              color: selected ? AppColors.accentDim : AppColors.cardBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLive = clock.isLive;
    final isRunning = clock.isSkipping;
    // Keep the selected preset's name visible while stopped on that exact
    // historical moment; it naturally disappears once simulated time moves.
    final eventTitle = clock.isPinned && !clock.isSkipping
        ? presetAt(viewing.toUtc())?.label
        : null;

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
          if (eventTitle != null) ...[
            Text(eventTitle,
                style: AppTextStyles.heading(size: 13).copyWith(
                  color: AppColors.accent,
                )),
            const SizedBox(height: 7),
          ],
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
                      color: AppColors.accent, fontWeight: FontWeight.w700),
                ),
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
          if (!isLive) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Text('TIME ACCELERATION',
                style: AppTextStyles.label(size: 10)),
            const SizedBox(height: 6),
            Row(children: [
              for (final rate in AccelerationRate.values) _rateChip(rate),
            ]),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: onPauseResume,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accent,
                    side: const BorderSide(color: AppColors.accentDim),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4)),
                  ),
                  child: Text(isRunning ? 'Pause' : 'Resume'),
                ),
                if (clock.isPinned)
                  TextButton(
                    onPressed: onClearDate,
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        visualDensity: VisualDensity.compact),
                    child: const Text('Clear date'),
                  ),
                TextButton(
                  onPressed: onBackToNow,
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      visualDensity: VisualDensity.compact),
                  child: const Text('Back to now'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
