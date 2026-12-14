import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../core/astronomy/eclipse_visibility.dart';
import '../../core/astronomy/julian_date.dart';
import '../../core/astronomy/moon_calculator.dart';
import '../../core/astronomy/rise_set_calculator.dart';
import '../../core/models/geo_location.dart';
import '../../core/models/next_lunar_event.dart';
import '../../providers/providers.dart';
import '../../services/time_zone_service.dart';
import '../format.dart';
import '../theme/app_theme.dart';
import 'detail_sheet.dart';
import 'location_sheet.dart';
import 'moon_phase_icon.dart';

/// Draggable bottom sheet with the details of one new, quarter or full moon.
Future<void> showPhaseSheet(BuildContext context, UpcomingLunarEvent phase) {
  return showDetailSheet(
    context,
    Consumer(
      builder: (context, ref, _) {
        final state = ref.watch(moonStateProvider);
        return PhaseDetails(
          phase: phase,
          now: state.displayTime,
          location: state.location,
          isNorthernHemisphere: state.isNorthernHemisphere,
          onSetLocation: () => showLocationSheet(context),
        );
      },
    ),
  );
}

/// The sheet's content: what the phase is, exactly when it happens, how far
/// away the Moon is then, and whether it can be seen from [location].
class PhaseDetails extends StatefulWidget {
  final UpcomingLunarEvent phase;
  final DateTime now;
  final GeoLocation? location;
  final bool isNorthernHemisphere;
  final VoidCallback onSetLocation;

  const PhaseDetails({
    super.key,
    required this.phase,
    required this.now,
    required this.location,
    required this.isNorthernHemisphere,
    required this.onSetLocation,
  });

  @override
  State<PhaseDetails> createState() => _PhaseDetailsState();
}

/// Where the Moon is from one place around the time of a phase.
class _Sky {
  final double altitudeDeg;
  final double azimuthDeg;
  final bool up;

  /// Moonrises and moonsets on that day, in order.
  final List<({String name, DateTime time, double azimuthDeg})> crossings;

  const _Sky(this.altitudeDeg, this.azimuthDeg, this.up, this.crossings);

  static _Sky compute(DateTime time, GeoLocation loc) {
    final lat = loc.latitude;
    final lon = loc.longitude;
    final jd = JulianDate.fromDateTime(time);
    final at = RiseSetCalculator.direction(jd, lat, lon);
    final day = TimeZoneService.localDayBounds(time, loc.timeZoneName);
    final events = RiseSetCalculator.crossingsBetween(
        day.startUtc, day.endUtc, lat, lon);
    ({String name, DateTime time, double azimuthDeg}) crossing(
            String name, DateTime t) =>
        (
          name: name,
          time: t,
          azimuthDeg: RiseSetCalculator.direction(
                  JulianDate.fromDateTime(t), lat, lon)
              .azimuthDeg,
        );
    return _Sky(
      at.altitudeDeg,
      at.azimuthDeg,
      RiseSetCalculator.horizonMargin(jd, lat, lon) > 0,
      [
        for (final t in events.rises) crossing('Moonrise', t),
        for (final t in events.sets) crossing('Moonset', t),
      ]..sort((a, b) => a.time.compareTo(b.time)),
    );
  }
}

class _PhaseDetailsState extends State<PhaseDetails> {
  // Finding rise and set samples the whole day, and the sheet rebuilds on
  // each clock tick, so keep it until the inputs change.
  _Sky? _sky;
  (DateTime, double, double, String?)? _skyFor;

  _Sky _skyAt(GeoLocation loc) {
    final key =
        (widget.phase.time, loc.latitude, loc.longitude, loc.timeZoneName);
    if (_skyFor != key) {
      _skyFor = key;
      _sky = _Sky.compute(widget.phase.time, loc);
    }
    return _sky!;
  }

  /// A moment formatted in the chosen place's time zone.
  String _format(DateTime utc, String pattern) {
    final t = TimeZoneService.toZone(utc.toUtc(), widget.location?.timeZoneName);
    return DateFormat(pattern, 'en_US').format(t);
  }

  String _zone(DateTime utc) =>
      TimeZoneService.toZone(utc.toUtc(), widget.location?.timeZoneName)
          .timeZoneName;

  String get _about {
    final right = widget.isNorthernHemisphere ? 'right' : 'left';
    final left = widget.isNorthernHemisphere ? 'left' : 'right';
    return switch (widget.phase.kind) {
      LunarEventKind.newMoon => 'The Moon is roughly between Earth and the '
          'Sun, so the side facing us is unlit. The dark nights around it are '
          'good for stargazing.',
      LunarEventKind.firstQuarter => 'The Moon is a quarter of the way through '
          'its cycle. The $right half of its face looks lit, and it grows each '
          'night until it is full.',
      LunarEventKind.fullMoon => 'Earth is roughly between the Sun and the '
          'Moon, so we see the whole of its sunlit side.',
      _ => 'The Moon is three quarters of the way through its cycle. The $left '
          'half of its face looks lit, and it shrinks each night towards the '
          'next new Moon.',
    };
  }

  /// When this phase is usually in the sky.
  String get _habit => switch (widget.phase.kind) {
        LunarEventKind.firstQuarter =>
          'A first quarter Moon is usually best seen in the evening and sets '
              'around midnight.',
        LunarEventKind.fullMoon =>
          'A full Moon is usually up most of the night, from about sunset to '
              'sunrise.',
        _ => 'A last quarter Moon usually rises around midnight and is best '
            'seen in the morning.',
      };

  @override
  Widget build(BuildContext context) {
    final phase = widget.phase;
    final position = MoonCalculator.calculate(phase.time);
    final remaining = phase.time.difference(widget.now);

    return DetailSheetBody(
      children: [
        Center(
          child: MoonPhaseIcon(
            elongation: phaseElongation(phase.kind) ?? 0,
            isNorthernHemisphere: widget.isNorthernHemisphere,
            size: 96,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: Text(phase.kind.label,
              key: const Key('phaseSheetTitle'),
              textAlign: TextAlign.center,
              style: AppTextStyles.heading(size: 20)),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: Text(
            [
              '${(position.illumination * 100).round()}% lit',
              remaining.isNegative
                  ? 'passed'
                  : 'in ${formatShortCountdown(remaining)}',
            ].join(' · '),
            key: const Key('phaseSheetSummary'),
            textAlign: TextAlign.center,
            style: AppTextStyles.label(size: 11)
                .copyWith(color: AppColors.accentDim),
          ),
        ),
        SheetSectionTitle('What is a ${phase.kind.label}?'),
        SheetText(_about),
        const SheetSectionTitle('Exact date and time'),
        Text(
          '${_format(phase.time, 'd MMM yyyy · HH:mm')} ${_zone(phase.time)}',
          style: AppTextStyles.value(size: 12),
        ),
        const SheetSectionTitle('Moon distance'),
        Text(formatKm(position.distanceKm),
            style: AppTextStyles.value(size: 12)),
        const SizedBox(height: 4),
        const SheetText('From Earth at that moment. The average is about '
            '384,400 km.'),
        const SheetSectionTitle('Visibility from your location'),
        ..._visibility(),
      ],
    );
  }

  List<Widget> _visibility() {
    if (widget.phase.kind == LunarEventKind.newMoon) {
      return const [
        SheetText('The new Moon can\'t normally be seen: it is close to the '
            'Sun in the sky.'),
      ];
    }
    final loc = widget.location;
    if (loc == null) {
      return [
        const SheetText('Set your location to see when the Moon rises and sets '
            'that day.'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: widget.onSetLocation,
          icon: const Icon(Icons.location_on_outlined, size: 18),
          label: Text('Set location', style: AppTextStyles.value(size: 12)),
        ),
      ];
    }

    final sky = _skyAt(loc);
    return [
      Text(
        sky.up
            ? 'At the exact moment the Moon is above your horizon: '
                '${sky.altitudeDeg.clamp(0.0, 90.0).round()}° up in the '
                '${compassPoint(sky.azimuthDeg)}.'
            : 'At the exact moment the Moon is below your horizon.',
        key: const Key('phaseVerdict'),
        style: AppTextStyles.value(size: 12),
      ),
      const SizedBox(height: 8),
      SheetText('On ${_format(widget.phase.time, 'd MMM')}:'),
      for (final c in sky.crossings)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: SheetText('${c.name} ${_format(c.time, 'HH:mm')} in the '
              '${compassPoint(c.azimuthDeg)}'),
        ),
      if (sky.crossings.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: SheetText('No moonrise or moonset that day.'),
        ),
      const SizedBox(height: 8),
      SheetText(_habit),
      const SizedBox(height: 8),
      Text(
        'Based on ${loc.name}. Clouds can still hide it.',
        style: AppTextStyles.label(size: 11)
            .copyWith(color: AppColors.textDim, height: 1.4),
      ),
    ];
  }
}
