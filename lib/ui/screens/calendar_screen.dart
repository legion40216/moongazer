import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/astronomy/moon_calculator.dart';
import '../../core/astronomy/phase_calendar.dart';
import '../../core/clock/simulation_clock.dart';
import '../../providers/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/moon_phase_icon.dart';

/// A month of Moon phases. Tap a day to show the Moon on that day; days with
/// a new, quarter or full moon jump to the exact moment of that phase.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  // The month being shown, as months since year 0 (year * 12 + month - 1).
  late int _index;

  static final int _firstIndex = ClockRange.first.year * 12;
  static final int _lastIndex = ClockRange.last.year * 12 + 11;

  @override
  void initState() {
    super.initState();
    // Open on the month the main screen is showing.
    _index = _indexOf(ref.read(simulationClockProvider).displayTime);
  }

  static int _indexOf(DateTime t) {
    final l = t.toLocal();
    return l.year * 12 + l.month - 1;
  }

  int get _year => _index ~/ 12;
  int get _month => _index % 12 + 1;

  void _go(int delta) {
    final next = _index + delta;
    if (next < _firstIndex || next > _lastIndex) return;
    setState(() => _index = next);
  }

  void _select(CalendarDay day) {
    final notifier = ref.read(simulationClockProvider.notifier);
    final clock = ref.read(simulationClockProvider);
    final today = DateUtils.dateOnly(notifier.realNow());

    if (day.eventTime != null) {
      // The exact moment of the phase.
      notifier.jumpTo(day.eventTime!);
    } else if (DateUtils.isSameDay(day.date, today)) {
      // Today means now.
      notifier.returnToLive();
    } else {
      // Same time of day the date picker would offer.
      final basis = clock.isPinned ? clock.displayTime : notifier.realNow();
      notifier.jumpTo(DateTime(
          day.date.year, day.date.month, day.date.day, basis.hour, basis.minute));
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final northern = ref.watch(moonStateProvider).isNorthernHemisphere;
    final viewing =
        DateUtils.dateOnly(ref.watch(simulationClockProvider).displayTime.toLocal());
    final today = DateUtils.dateOnly(
        ref.read(simulationClockProvider.notifier).realNow());

    final days = PhaseCalendar.month(_year, _month);
    final loc = MaterialLocalizations.of(context);
    final firstWeekday = loc.firstDayOfWeekIndex; // 0 = Sunday
    // Weekday of the 1st as 0 = Sunday … 6 = Saturday.
    final offset = (days.first.date.weekday % 7 - firstWeekday + 7) % 7;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.accent,
        title: Text('PHASE CALENDAR', style: AppTextStyles.heading(size: 13)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          child: Column(
            children: [
              _header(),
              const SizedBox(height: 10),
              Row(children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Center(
                      child: Text(
                        loc.narrowWeekdays[(firstWeekday + i) % 7],
                        style: AppTextStyles.label(size: 11),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 6),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 0.66,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                children: [
                  for (var i = 0; i < offset; i++) const SizedBox.shrink(),
                  for (final d in days)
                    _DayCell(
                      day: d,
                      northern: northern,
                      isToday: DateUtils.isSameDay(d.date, today),
                      isViewed: DateUtils.isSameDay(d.date, viewing),
                      onTap: () => _select(d),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Phases are shown for local noon. Days with a new, quarter or '
                'full moon open at the exact moment. Times are in your time zone.',
                textAlign: TextAlign.center,
                style: AppTextStyles.label(size: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final title = DateFormat('MMMM yyyy').format(DateTime(_year, _month));
    final realNow = ref.read(simulationClockProvider.notifier).realNow();
    final onCurrentMonth = _index == _indexOf(realNow);
    return Row(
      children: [
        IconButton(
          key: const Key('cal-prev'),
          tooltip: 'Previous month',
          onPressed: _index > _firstIndex ? () => _go(-1) : null,
          icon: const Icon(Icons.chevron_left),
          color: AppColors.accent,
        ),
        Expanded(
          child: Center(
            child: Text(title, style: AppTextStyles.value(size: 16)),
          ),
        ),
        if (!onCurrentMonth)
          TextButton(
            onPressed: () => setState(() => _index = _indexOf(realNow)),
            child: const Text('Today'),
          ),
        IconButton(
          key: const Key('cal-next'),
          tooltip: 'Next month',
          onPressed: _index < _lastIndex ? () => _go(1) : null,
          icon: const Icon(Icons.chevron_right),
          color: AppColors.accent,
        ),
      ],
    );
  }
}

String _eventLabel(PhaseEventType t) {
  switch (t) {
    case PhaseEventType.newMoon:
      return 'New';
    case PhaseEventType.firstQuarter:
      return '1st Q';
    case PhaseEventType.fullMoon:
      return 'Full';
    case PhaseEventType.lastQuarter:
      return 'Last Q';
  }
}

class _DayCell extends StatelessWidget {
  final CalendarDay day;
  final bool northern;
  final bool isToday;
  final bool isViewed;
  final VoidCallback onTap;

  const _DayCell({
    required this.day,
    required this.northern,
    required this.isToday,
    required this.isViewed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasEvent = day.event != null;
    return Semantics(
      button: true,
      label: '${DateFormat('d MMMM').format(day.date)}, ${day.phase.label}, '
          '${(day.illumination * 100).round()} percent lit',
      child: InkWell(
        key: Key('cal-day-${day.date.day}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          decoration: BoxDecoration(
            color: isViewed ? AppColors.accentFaint : AppColors.card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isToday
                  ? AppColors.accent
                  : hasEvent
                      ? AppColors.accentDim.withValues(alpha: 0.5)
                      : AppColors.cardBorder,
              width: isToday ? 1.6 : 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Column(
            children: [
              Text('${day.date.day}',
                  style: AppTextStyles.value(size: 12).copyWith(
                    color: isToday ? AppColors.accent : AppColors.textSecondary,
                  )),
              // The Moon takes what is left between the two labels, so a
              // narrow phone or larger text shrinks it instead of overflowing.
              Expanded(
                child: LayoutBuilder(builder: (context, space) {
                  return Center(
                    child: MoonPhaseIcon(
                      elongation: day.elongation,
                      isNorthernHemisphere: northern,
                      size: math.min(
                          36.0,
                          math.min(space.maxWidth - 6, space.maxHeight)),
                    ),
                  );
                }),
              ),
              SizedBox(
                height: 12,
                child: hasEvent
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(_eventLabel(day.event!),
                            style: AppTextStyles.label(size: 9).copyWith(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w700,
                            )),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${(day.illumination * 100).round()}%',
                          style: AppTextStyles.label(size: 9).copyWith(
                            color: AppColors.textDim,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
