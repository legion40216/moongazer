import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/hemisphere.dart';
import '../../providers/providers.dart';
import '../../providers/reminder_providers.dart';
import '../../services/audio_service.dart';
import '../theme/app_theme.dart';
import 'app_choice_chip.dart';
import 'detail_sheet.dart';
import 'location_sheet.dart';
import 'reminders_sheet.dart';

/// Turns the sound on or off, and starts or stops the music to match.
Future<void> toggleSound(WidgetRef ref) async {
  // Read first: the sheet holding [ref] may be closed by the time the setting
  // has been saved.
  final enable = !ref.read(settingsProvider).soundEnabled;
  await ref.read(settingsProvider.notifier).toggleSound();
  if (enable) {
    AudioService.instance.play();
  } else {
    AudioService.instance.stop();
  }
}

/// The Settings tab: location, hemisphere, sound and reminders.
Future<void> showSettingsSheet(BuildContext context) {
  return showCompactSheet(context, const _Settings());
}

class _Settings extends ConsumerWidget {
  const _Settings();

  static const _modes = [
    (mode: HemisphereMode.auto, label: 'Auto'),
    (mode: HemisphereMode.north, label: 'North'),
    (mode: HemisphereMode.south, label: 'South'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final location = ref.watch(locationProvider).location;
    final reminders = ref.watch(reminderPrefsProvider);

    return DetailSheetBody(
      children: [
        Text('Settings', style: AppTextStyles.heading(size: 18)),
        const SizedBox(height: 6),
        ListTile(
          key: const Key('settingsLocation'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.location_on_outlined,
              color: AppColors.accentDim),
          title: Text('Location', style: AppTextStyles.value(size: 13)),
          subtitle: Text(location?.name ?? 'Not set',
              style: AppTextStyles.label(size: 11)),
          trailing: const Icon(Icons.chevron_right, color: AppColors.textDim),
          onTap: () => showLocationSheet(context),
        ),
        ListTile(
          key: const Key('settingsReminders'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.notifications_outlined,
              color: AppColors.accentDim),
          title: Text('Reminders', style: AppTextStyles.value(size: 13)),
          subtitle:
              Text(reminders.summary, style: AppTextStyles.label(size: 11)),
          trailing: const Icon(Icons.chevron_right, color: AppColors.textDim),
          onTap: () => showRemindersSheet(context),
        ),
        SwitchListTile(
          key: const Key('settingsSound'),
          contentPadding: EdgeInsets.zero,
          secondary:
              const Icon(Icons.volume_up_outlined, color: AppColors.accentDim),
          title: Text('Sound', style: AppTextStyles.value(size: 13)),
          activeThumbColor: AppColors.accent,
          value: settings.soundEnabled,
          onChanged: (_) => toggleSound(ref),
        ),
        const SheetSectionTitle('Hemisphere'),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final m in _modes)
              AppChoiceChip(
                label: m.label,
                selected: settings.hemisphereMode == m.mode,
                onSelected: () => ref
                    .read(settingsProvider.notifier)
                    .setHemisphereMode(m.mode),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const SheetText('Auto follows your location, and is north until one '
            'is set.'),
      ],
    );
  }
}
