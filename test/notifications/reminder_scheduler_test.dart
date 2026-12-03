// Wiring tests: preferences + location -> planner -> notification service,
// using a fake service so nothing touches the OS.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/notifications/reminder_models.dart';
import 'package:moongazer/providers/reminder_providers.dart';
import 'package:moongazer/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeNotificationService implements NotificationService {
  final List<List<PlannedNotification>> replaced = [];
  int cancelCount = 0;
  bool granted = true;

  @override
  bool get isSupported => true;

  @override
  Future<bool> areEnabled() async => granted;

  @override
  Future<bool> requestPermission() async => granted;

  @override
  Future<void> replaceAll(List<PlannedNotification> items) async =>
      replaced.add(items);

  @override
  Future<void> cancelAllPending() async => cancelCount++;

  @override
  Future<void> showTest() async {}

  @override
  Future<void> openSettings() async {}
}

/// Waits (up to ~3 s) for [condition] while async prefs loading and
/// scheduling complete.
Future<void> waitFor(bool Function() condition) async {
  for (int i = 0; i < 60 && !condition(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer makeContainer(FakeNotificationService fake) {
    final c = ProviderContainer(
      overrides: [notificationServiceProvider.overrideWithValue(fake)],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('saved preferences are loaded and scheduled', () async {
    SharedPreferences.setMockInitialValues({
      'rem_full': true,
      'rem_lead': 'oneHour',
    });
    final fake = FakeNotificationService();
    final c = makeContainer(fake);

    c.read(reminderSchedulerProvider);
    await waitFor(() => fake.replaced.isNotEmpty);

    expect(fake.replaced, isNotEmpty);
    final plan = fake.replaced.last;
    expect(plan, isNotEmpty);
    expect(plan.every((n) => n.kind == ReminderKind.fullMoon), isTrue);
    expect(c.read(reminderPrefsProvider).lead, equals(ReminderLead.oneHour));
  });

  test('with everything off, pending reminders are cancelled, none scheduled',
      () async {
    SharedPreferences.setMockInitialValues({});
    final fake = FakeNotificationService();
    final c = makeContainer(fake);

    c.read(reminderSchedulerProvider);
    await waitFor(() => fake.cancelCount > 0);

    expect(fake.cancelCount, greaterThan(0));
    expect(fake.replaced, isEmpty);
  });

  test('turning a reminder on later schedules it', () async {
    SharedPreferences.setMockInitialValues({});
    final fake = FakeNotificationService();
    final c = makeContainer(fake);

    c.read(reminderSchedulerProvider);
    await waitFor(() => fake.cancelCount > 0); // prefs loaded

    c.read(reminderPrefsProvider.notifier).setNewMoon(true);
    await waitFor(() => fake.replaced.isNotEmpty);

    expect(fake.replaced, isNotEmpty);
    expect(fake.replaced.last.every((n) => n.kind == ReminderKind.newMoon),
        isTrue);
  });

  test('turning the last reminder off cancels everything pending', () async {
    SharedPreferences.setMockInitialValues({'rem_new': true});
    final fake = FakeNotificationService();
    final c = makeContainer(fake);

    c.read(reminderSchedulerProvider);
    await waitFor(() => fake.replaced.isNotEmpty);
    final cancelsBefore = fake.cancelCount;

    c.read(reminderPrefsProvider.notifier).setNewMoon(false);
    await waitFor(() => fake.cancelCount > cancelsBefore);

    expect(fake.cancelCount, greaterThan(cancelsBefore));
  });

  test('preferences persist across a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final first = makeContainer(FakeNotificationService());
    first.read(reminderPrefsProvider); // starts loading
    await waitFor(() => first.read(reminderPrefsProvider).loaded);

    final n = first.read(reminderPrefsProvider.notifier);
    n.setSolarEclipse(true);
    n.setLead(ReminderLead.oneDay);
    await Future<void>.delayed(const Duration(milliseconds: 200));

    final second = makeContainer(FakeNotificationService());
    second.read(reminderPrefsProvider);
    await waitFor(() => second.read(reminderPrefsProvider).loaded);

    final p = second.read(reminderPrefsProvider);
    expect(p.solarEclipse, isTrue);
    expect(p.lead, equals(ReminderLead.oneDay));
    expect(p.fullMoon, isFalse);
  });

  test('unloaded all-off defaults never wipe real pending reminders', () async {
    // Saved prefs have a reminder ON. If the scheduler ever acted on the
    // all-off defaults *before* loading them, it would call cancelAllPending
    // first. It must go straight to scheduling.
    SharedPreferences.setMockInitialValues({'rem_full': true});
    final fake = FakeNotificationService();
    final c = makeContainer(fake);

    expect(c.read(reminderPrefsProvider).loaded, isFalse);
    c.read(reminderSchedulerProvider);
    await waitFor(() => fake.replaced.isNotEmpty);

    expect(fake.replaced, isNotEmpty);
    expect(fake.cancelCount, equals(0));
  });
}
