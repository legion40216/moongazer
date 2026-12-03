/// How long before an event the reminder should arrive.
enum ReminderLead {
  oneHour(Duration(hours: 1), '1 hour before'),
  threeHours(Duration(hours: 3), '3 hours before'),
  oneDay(Duration(days: 1), '1 day before');

  final Duration duration;
  final String label;
  const ReminderLead(this.duration, this.label);
}

enum ReminderKind { fullMoon, newMoon, solarEclipse, lunarEclipse }

/// What the user wants to be reminded about. Everything is off by default:
/// reminders are strictly opt-in, and the OS permission is only requested
/// when the user turns one on.
class ReminderPrefs {
  final bool fullMoon;
  final bool newMoon;
  final bool solarEclipse;
  final bool lunarEclipse;
  final ReminderLead lead;

  /// True once saved preferences have been read from disk. Used so the
  /// scheduler never acts on the all-off defaults before they are loaded.
  final bool loaded;

  const ReminderPrefs({
    this.fullMoon = false,
    this.newMoon = false,
    this.solarEclipse = false,
    this.lunarEclipse = false,
    this.lead = ReminderLead.threeHours,
    this.loaded = false,
  });

  bool get anyEnabled => fullMoon || newMoon || solarEclipse || lunarEclipse;

  ReminderPrefs copyWith({
    bool? fullMoon,
    bool? newMoon,
    bool? solarEclipse,
    bool? lunarEclipse,
    ReminderLead? lead,
    bool? loaded,
  }) =>
      ReminderPrefs(
        fullMoon: fullMoon ?? this.fullMoon,
        newMoon: newMoon ?? this.newMoon,
        solarEclipse: solarEclipse ?? this.solarEclipse,
        lunarEclipse: lunarEclipse ?? this.lunarEclipse,
        lead: lead ?? this.lead,
        loaded: loaded ?? this.loaded,
      );

  /// Short human summary, e.g. "Full moon, New moon · 3 hours before".
  String get summary {
    if (!anyEnabled) return 'Off';
    final parts = <String>[
      if (fullMoon) 'Full moon',
      if (newMoon) 'New moon',
      if (solarEclipse) 'Solar eclipses',
      if (lunarEclipse) 'Lunar eclipses',
    ];
    return '${parts.join(', ')} · ${lead.label}';
  }
}

/// A notification the planner wants scheduled.
class PlannedNotification {
  final int id;

  /// When to show it (UTC instant).
  final DateTime whenUtc;

  /// The astronomical event it is about (UTC).
  final DateTime eventUtc;
  final String title;
  final String body;
  final ReminderKind kind;

  const PlannedNotification({
    required this.id,
    required this.whenUtc,
    required this.eventUtc,
    required this.title,
    required this.body,
    required this.kind,
  });
}
