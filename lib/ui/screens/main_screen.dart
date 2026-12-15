import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/clock/simulation_clock.dart';
import '../../core/models/hemisphere.dart';
import '../../core/models/moon_state.dart';
import '../../core/models/next_lunar_event.dart';
import '../../core/astronomy/moon_calculator.dart';
import '../../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/star_field_widget.dart';
import 'calendar_screen.dart';
import '../widgets/moon_canvas_widget.dart';
import '../widgets/date_time_picker.dart';
import '../widgets/attention_blink.dart';
import '../widgets/info_cards.dart';
import '../widgets/eclipse_sheet.dart';
import '../widgets/hemisphere_toggle.dart';
import '../widgets/moment_header.dart';
import '../widgets/explore_sheet.dart';
import '../widgets/nav_bar.dart';
import '../widgets/notification_panel.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/orbit_sheet.dart';
import '../widgets/phase_sheet.dart';
import '../widgets/upcoming_card.dart';
import '../widgets/infographic_cards.dart';
import '../widgets/real_world_time_panel.dart';
import '../widgets/time_offset_card.dart';
import '../widgets/location_sheet.dart';
import '../widgets/reminders_sheet.dart';
import '../widgets/tonight_sheet.dart';
import '../../providers/reminder_providers.dart';

final _localFmt = DateFormat('HH:mm:ss  d MMM yyyy');
final _utcFmt = DateFormat('HH:mm  d MMM yyyy');

final _lunarConditionsAnchor = GlobalKey();

void _openCalendar(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const CalendarScreen()),
  );
}

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> with WidgetsBindingObserver {
  final _scroll = ScrollController();

  // The cards an event in the Upcoming card or notifications can lead to.
  final _skyAnchor = GlobalKey<AttentionBlinkState>();
  final _phasesAnchor = GlobalKey<AttentionBlinkState>();
  final _orbitAnchor = GlobalKey<AttentionBlinkState>();
  final _eclipseAnchor = GlobalKey<AttentionBlinkState>();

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

  void _showLunarConditions() => _scrollTo(_lunarConditionsAnchor);

  void _scrollHome() => _scroll.animateTo(0,
      duration: const Duration(milliseconds: 450), curve: Curves.easeInOut);

  /// Shows the Phase timeline card, which draws the whole lunar cycle.
  Future<void> _showCycle() async {
    await _scrollTo(_phasesAnchor);
    if (mounted) _phasesAnchor.currentState?.blink();
  }

  /// Scrolls to the card for an event, then makes it blink so it is easy to
  /// pick out from its neighbours.
  Future<void> _showEvent(LunarEventKind kind) async {
    final anchor = switch (kind) {
      LunarEventKind.moonrise || LunarEventKind.moonset => _skyAnchor,
      LunarEventKind.perigee || LunarEventKind.apogee => _orbitAnchor,
      LunarEventKind.solarEclipse ||
      LunarEventKind.lunarEclipse =>
        _eclipseAnchor,
      LunarEventKind.newMoon ||
      LunarEventKind.firstQuarter ||
      LunarEventKind.fullMoon ||
      LunarEventKind.lastQuarter =>
        _phasesAnchor,
    };
    await _scrollTo(anchor);
    if (mounted) anchor.currentState?.blink();
  }

  Future<void> _scrollTo(GlobalKey anchor) async {
    final target = anchor.currentContext;
    if (target == null) return;
    await Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
      alignment: 0.08,
    );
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

    // Following the real clock: the header says all the VIEWING card would.
    final isIdle = clock.isLive && !clock.hasOffset;
    final viewingCard = _ViewingCard(
      key: const ValueKey('viewing'),
      viewing: state.displayTime,
      clock: clock,
      onChangeRate: notifier.setAccelerationRate,
      onBackToSelected: notifier.returnToSelectedDate,
    );

    // The real-world time strip sits at the top; reveal it when a modifier
    // is switched on or another moment is chosen.
    ref.listen(simulationClockProvider, (previous, next) {
      if (previous == null || next.isLive || !_scroll.hasClients) return;
      if (previous.isLive || previous.jumpCount != next.jumpCount) {
        _scroll.jumpTo(0);
      }
    });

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
                        // Live: the observation date. Away from live: the
                        // device's real-world time, ticking on its own.
                        MomentHeader(
                          key: const ValueKey('moment'),
                          viewing: isIdle ? state.displayTime : realTime,
                          isLive: isIdle,
                          realWorld: !isIdle,
                        ),
                        Padding(
                          key: const ValueKey('header-controls'),
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              HemisphereToggle(
                                isNorthern: state.isNorthernHemisphere,
                                onChanged: (north) => ref
                                    .read(settingsProvider.notifier)
                                    .setHemisphereMode(north
                                        ? HemisphereMode.north
                                        : HemisphereMode.south),
                              ),
                              const SizedBox(width: 6),
                              NotificationBell(
                                key: const Key('notificationBell'),
                                onEventTap: _showEvent,
                                onTonightTap: () =>
                                    showTonightSheet(context, realNight: true),
                              ),
                            ],
                          ),
                        ),
                        _HeroSection(
                          key: const ValueKey('hero'),
                          state: state,
                          onLunarFactTap: _showLunarConditions,
                        ),
                        // Keep Tonight's Summary directly beneath the Moon.
                        TonightButton(
                          isLive: clock.isLive && !clock.hasOffset,
                        ),
                        MoonStatusCard(key: _lunarConditionsAnchor, state: state),
                        // Keep a clear path back to the actual clock beside
                        // the time controls, not at the top of the screen.
                        if (!isIdle) ...[
                          RealWorldTimePanel(
                            onReturnToLive: notifier.returnToLive,
                          ),
                          const SizedBox(height: 2),
                        ],
                        // Shifts the time from wherever it is: now, the picked
                        // date, or the running Skip Time clock.
                        TimeOffsetCard(
                          // Keeps a drag alive as cards appear around it.
                          key: const ValueKey('time-source'),
                          offset: clock.offset,
                          enabled: true,
                          caption: clock.isPinned
                              ? 'Shifts from your picked date'
                              : clock.hasAcceleration
                                  ? 'Shifts the running time'
                                  : null,
                          baseLabel: clock.isPinned
                              ? 'PICKED DATE'
                              : clock.hasAcceleration
                                  ? 'RUN START'
                                  : 'NOW',
                          onChanged: notifier.setOffset,
                          onNudge: notifier.nudgeOffset,
                        ),
                        // The card goes under the controls in every mode, so it
                        // never pushes them down.
                        if (!isIdle) viewingCard,
                        UpcomingCard(
                          key: const ValueKey('upcoming'),
                          state: state,
                          onEventTap: _showEvent,
                          onPhaseTap: (phase) =>
                              showPhaseSheet(context, phase),
                          onViewCycle: _showCycle,
                        ),

                        const SizedBox(height: 4),

                        // ── Data cards ──────────────────────────────────
                        AttentionBlink(
                          key: _skyAnchor,
                          child: MoonTimesCard(
                            state: state,
                            onEditLocation: () => showLocationSheet(context),
                          ),
                        ),
                        AttentionBlink(
                          key: _phasesAnchor,
                          child: LunarEventsCard(
                            state: state,
                            onViewCalendar: () => _openCalendar(context),
                          ),
                        ),
                        AttentionBlink(
                          key: _orbitAnchor,
                          child: PeriapsisCard(
                            state: state,
                            onViewDetails: () => showOrbitSheet(context),
                          ),
                        ),
                        AttentionBlink(
                          key: _eclipseAnchor,
                          child: EclipseCard(
                            state: state,
                            onSelect: (event) =>
                                showEclipseSheet(context, event),
                          ),
                        ),
                        RemindersCard(
                          prefs: ref.watch(reminderPrefsProvider),
                          onManage: () => showRemindersSheet(context),
                        ),

                        const SizedBox(height: 80), // space above bottom bar
                      ],
                    ),
                  ),
                ),

                // ── Navigation, above the controls ───────────────────────
                MainNavBar(
                  onHome: _scrollHome,
                  onCalendar: () => _openCalendar(context),
                  onExplore: () => showExploreSheet(context),
                  onSettings: () => showSettingsSheet(context),
                ),

                // ── Sticky bottom controls ───────────────────────────────
                BottomControls(
                  isFast: clock.isFast,
                  isPinned: clock.isPinned,
                  isPlaying: clock.isLive || clock.isLivePlayback || clock.isSkipping,
                  soundOn: settings.soundEnabled,
                  onToggleSkip: () {
                    if (clock.isFast) {
                      notifier.stopSkip();
                    } else {
                      notifier.startSkip();
                    }
                  },
                  onTogglePlayback: () { if (clock.isLive || clock.isLivePlayback || clock.isSkipping) { notifier.pause(); } else { notifier.play(); } },
                  onPickDate: () => pickMoonDateTime(context, ref),
                  onToggleSound: () => toggleSound(ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Hero: moon canvas with the phase + hemisphere footer ─────────────────────

class _HeroSection extends StatelessWidget {
  final MoonState state;
  final VoidCallback onLunarFactTap;

  const _HeroSection({
    super.key,
    required this.state,
    required this.onLunarFactTap,
  });

  @override
  Widget build(BuildContext context) {
    final north = state.isNorthernHemisphere;

    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 252,
            width: double.infinity,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [...previous, if (current != null) current],
                ),
                child: KeyedSubtree(
                  key: ValueKey(north),
                  child: MoonCanvasWidget(
                    illumination: state.illumination,
                    elongation: state.elongation,
                    isNorthernHemisphere: north,
                    size: 220,
                    semanticLabel: 'Moon ${state.phase.label}, '
                        '${(state.illumination * 100).toStringAsFixed(1)} percent '
                        'illuminated',
                  ),
                ),
              ),
            ),
          ),
          // Footer sits below the Moon instead of overlaying its image.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                Flexible(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const Key('lunar-phase-summary'),
                      onTap: onLunarFactTap,
                      borderRadius: BorderRadius.circular(3),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.75),
                          border: Border.all(color: AppColors.cardBorder),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          state.phase.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.value(size: 12),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        north ? 'NORTHERN HEMISPHERE' : 'SOUTHERN HEMISPHERE',
                        key: const Key('hemisphere-caption'),
                        maxLines: 1,
                        style: AppTextStyles.label(size: 10).copyWith(
                          color: AppColors.accentDim,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Primary viewing card ────────────────────────────────────────────────────

/// Displays the offset/selected/simulated moment and owns the simulation
/// controls. Not shown on plain live time. The return-to-live control sits
/// beside the time-source controls.
class _ViewingCard extends StatelessWidget {
  final DateTime viewing;
  final ClockState clock;

  final ValueChanged<AccelerationRate> onChangeRate;
  final VoidCallback onBackToSelected;

  const _ViewingCard({
    super.key,
    required this.viewing,
    required this.clock,
    required this.onChangeRate,
    required this.onBackToSelected,
  });

  // Amber marks a manually selected/frozen moment; blue marks accelerated
  // time; green is used for live time, including when live time is paused.
  static const _selectedColor = AppColors.playbackSelected;
  static const _accelColor = AppColors.playbackAccelerated;

  Widget _badge(String text, Color color) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          border: Border.all(color: color.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(text,
            style: AppTextStyles.label(size: 9)
                .copyWith(color: color, fontWeight: FontWeight.w700)),
      );

  // The Skip Time speeds. "1x" is the normal pace, not a Skip speed.
  static final _skipRates =
      AccelerationRate.values.where((r) => r != AccelerationRate.real).toList();

  Widget _rateChip(AccelerationRate r) {
    final selected = r == clock.rate;
    return Expanded(
      child: Padding(
        padding: EdgeInsets.only(right: r == _skipRates.last ? 0 : 6),
        child: ChoiceChip(
          label: SizedBox(
            width: double.infinity,
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(r.label)),
          ),
          selected: selected,
          onSelected: (_) => onChangeRate(r),
          showCheckmark: false,
          labelPadding: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          labelStyle: AppTextStyles.label(size: 10).copyWith(
            color: selected ? AppColors.inkOnAccent : _accelColor,
            fontWeight: FontWeight.w700,
          ),
          selectedColor: _accelColor,
          backgroundColor: _accelColor.withValues(alpha: 0.08),
          side: BorderSide(
              color: _accelColor.withValues(alpha: selected ? 1 : 0.35)),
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
    // Keep accelerated time blue while it is running or paused.
    final clockColor = (isLive || clock.isLivePaused || clock.isLivePlayback)
        ? AppColors.accent
        : (clock.hasAcceleration ? _accelColor : _selectedColor);
    // Keep the selected preset's name visible while stopped on that exact
    // historical moment; it naturally disappears once simulated time moves.
    final eventTitle = clock.isPinned &&
            !clock.isSkipping &&
            !clock.isLivePlayback &&
            clock.selectedMoment != null &&
            clock.displayTime.isAtSameMomentAs(clock.selectedMoment!)
        ? presetAt(viewing.toUtc())?.label
        : null;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: clockColor.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.circular(9),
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
              // Each fact gets its own tag, so a chosen date stays marked
              // as SELECTED while time runs or is paused. Only going back to
              // live time clears it.
              if ((isLive || clock.isLivePlayback || clock.isLivePaused) &&
                  clock.hasOffset)
                _badge('OFFSET', AppColors.accent),
              if (clock.isPinned) _badge('SELECTED', _selectedColor),
              if (clock.hasAcceleration)
                _badge(clock.isAccelerationPaused ? 'PAUSED' : 'ACCELERATING',
                    _accelColor),
              if (clock.isLivePlayback) _badge('PLAYING', AppColors.accent),
              if (clock.isLivePaused && !clock.hasAcceleration)
                _badge('PAUSED', AppColors.accent),
            ],
          ),
          const SizedBox(height: 8),
          Text('Local time:', style: AppTextStyles.label()),
          const SizedBox(height: 3),
          Text(_localFmt.format(viewing.toLocal()),
              style: AppTextStyles.hero(size: 17).copyWith(color: clockColor)),
          const SizedBox(height: 8),
          Text('Universal time (GMT):', style: AppTextStyles.label()),
          const SizedBox(height: 2),
          Text('${_utcFmt.format(viewing.toUtc())} UTC',
              style: AppTextStyles.value()),
          // Speed choices while time is skipping (running or paused).
          if (clock.isFast) ...[
            const SizedBox(height: 10),
            Text('SPEED',
                style: AppTextStyles.label(size: 9).copyWith(
                  color: _accelColor,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                )),
            const SizedBox(height: 6),
            Row(children: [for (final r in _skipRates) _rateChip(r)]),
          ],
          // Only once the clock has moved away from the picked moment. Going
          // back to the present is the real-world panel's job, not a button
          // here.
          if (clock.isPinned &&
              clock.selectedMoment != null &&
              !clock.displayTime.isAtSameMomentAs(clock.selectedMoment!)) ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onBackToSelected,
                style: TextButton.styleFrom(
                  foregroundColor: _selectedColor,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Back to selected date'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
