import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../core/models/geo_location.dart';
import '../../core/models/moon_state.dart';
import '../../core/notifications/reminder_models.dart';
import '../../core/astronomy/astro_math.dart';
import '../../core/astronomy/moon_calculator.dart';
import '../../core/astronomy/eclipse_calculator.dart';
import '../../services/time_zone_service.dart';
import '../theme/app_theme.dart';

// ── Shared formatters ────────────────────────────────────────────────────────

final _dateFmt = DateFormat('d MMM yyyy');
final _timeFmt = DateFormat('HH:mm');
final _dtFmt = DateFormat('d MMM  HH:mm');

String _fmtDT(DateTime dt) => _dtFmt.format(dt.toLocal());
String _fmtDate(DateTime dt) => _dateFmt.format(dt.toLocal());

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
// 1. Moon Status Card
// ═══════════════════════════════════════════════════════════════════════════════

class MoonStatusCard extends StatelessWidget {
  final MoonState state;

  const MoonStatusCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final pct = (state.illumination * 100).toStringAsFixed(1);
    final age = state.ageInDays.toStringAsFixed(2);

    return _InfoCard(
      title: '🌙  Moon',
      rows: [
        _Row('Phase:', '${state.phase.emoji}  ${state.phase.label}'),
        _Row('Illumination:', '$pct%'),
        _Row('Age:', '$age days'),
        _Row('Distance:', AstroMath.formatKm(state.moonDistanceKm)),
        _Row('Sun distance:', AstroMath.formatKm(state.sunDistanceKm)),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Moonrise / moonset (needs a location)
// ═══════════════════════════════════════════════════════════════════════════════

class MoonTimesCard extends StatelessWidget {
  final MoonState state;
  final VoidCallback onEditLocation;

  const MoonTimesCard({
    super.key,
    required this.state,
    required this.onEditLocation,
  });

  String _fmtEvent(DateTime? utcEvent) {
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
    final loc = state.location;
    final rise = state.nextMoonrise;
    final set = state.nextMoonset;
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
          Text('SKY OBSERVATION',
              style: AppTextStyles.label(size: 9).copyWith(
                color: AppColors.textDim,
                letterSpacing: 1.35,
                fontWeight: FontWeight.w700,
              )),
          const SizedBox(height: 3),
          Text('Moonrise & Moonset',
              style: AppTextStyles.heading(size: 13)),
          const SizedBox(height: 12),
          if (loc == null) ...[
            Text(
              'Set your location to see when the Moon rises and sets.',
              style: AppTextStyles.label(size: 12),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: onEditLocation,
                icon: const Icon(Icons.location_on_outlined, size: 18),
                label: Text('Set location',
                    style: AppTextStyles.value(size: 12)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.accentDim),
                ),
              ),
            ),
          ] else ...[
            SizedBox(
              height: 100,
              width: double.infinity,
              child: CustomPaint(
                painter: _MoonHorizonPainter(),
                child: const SizedBox.expand(),
              ),
            ),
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
                      style: AppTextStyles.label(size: 9),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                TextButton.icon(
                  onPressed: onEditLocation,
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
        Text(value,
            style: AppTextStyles.value(size: 12),
            maxLines: 2,
            overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

class _MoonHorizonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final horizonY = size.height * .78;
    final path = Path()
      ..moveTo(0, horizonY)
      ..quadraticBezierTo(size.width * .5, size.height * .02,
          size.width, horizonY);

    final arcPaint = Paint()
      ..color = AppColors.accent.withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final dashPath = Path();
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        dashPath.addPath(
          metric.extractPath(distance, ((distance + 5) < metric.length ? distance + 5 : metric.length)),
          Offset.zero,
        );
        distance += 9;
      }
    }
    canvas.drawPath(dashPath, arcPaint);

    final horizonPaint = Paint()
      ..color = AppColors.cardBorder
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, horizonY), Offset(size.width, horizonY),
        horizonPaint);

    final moonCenter = Offset(size.width * .5, size.height * .25);
    canvas.drawCircle(
      moonCenter,
      9,
      Paint()..color = AppColors.textPrimary,
    );
    canvas.drawCircle(
      moonCenter.translate(4, -2),
      8,
      Paint()..color = AppColors.card,
    );

    final markerPaint = Paint()..color = AppColors.accent;
    canvas.drawCircle(Offset(5, horizonY), 3, markerPaint);
    canvas.drawCircle(Offset(size.width - 5, horizonY), 3, markerPaint);

    final textStyle = AppTextStyles.label(size: 8)
        .copyWith(color: AppColors.textDim);
    final left = TextPainter(
      text: TextSpan(text: 'RISE', style: textStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final right = TextPainter(
      text: TextSpan(text: 'SET', style: textStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    left.paint(canvas, Offset(0, horizonY + 6));
    right.paint(canvas, Offset(size.width - right.width, horizonY + 6));
  }

  @override
  bool shouldRepaint(covariant _MoonHorizonPainter oldDelegate) => false;
}

// ═══════════════════════════════════════════════════════════════════════════════
// 2. Lunar Events Card
// ═══════════════════════════════════════════════════════════════════════════════

class LunarEventsCard extends StatelessWidget {
  final MoonState state;

  const LunarEventsCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return _InfoCard(
      title: '📅  Lunar Events',
      rows: [
        _Row('Last new moon:', _fmtDT(state.lastNewMoon)),
        _Row('First quarter:', _fmtDT(state.firstQuarter)),
        _Row('Full moon:', _fmtDT(state.fullMoon)),
        _Row('Last quarter:', _fmtDT(state.lastQuarter)),
        _Row('Next new moon:', _fmtDT(state.nextNewMoon)),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 3. Perigee / Apogee Card
// ═══════════════════════════════════════════════════════════════════════════════

class PeriapsisCard extends StatelessWidget {
  final MoonState state;

  const PeriapsisCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return _InfoCard(
      title: '🛸  Perigee & Apogee',
      rows: [
        _Row('Next perigee:', _fmtDate(state.nextPerigee)),
        _Row('Next apogee:', _fmtDate(state.nextApogee)),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 4. Eclipse Card
// ═══════════════════════════════════════════════════════════════════════════════

class EclipseCard extends StatelessWidget {
  final MoonState state;

  const EclipseCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final solar = state.nextSolarEclipse;
    final lunar = state.nextLunarEclipse;

    String describe(EclipseEvent? e) => e == null
        ? 'Calculating…'
        : '${_fmtDate(e.date)}  ${e.typeLabel}\n'
            '${formatCountdown(state.displayTime, e.date)}';

    return _InfoCard(
      title: '🌑  Eclipses',
      rows: [
        _Row('Next solar eclipse:', describe(solar)),
        _Row('Next lunar eclipse:', describe(lunar)),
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

  // Keep all controls the same height and width, with a consistent gap.
  static Widget _slot(Widget child) => Expanded(
        child: SizedBox(height: 52, child: child),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.cardBorder)),
      ),
      child: Row(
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
      ]),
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
