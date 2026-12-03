import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/notifications/reminder_models.dart';
import '../../providers/reminder_providers.dart';
import '../theme/app_theme.dart';

/// Bottom sheet for choosing which astronomical events to be reminded about.
Future<void> showRemindersSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
    ),
    builder: (_) => const _RemindersSheet(),
  );
}

class _RemindersSheet extends ConsumerStatefulWidget {
  const _RemindersSheet();

  @override
  ConsumerState<_RemindersSheet> createState() => _RemindersSheetState();
}

class _RemindersSheetState extends ConsumerState<_RemindersSheet> {
  /// Set when the OS refused (or previously refused) notification permission.
  bool _blocked = false;
  String? _info;

  /// Turning a reminder ON asks the OS for permission first; if that is
  /// refused the switch stays off and a way to fix it is shown.
  Future<void> _set(bool value, void Function(bool) apply) async {
    if (!value) {
      apply(false);
      return;
    }
    final service = ref.read(notificationServiceProvider);
    if (!service.isSupported) {
      setState(() => _info = 'Reminders are only available on Android and iOS.');
      return;
    }
    final granted = await service.requestPermission();
    if (!mounted) return;
    setState(() {
      _blocked = !granted;
      _info = null;
    });
    if (granted) apply(true);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(reminderPrefsProvider);
    final notifier = ref.read(reminderPrefsProvider.notifier);
    final service = ref.read(notificationServiceProvider);
    final keyboard = MediaQuery.of(context).viewInsets.bottom;

    Widget toggle(String title, String subtitle, bool value,
        void Function(bool) apply) {
      return SwitchListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        activeThumbColor: AppColors.accent,
        title: Text(title, style: AppTextStyles.value(size: 13)),
        subtitle: Text(subtitle, style: AppTextStyles.label(size: 11)),
        value: value,
        onChanged: (v) => _set(v, apply),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child:
                  Text('REMINDERS', style: AppTextStyles.heading(size: 13)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Notifications are scheduled on your device. Nothing is sent '
                'to any server.',
                style: AppTextStyles.label(size: 12),
              ),
            ),
            const SizedBox(height: 8),
            toggle('Full moon', 'When the Moon is exactly full', prefs.fullMoon,
                notifier.setFullMoon),
            toggle('New moon', 'When the Moon is exactly new', prefs.newMoon,
                notifier.setNewMoon),
            toggle(
                'Solar eclipses',
                'Global announcement — visibility depends on where you are',
                prefs.solarEclipse,
                notifier.setSolarEclipse),
            toggle(
                'Lunar eclipses',
                'Partial and total only. With a location set, only those '
                    'where the Moon is above your horizon',
                prefs.lunarEclipse,
                notifier.setLunarEclipse),
            if (_blocked)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Notifications are blocked for MoonGazer. Allow them in '
                      'system settings to get reminders.',
                      style: AppTextStyles.label(size: 12)
                          .copyWith(color: Colors.orangeAccent),
                    ),
                    TextButton(
                      onPressed: service.openSettings,
                      child: Text('Open notification settings',
                          style: AppTextStyles.label(size: 12)
                              .copyWith(color: AppColors.accentDim)),
                    ),
                  ],
                ),
              ),
            if (_info != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Text(_info!,
                    style: AppTextStyles.label(size: 12)
                        .copyWith(color: Colors.orangeAccent)),
              ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Remind me', style: AppTextStyles.label(size: 12)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final lead in ReminderLead.values)
                    ChoiceChip(
                      label: Text(lead.label,
                          style: AppTextStyles.label(size: 11)),
                      selected: prefs.lead == lead,
                      selectedColor: AppColors.accentFaint,
                      onSelected: (_) => notifier.setLead(lead),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                'Reminders never arrive between 22:00 and 07:00 — those are '
                'moved to 21:00 the evening before. If a solar or lunar '
                'eclipse and a new or full moon coincide, you get one '
                'reminder, not two.',
                style: AppTextStyles.label(size: 10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(
                'Reminders are scheduled about 4 months ahead (eclipses: about '
                'a year) and topped up each time you open the app, so open it '
                'now and then.',
                style: AppTextStyles.label(size: 10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
              child: TextButton.icon(
                onPressed: () async {
                  final granted = await service.requestPermission();
                  if (!mounted) return;
                  if (granted) {
                    await service.showTest();
                  } else {
                    setState(() => _blocked = true);
                  }
                },
                icon: const Icon(Icons.notifications_active_outlined, size: 18),
                label: Text('Send a test notification',
                    style: AppTextStyles.label(size: 12)
                        .copyWith(color: AppColors.accentDim)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
