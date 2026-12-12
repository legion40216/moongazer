import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../core/astronomy/moon_trajectory.dart';
import '../../core/models/geo_location.dart';
import '../../core/models/moon_state.dart';
import '../../core/notifications/reminder_models.dart';
import '../../services/time_zone_service.dart';
import '../theme/app_theme.dart';
import 'moon_altitude_chart.dart';

// ── Shared formatters ────────────────────────────────────────────────────────

final _dateFmt = DateFormat('d MMM yyyy');
final _timeFmt = DateFormat('HH:mm');


/// "in 121d 3h 12m" — mirrors the original's days/hours/minutes formatter.
String formatCountdown(DateTime from, DateTime to) {
  final d = to.difference(from);
  if (d.isNegative) return '';
  final days = d.inDays;
  final hours = d.inHours % 24;
  final mins = d.inMinutes % 60;
  return 'in ${days}d ${hours}h ${mins}m';
}

// ── Card shell ───────────────────────────────────────────────────────────────

class _InfoCard extends StatelessWidget {
  final String title;
  final List<Widget> rows;

  const _InfoCard({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.cardBorder, width: 1),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── header ───
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.cardBorder)),
            ),
            child: Text(title.toUpperCase(),
                style: AppTextStyles.heading(size: 11)),
          ),
          // ── rows ─────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(children: rows),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;

  const _Row(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(label, style: AppTextStyles.label()),
          ),
          Expanded(
            child: Text(value, style: AppTextStyles.value()),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Moonrise / moonset (needs a location)
// ═══════════════════════════════════════════════════════════════════════════════

class MoonTimesCard extends StatefulWidget {
  final MoonState state;
  final VoidCallback onEditLocation;

  const MoonTimesCard({
    super.key,
    required this.state,
    required this.onEditLocation,
  });

  @override
  State<MoonTimesCard> createState() => _MoonTimesCardState();
}

class _MoonTimesCardState extends State<MoonTimesCard> {
  // The day's curve is ~300 ephemeris evaluations, so compute it once per
  // local day and place; only the "now" marker is evaluated on each tick.
  MoonTrajectory? _trajectory;

  MoonTrajectory? _trajectoryFor(MoonState state) {
    final loc = state.location;
    if (loc == null) return null;
    final day = TimeZoneService.localDayBounds(
        state.displayTime.toUtc(), loc.timeZoneName);
    final cached = _trajectory;
    if (cached != null &&
        cached.startUtc == day.startUtc &&
        cached.endUtc == day.endUtc &&
        cached.latitude == loc.latitude &&
        cached.longitude == loc.longitude) {
      return cached;
    }
    return _trajectory = MoonTrajectory.compute(
      startUtc: day.startUtc,
      endUtc: day.endUtc,
      latitude: loc.latitude,
      longitude: loc.longitude,
    );
  }

  String _fmtEvent(DateTime? utcEvent) {
    final state = widget.state;
    if (utcEvent == null) return 'None within 3 days';
    final tzName = state.location?.timeZoneName;
    final ev = TimeZoneService.toZone(utcEvent, tzName);
    final now = TimeZoneService.toZone(state.displayTime.toUtc(), tzName);
    final days = DateTime.utc(ev.year, ev.month, ev.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
    final day = days == 0
        ? 'Today'
        : days == 1
            ? 'Tomorrow'
            : _dateFmt.format(ev);
    return '$day ${_timeFmt.format(ev)} ${ev.timeZoneName}';
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final loc = state.location;
    final rise = state.nextMoonrise;
    final set = state.nextMoonset;
    final trajectory = _trajectoryFor(state);
    final note = trajectory == null ? null : moonDayNote(trajectory);
    final source = loc == null
        ? null
        : loc.source == LocationSource.gps
            ? loc.coordinateLabel
            : loc.name;

    return Container(
      key: const Key('moonTimesCard'),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('SKY OBSERVATION',
                    style: AppTextStyles.label(size: 9).copyWith(
                      color: AppColors.textDim,
                      letterSpacing: 1.35,
                      fontWeight: FontWeight.w700,
                    )),
              ),
              if (loc != null)
                Text(
                  _dateFmt.format(TimeZoneService.toZone(
                      state.displayTime.toUtc(), loc.timeZoneName)),
                  key: const Key('moonTimesDate'),
                  style: AppTextStyles.label(size: 9)
                      .copyWith(color: AppColors.textDim),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text('Moonrise & Moonset',
              style: AppTextStyles.heading(size: 13)),
          const SizedBox(height: 12),
          if (loc == null || trajectory == null) ...[
            Text(
              'Set your location to see when the Moon rises and sets.',
              style: AppTextStyles.label(size: 12),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: widget.onEditLocation,
                icon: const Icon(Icons.location_on_outlined, size: 18),
                label: Text('Set location',
                    style: AppTextStyles.value(size: 12)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.accentDim),
                ),
              ),
            ),
          ] else ...[
            MoonAltitudeChart(
              key: const Key('moonAltitudeChart'),
              trajectory: trajectory,
              nowUtc: state.displayTime.toUtc(),
              elongation: state.elongation,
              isNorthernHemisphere: state.isNorthernHemisphere,
              timeZoneName: loc.timeZoneName,
            ),
            if (note != null) ...[
              const SizedBox(height: 6),
              Text(note,
                  key: const Key('moonDayNote'),
                  style: AppTextStyles.label(size: 11)
                      .copyWith(color: AppColors.textDim)),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MoonTimeMetric(
                    label: 'NEXT MOONRISE',
                    value: _fmtEvent(rise),
                    icon: Icons.north_east,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MoonTimeMetric(
                    label: 'NEXT MOONSET',
                    value: _fmtEvent(set),
                    icon: Icons.south_east,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.location_on_outlined,
                    size: 13, color: AppColors.textDim),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(source ?? '',
                      style: AppTextStyles.label(size: 9)),
                ),
                TextButton.icon(
                  onPressed: widget.onEditLocation,
                  icon: const Icon(Icons.edit_location_alt_outlined, size: 15),
                  label: Text('Change',
                      style: AppTextStyles.label(size: 10)
                          .copyWith(color: AppColors.accentDim)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MoonTimeMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _MoonTimeMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: AppColors.accent),
            const SizedBox(width: 5),
            Text(label,
                style: AppTextStyles.label(size: 8).copyWith(
                  color: AppColors.textDim,
                  letterSpacing: .65,
                )),
          ],
        ),
        const SizedBox(height: 5),
        Text(value, style: AppTextStyles.value(size: 12)),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Reminders summary
// ═══════════════════════════════════════════════════════════════════════════════

class RemindersCard extends StatelessWidget {
  final ReminderPrefs prefs;
  final VoidCallback onManage;

  const RemindersCard({super.key, required this.prefs, required this.onManage});

  @override
  Widget build(BuildContext context) {
    return _InfoCard(
      title: '🔔  Reminders',
      rows: [
        _Row('Status:', prefs.summary),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onManage,
            icon: const Icon(Icons.notifications_outlined, size: 18),
            label: Text(prefs.anyEnabled ? 'Manage reminders' : 'Set up reminders',
                style: AppTextStyles.label(size: 12)
                    .copyWith(color: AppColors.accentDim)),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 5. Bottom control bar
// ═══════════════════════════════════════════════════════════════════════════════

class BottomControls extends StatelessWidget {
  final bool isFast;
  final bool isPinned;
  final bool isPlaying;
  final bool isNorthern;
  final bool soundOn;
  final VoidCallback onToggleSkip;
  final VoidCallback onTogglePlayback;
  final ValueChanged<bool> onSelectHemisphere;
  final VoidCallback onPickDate;
  final VoidCallback onToggleSound;

  const BottomControls({
    super.key,
    required this.isFast,
    required this.isPinned,
    required this.isPlaying,
    required this.isNorthern,
    required this.soundOn,
    required this.onToggleSkip,
    required this.onTogglePlayback,
    required this.onSelectHemisphere,
    required this.onPickDate,
    required this.onToggleSound,
  });

  // Keep all controls the same width, with a consistent gap. They are at least
  // 52 tall and grow with the text; the Row below makes them all as tall as
  // the tallest, so a larger system font never clips a label.
  static Widget _slot(Widget child) => Expanded(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: child,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.cardBorder)),
      ),
      child: IntrinsicHeight(
        child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
        _slot(_CtrlButton(
          label: isPlaying ? 'Pause' : 'Play',
          icon: isPlaying ? Icons.pause : Icons.play_arrow,
          active: isPlaying,
          onTap: onTogglePlayback,
        )),
        _slot(_CtrlButton(
          label: isFast ? 'Stop' : 'Skip Time',
          icon: isFast ? Icons.stop : Icons.fast_forward,
          active: isFast,
          onTap: onToggleSkip,
        )),
        _slot(_CtrlButton(
          label: isPinned ? 'Date set' : 'Pick Date',
          icon: Icons.calendar_month,
          // The control stays in its normal live-green style. Amber is
          // reserved for the selected-date indicator in the VIEWING card.
          active: isPinned,
          onTap: onPickDate,
        )),
        _slot(_CtrlButton(
          key: Key(isNorthern ? 'hemisphere-north' : 'hemisphere-south'),
          label: isNorthern ? 'N. Hemisphere' : 'S. Hemisphere',
          icon: Icons.public,
          active: false,
          onTap: () => onSelectHemisphere(!isNorthern),
        )),
        _slot(_CtrlButton(
          label: soundOn ? 'Sound On' : 'Sound Off',
          icon: soundOn ? Icons.volume_up : Icons.volume_off,
          active: soundOn,
          onTap: onToggleSound,
        )),
      ])),
    );
  }
}

class _CtrlButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback? onTap;

  const _CtrlButton({
    super.key,
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.accent : AppColors.textSecondary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(
              color: active ? AppColors.accent : AppColors.cardBorder),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  style: AppTextStyles.label(size: 9).copyWith(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}
