import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/notifications/reminder_models.dart';

/// What the rest of the app needs from the OS notification system. Kept as an
/// interface so providers/UI never touch the plugin directly (and tests can
/// fake it).
abstract class NotificationService {
  /// False on web/desktop, where reminders are not offered.
  bool get isSupported;

  /// Whether the user has allowed this app to show notifications right now.
  Future<bool> areEnabled();

  /// Asks the OS for permission (shows the system prompt if needed). Returns
  /// whether notifications are allowed afterwards.
  Future<bool> requestPermission();

  /// Replaces every pending scheduled reminder with [items].
  Future<void> replaceAll(List<PlannedNotification> items);

  Future<void> cancelAllPending();

  /// Shows one notification immediately, to check that delivery works.
  Future<void> showTest();

  /// Opens the system notification settings for this app.
  Future<void> openSettings();
}

class LocalNotificationService implements NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<bool>? _init;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'moon_events',
      'Moon events',
      channelDescription: 'Full moon, new moon and eclipse reminders',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<bool> _ensureInit() {
    if (!isSupported) return Future.value(false);
    return _init ??= _doInit();
  }

  Future<bool> _doInit() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // Permission is requested explicitly, when the user turns a
          // reminder on — not at launch.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> areEnabled() async {
    if (!await _ensureInit()) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        return await android?.areNotificationsEnabled() ?? false;
      }
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final options = await ios?.checkPermissions();
      return options?.isEnabled ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!await _ensureInit()) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await android?.requestNotificationsPermission();
      } else {
        final ios = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        await ios?.requestPermissions(alert: true, sound: true);
      }
    } catch (_) {
      // fall through to the real answer below
    }
    return areEnabled();
  }

  @override
  Future<void> replaceAll(List<PlannedNotification> items) async {
    if (!await _ensureInit()) return;
    await _plugin.cancelAllPendingNotifications();
    for (final n in items) {
      await _plugin.zonedSchedule(
        id: n.id,
        // An absolute instant, expressed in UTC. The reminder fires at the
        // right moment whatever zone the phone is in.
        scheduledDate: tz.TZDateTime.fromMillisecondsSinceEpoch(
            tz.UTC, n.whenUtc.millisecondsSinceEpoch),
        notificationDetails: _details,
        // Inexact is deliberate: it needs no special "exact alarm" permission,
        // and a few minutes' drift is irrelevant for astronomy reminders.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: n.title,
        body: n.body,
        payload: n.kind.name,
      );
    }
  }

  @override
  Future<void> cancelAllPending() async {
    if (!await _ensureInit()) return;
    await _plugin.cancelAllPendingNotifications();
  }

  @override
  Future<void> showTest() async {
    if (!await _ensureInit()) return;
    await _plugin.show(
      id: 0,
      title: '🌕 MoonGazer test',
      body: 'Reminders are working on this device.',
      notificationDetails: _details,
    );
  }

  @override
  Future<void> openSettings() async {
    if (!await _ensureInit()) return;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.openAppNotificationSettings();
      } else {
        await _plugin
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.openAppNotificationSettings();
      }
    } catch (_) {}
  }
}
