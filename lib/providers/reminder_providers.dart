import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/notifications/notification_planner.dart';
import '../core/notifications/reminder_models.dart';
import '../services/notification_service.dart';
import 'providers.dart';

// ---------------------------------------------------------------------------
// Service
// ---------------------------------------------------------------------------

final notificationServiceProvider =
    Provider<NotificationService>((ref) => LocalNotificationService());

// ---------------------------------------------------------------------------
// Preferences
// ---------------------------------------------------------------------------

class ReminderPrefsNotifier extends StateNotifier<ReminderPrefs> {
  ReminderPrefsNotifier() : super(const ReminderPrefs()) {
    _load();
  }

  static const _kFull = 'rem_full';
  static const _kNew = 'rem_new';
  static const _kSolar = 'rem_solar';
  static const _kLunar = 'rem_lunar';
  static const _kLead = 'rem_lead';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final leadName = prefs.getString(_kLead);
    final lead = ReminderLead.values.firstWhere(
      (l) => l.name == leadName,
      orElse: () => ReminderLead.threeHours,
    );
    if (!mounted) return;
    // Always a fresh instance with loaded: true, so listeners fire even when
    // every saved value equals the default.
    state = ReminderPrefs(
      fullMoon: prefs.getBool(_kFull) ?? false,
      newMoon: prefs.getBool(_kNew) ?? false,
      solarEclipse: prefs.getBool(_kSolar) ?? false,
      lunarEclipse: prefs.getBool(_kLunar) ?? false,
      lead: lead,
      loaded: true,
    );
  }

  Future<void> _save() async {
    // Snapshot before the first await: the notifier may be disposed while
    // SharedPreferences is still opening, and reading `state` after dispose
    // throws. This also saves exactly the values that triggered the save.
    final s = state;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kFull, s.fullMoon);
    await prefs.setBool(_kNew, s.newMoon);
    await prefs.setBool(_kSolar, s.solarEclipse);
    await prefs.setBool(_kLunar, s.lunarEclipse);
    await prefs.setString(_kLead, s.lead.name);
  }

  void setFullMoon(bool v) {
    state = state.copyWith(fullMoon: v);
    _save();
  }

  void setNewMoon(bool v) {
    state = state.copyWith(newMoon: v);
    _save();
  }

  void setSolarEclipse(bool v) {
    state = state.copyWith(solarEclipse: v);
    _save();
  }

  void setLunarEclipse(bool v) {
    state = state.copyWith(lunarEclipse: v);
    _save();
  }

  void setLead(ReminderLead v) {
    state = state.copyWith(lead: v);
    _save();
  }
}

final reminderPrefsProvider =
    StateNotifierProvider<ReminderPrefsNotifier, ReminderPrefs>(
  (ref) => ReminderPrefsNotifier(),
);

// ---------------------------------------------------------------------------
// Scheduler
// ---------------------------------------------------------------------------

/// Keeps the OS's pending notifications in sync with the user's preferences.
///
/// Always plans from the *real* clock, never the Skip Time simulation, so
/// fast-forwarding the display can't schedule reminders for fake dates.
/// Re-plans when preferences or location change, and each time the app comes
/// to the foreground (which also tops up the look-ahead window).
class ReminderScheduler with WidgetsBindingObserver {
  final Ref _ref;
  bool _running = false;
  bool _again = false;

  ReminderScheduler(this._ref) {
    WidgetsBinding.instance.addObserver(this);
    _ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    _ref.listen<ReminderPrefs>(reminderPrefsProvider, (_, __) => reschedule());
    _ref.listen<LocationState>(locationProvider, (prev, next) {
      if (prev?.location != next.location) reschedule();
    });
    // Covers the case where preferences were already loaded before this
    // scheduler was created.
    Future.microtask(reschedule);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) reschedule();
  }

  /// Safe to call repeatedly: overlapping calls are coalesced.
  Future<void> reschedule() async {
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        await _runOnce();
      } while (_again);
    } finally {
      _running = false;
    }
  }

  Future<void> _runOnce() async {
    final prefs = _ref.read(reminderPrefsProvider);
    if (!prefs.loaded) return; // never act on not-yet-loaded defaults
    final service = _ref.read(notificationServiceProvider);
    try {
      if (!prefs.anyEnabled) {
        await service.cancelAllPending();
        return;
      }
      final plan = NotificationPlanner.plan(
        nowUtc: DateTime.now().toUtc(),
        prefs: prefs,
        location: _ref.read(locationProvider).location,
      );
      await service.replaceAll(plan);
    } catch (_) {
      // Best effort: a scheduling failure must never crash the app.
    }
  }
}

final reminderSchedulerProvider =
    Provider<ReminderScheduler>((ref) => ReminderScheduler(ref));
