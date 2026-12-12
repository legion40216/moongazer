import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../core/astronomy/eclipse_calculator.dart';
import '../../core/astronomy/eclipse_visibility.dart';
import '../../core/models/geo_location.dart';
import '../../providers/providers.dart';
import '../../services/time_zone_service.dart';
import '../format.dart';
import '../theme/app_theme.dart';
import 'eclipse_diagram.dart';
import 'eclipse_info.dart';
import 'location_sheet.dart';

/// Draggable bottom sheet with the details of one eclipse.
Future<void> showEclipseSheet(BuildContext context, EclipseEvent event) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
    ),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .7,
      minChildSize: .4,
      maxChildSize: .95,
      builder: (context, controller) => SingleChildScrollView(
        controller: controller,
        child: Consumer(
          builder: (context, ref, _) {
            final state = ref.watch(moonStateProvider);
            return EclipseDetails(
              event: event,
              now: state.displayTime,
              location: state.location,
              onSetLocation: () => showLocationSheet(context),
            );
          },
        ),
      ),
    ),
  );
}

/// The sheet's content: what the eclipse is, how it works, a diagram, whether
/// it can be seen from [location], and a few facts.
class EclipseDetails extends StatefulWidget {
  final EclipseEvent event;
  final DateTime now;
  final GeoLocation? location;
  final VoidCallback onSetLocation;

  const EclipseDetails({
    super.key,
    required this.event,
    required this.now,
    required this.location,
    required this.onSetLocation,
  });

  @override
  State<EclipseDetails> createState() => _EclipseDetailsState();
}

class _EclipseDetailsState extends State<EclipseDetails> {
  // Visibility samples the Moon every two minutes of the eclipse, and the
  // sheet rebuilds on each clock tick, so keep it until the inputs change.
  LunarEclipseVisibility? _visibility;
  (DateTime, double, double)? _visibilityFor;

  LunarEclipseVisibility _lunar(GeoLocation loc) {
    final key = (widget.event.date, loc.latitude, loc.longitude);
    if (_visibilityFor != key) {
      _visibilityFor = key;
      _visibility = LunarEclipseVisibility.compute(
          widget.event, loc.latitude, loc.longitude);
    }
    return _visibility!;
  }

  /// A moment in the chosen place's time zone, with the zone's name.
  String _moment(DateTime utc, {bool withDate = true}) {
    final t = TimeZoneService.toZone(utc.toUtc(), widget.location?.timeZoneName);
    final pattern = withDate ? 'd MMM yyyy · HH:mm' : 'HH:mm';
    return '${DateFormat(pattern, 'en_US').format(t)} ${t.timeZoneName}';
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final info = eclipseInfo(event);
    final remaining = event.date.difference(widget.now);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textDim.withValues(alpha: .5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // ── Overview ──────────────────────────────────────────────
          Text('${event.typeLabel} ${event.title}',
              key: const Key('eclipseSheetTitle'),
              style: AppTextStyles.heading(size: 18)),
          const SizedBox(height: 6),
          Text('Peak: ${_moment(event.date)}',
              style: AppTextStyles.value(size: 12)),
          const SizedBox(height: 3),
          Text(
            remaining.isNegative
                ? 'Peak has passed'
                : '${formatShortCountdown(remaining)} to peak',
            style: AppTextStyles.label(size: 11)
                .copyWith(color: AppColors.accentDim),
          ),
          const SizedBox(height: 10),
          _body(info.summary),

          const _SectionTitle('How it works'),
          _body(info.howItWorks),
          const SizedBox(height: 12),
          EclipseDiagram(isSolar: event.isSolar, type: event.type),

          const _SectionTitle('Can I see it here?'),
          ...(event.isSolar ? _solarView() : _lunarView()),

          const _SectionTitle('Quick facts'),
          for (final fact in info.facts)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _body('•  $fact'),
            ),
        ],
      ),
    );
  }

  Widget _body(String text) => Text(text,
      style: AppTextStyles.label(size: 12).copyWith(height: 1.45));

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(text,
            style: AppTextStyles.label(size: 11)
                .copyWith(color: AppColors.textDim, height: 1.4)),
      );

  List<Widget> _solarView() => [
        _body('Visibility from your location is not calculated yet. The peak '
            'time above is for Earth as a whole, and only some regions see '
            'a solar eclipse.'),
        const SizedBox(height: 10),
        _body('Eye safety: never look at the Sun without certified solar '
            'filters (ISO 12312-2). Sunglasses are not enough, and binoculars '
            'or telescopes need their own filter over the front.'),
        _note('Clouds and local weather can also hide it.'),
      ];

  List<Widget> _lunarView() {
    final loc = widget.location;
    if (loc == null) {
      return [
        _body('Set your location to check whether the Moon is above your '
            'horizon during this eclipse.'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: widget.onSetLocation,
          icon: const Icon(Icons.location_on_outlined, size: 18),
          label: Text('Set location', style: AppTextStyles.value(size: 12)),
        ),
        _note('No solar filter is needed to watch a lunar eclipse.'),
      ];
    }

    final v = _lunar(loc);
    final shownPhase = switch (widget.event.type) {
      EclipseType.total => 'partial and total phases',
      EclipseType.partial => 'partial phase',
      _ => 'penumbral phase',
    };
    final altitude = v.altitudeDeg;

    return [
      Text(
        switch (v.visibility) {
          MoonVisibility.whole =>
            'Yes. The Moon is up for the whole $shownPhase.',
          MoonVisibility.partly =>
            'Partly. The Moon is up for some of the $shownPhase.',
          MoonVisibility.none =>
            'No. The Moon is below your horizon during the $shownPhase.',
        },
        key: const Key('eclipseVerdict'),
        style: AppTextStyles.value(size: 12),
      ),
      const SizedBox(height: 8),
      if (v.visibility != MoonVisibility.none) ...[
        _body('Watch from ${_moment(v.visibleFrom!)} to '
            '${_moment(v.visibleTo!)}.'),
        const SizedBox(height: 4),
        _body('Around ${_moment(v.bestTime!, withDate: false)}, look '
            '${compassPoint(v.azimuthDeg!)}, about '
            '${altitude!.clamp(0.0, 90.0).round()}° above the horizon.'),
        if (altitude < 10)
          _note('The Moon is very low, so buildings, hills or twilight may '
              'hide it.'),
      ],
      _note('Naked eyes are enough; binoculars show more. No solar filter is '
          'needed.'),
      _note('Based on ${loc.name}. This is where the Moon will be, not a '
          'weather forecast: clouds can still hide it.'),
    ];
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          text.toUpperCase(),
          style: AppTextStyles.label(size: 10).copyWith(
            color: AppColors.textDim,
            letterSpacing: 1.3,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
