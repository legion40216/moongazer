import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/models/geo_location.dart';
import '../../core/models/moon_state.dart';
import '../../core/astronomy/moon_calculator.dart';
import '../../core/tonight/plain_language.dart';
import '../../core/tonight/tonight_summary.dart';
import '../../providers/providers.dart';
import '../../providers/tonight_notification_provider.dart';
import '../../services/time_zone_service.dart';
import '../theme/app_theme.dart';
import 'location_sheet.dart';
import 'moon_altitude_chart.dart';
import 'moon_phase_icon.dart';

final _clockFmt = DateFormat('HH:mm', 'en_US');
final _dayFmt = DateFormat('d MMM', 'en_US');

/// Bottom sheet that sums up one night in everyday words: the night being
/// viewed, or with [realNight] the real one whatever date is on screen.
Future<void> showTonightSheet(BuildContext context, {bool realNight = false}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
    ),
    builder: (_) => _TonightSheet(realNight: realNight),
  );
}

/// The row on the main screen that opens the sheet.
class TonightButton extends ConsumerWidget {
  final bool isLive;

  const TonightButton({super.key, required this.isLive});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notification = ref.watch(tonightNotificationProvider);
    if (notification.dismissed) return const SizedBox.shrink();

    return Dismissible(
      key: const ValueKey('tonight-summary-home'),
      direction: DismissDirection.horizontal,
      onDismissed: (_) =>
          ref.read(tonightNotificationProvider.notifier).dismiss(),
      background: const SizedBox.shrink(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: AppColors.accentFaint,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                key: const Key('open-tonight'),
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  final notifier =
                      ref.read(tonightNotificationProvider.notifier);
                  notifier.dismiss();
                  notifier.markRead();
                  showTonightSheet(context);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: AppColors.accent.withValues(alpha: .5)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.nights_stay_outlined,
                          size: 20, color: AppColors.accent),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                isLive ? "Tonight's summary" : 'Night summary',
                                style: AppTextStyles.heading(size: 14)),
                            const SizedBox(height: 2),
                            Text(
                                isLive
                                    ? 'What the night sky will give you, in plain words'
                                    : 'The night sky on your chosen date',
                                style: AppTextStyles.label(size: 10)),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward,
                          size: 16, color: AppColors.accentDim),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  'SWIPE TO DISMISS',
                  key: const Key('tonightSwipeHint'),
                  style: AppTextStyles.label(size: 8).copyWith(
                    color: AppColors.textDim,
                    letterSpacing: .8,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TonightSheet extends ConsumerStatefulWidget {
  final bool realNight;

  const _TonightSheet({required this.realNight});

  @override
  ConsumerState<_TonightSheet> createState() => _TonightSheetState();
}

class _TonightSheetState extends ConsumerState<_TonightSheet> {
  // A night is a few hundred ephemeris evaluations: compute it once per night
  // and place, not on every clock tick.
  TonightSummary? _summary;
  GeoLocation? _location;

  TonightSummary _summaryFor(DateTime utc, GeoLocation location) {
    final cached = _summary;
    if (cached != null && _location == location && cached.covers(utc)) {
      return cached;
    }
    _location = location;
    return _summary = TonightSummary.compute(utc, location);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(moonStateProvider);
    final clock = ref.watch(simulationClockProvider);
    final isLive =
        widget.realNight || (clock.isLive && !clock.hasOffset);
    final now = widget.realNight
        ? ref.watch(realTimeProvider).value ?? DateTime.now()
        : state.displayTime;
    final location = state.location;
    final summary =
        location == null ? null : _summaryFor(now.toUtc(), location);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          key: const Key('tonightSheet'),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(isLive ? 'TONIGHT' : 'NIGHT SUMMARY',
                  style: AppTextStyles.heading(size: 13)),
              if (summary != null && location != null)
                ..._night(summary, location, state, now)
              else
                ..._noLocation(state, now),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _noLocation(MoonState state, DateTime now) {
    final moon = MoonCalculator.calculate(now);
    return [
        const SizedBox(height: 14),
        _PhaseHeader(
          phase: moon.phase,
          illumination: moon.illumination,
          elongation: moon.elongation,
          isNorthern: state.isNorthernHemisphere,
        ),
        const SizedBox(height: 16),
        Text(
          'Set your location to see when it gets dark and when the Moon is in '
          'your sky.',
          style: AppTextStyles.label(size: 12),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => showLocationSheet(context),
            icon: const Icon(Icons.location_on_outlined, size: 18),
            label:
                Text('Set location', style: AppTextStyles.value(size: 12)),
          ),
        ),
      ];
  }

  List<Widget> _night(TonightSummary s, GeoLocation location,
      MoonState state, DateTime now) {
    final zone = location.timeZoneName;
    DateTime local(DateTime utc) => TimeZoneService.toZone(utc, zone);
    String clock(DateTime utc) => _clockFmt.format(local(utc));
    String dated(DateTime utc) => _dayFmt.format(local(utc));

    final headline = tonightHeadline(s, clock);
    final peak = s.moonPeak;
    final upAtStart = s.moon.samples.first.isUp;
    final upAtEnd = s.moon.samples.last.isUp;
    final normal = s.kind == NightKind.normal;

    final comesUp = s.moon.hasRise
        ? s.moon.rises.map(clock).join(', ')
        : upAtStart
            ? 'Already up'
            : 'Not tonight';
    final goesDown = s.moon.hasSet
        ? s.moon.sets.map(clock).join(', ')
        : upAtEnd
            ? 'Stays up'
            : 'Not tonight';

    final String darkValue;
    final String darkHelp;
    if (!s.getsFullyDark) {
      darkValue = 'None';
      darkHelp = 'The Sun stays too close to the horizon for a fully dark sky.';
    } else if (s.darkSpans.isEmpty) {
      darkValue = 'None';
      darkHelp = 'The Moon is up while it is dark, and its light hides faint '
          'stars.';
    } else {
      darkValue = s.darkSpans
          .map((d) => '${clock(d.start)} – ${clock(d.end)}')
          .join(', ');
      darkHelp = 'No sunlight and no Moon: the best time to see faint stars.';
    }

    return [
      const SizedBox(height: 2),
      Text('Night of ${_dayFmt.format(s.eveningDate)} · ${location.name}',
          style: AppTextStyles.label(size: 10)),
      const SizedBox(height: 14),
      Text(headline,
          key: const Key('tonightHeadline'),
          style: AppTextStyles.heading(size: 18)),
      const SizedBox(height: 16),
      _PhaseHeader(
        phase: s.phase,
        illumination: s.illumination,
        elongation: s.elongation,
        isNorthern: state.isNorthernHemisphere,
      ),
      const SizedBox(height: 18),
      MoonAltitudeChart(
        trajectory: s.moon,
        nowUtc: now.toUtc(),
        elongation: s.elongation,
        isNorthernHemisphere: state.isNorthernHemisphere,
        timeZoneName: zone,
        semanticsLabel: 'Height of the Moon through the night. $headline',
      ),
      const SizedBox(height: 4),
      Text(
        'The curve is the Moon\'s height through the night. Where it is solid '
        'green, the Moon is in your sky.',
        style: AppTextStyles.label(size: 10),
      ),
      const SizedBox(height: 16),
      if (normal) ...[
        _Fact(
          label: 'Night',
          value: '${clock(s.startUtc)} – ${clock(s.endUtc)}',
          help: 'From sunset to sunrise.',
        ),
      ],
      _Fact(
        label: 'Moonrise',
        value: comesUp,
        help: 'When the Moon comes up over the horizon.',
      ),
      _Fact(
        label: 'Moonset',
        value: goesDown,
        help: 'When the Moon goes down below the horizon.',
      ),
      if (peak != null)
        _Fact(
          label: 'Highest',
          value: '${clock(peak.timeUtc)} · ${peak.altitudeDeg.round()}°',
          help: 'The Moon is ${heightInWords(peak.altitudeDeg)} then. 0° is '
              'the horizon, 90° is straight overhead.',
        ),
      _Fact(label: 'Dark sky', value: darkValue, help: darkHelp),
      const SizedBox(height: 4),
      const Divider(height: 1),
      const SizedBox(height: 14),
      if (s.events.isEmpty)
        Text('No special Moon events tonight.',
            style: AppTextStyles.label(size: 12))
      else ...[
        Text('HAPPENING TONIGHT', style: AppTextStyles.label(size: 9)),
        for (final event in s.events) ...[
          const SizedBox(height: 10),
          Text('${event.kind.label} · ${clock(event.time)}',
              style: AppTextStyles.value(size: 12)),
          const SizedBox(height: 2),
          Text(eventExplanation(s, event),
              style: AppTextStyles.label(size: 11)),
        ],
      ],
      const SizedBox(height: 12),
      Text(
        'Coming next: ${s.nextPhase.kind.label} on ${dated(s.nextPhase.time)}.',
        style: AppTextStyles.label(size: 12),
      ),
      const SizedBox(height: 12),
      Text(
        'Times are ${location.name} time. Clouds can hide the sky, and this '
        'app does not check the weather.',
        style: AppTextStyles.label(size: 10)
            .copyWith(color: AppColors.textDim),
      ),
    ];
  }
}

/// The Moon's picture, phase name, lit share and what those words mean.
class _PhaseHeader extends StatelessWidget {
  final MoonPhase phase;
  final double illumination;
  final double elongation;
  final bool isNorthern;

  const _PhaseHeader({
    required this.phase,
    required this.illumination,
    required this.elongation,
    required this.isNorthern,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MoonPhaseIcon(
          elongation: elongation,
          isNorthernHemisphere: isNorthern,
          size: 44,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${phase.label} · ${(illumination * 100).round()}% lit',
                  key: const Key('tonightPhase'),
                  style: AppTextStyles.value(size: 13)),
              const SizedBox(height: 4),
              Text(phaseExplanation(phase),
                  style: AppTextStyles.label(size: 11)),
              const SizedBox(height: 4),
              Text('"% lit" is how much of the face you see is bright.',
                  style: AppTextStyles.label(size: 10)
                      .copyWith(color: AppColors.textDim)),
            ],
          ),
        ),
      ],
    );
  }
}

/// One labelled value with a sentence saying what it means.
class _Fact extends StatelessWidget {
  final String label;
  final String value;
  final String help;

  const _Fact({required this.label, required this.value, required this.help});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTextStyles.label(size: 12)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(value,
                    textAlign: TextAlign.right,
                    style: AppTextStyles.value(size: 12)),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(help,
              style: AppTextStyles.label(size: 10)
                  .copyWith(color: AppColors.textDim)),
        ],
      ),
    );
  }
}
