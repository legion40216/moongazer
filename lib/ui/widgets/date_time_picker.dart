import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/providers.dart';
import '../theme/app_theme.dart';

/// Earliest and latest day the picker offers. Mirrors `ClockRange` (the clock
/// clamps to the same span); see there for why it stops at 1900 and 2100.
final DateTime pickerFirstDate = DateTime(1900, 1, 1);
final DateTime pickerLastDate = DateTime(2100, 12, 31);

/// A famous moment the Moon can jump straight to. Times are UTC.
class MoonPreset {
  final String label;
  final String detail;
  final DateTime utc;
  const MoonPreset(this.label, this.detail, this.utc);
}

/// Quick jumps offered before the date dialog. The dates are the documented
/// instants of each event (all inside the 1900-2100 range).
final List<MoonPreset> moonPresets = [
  MoonPreset('Sputnik 1 launch', '4 Oct 1957', DateTime.utc(1957, 10, 4, 19, 28)),
  MoonPreset('Apollo 11 landing', '20 Jul 1969', DateTime.utc(1969, 7, 20, 20, 17)),
  MoonPreset('Hubble launch', '24 Apr 1990', DateTime.utc(1990, 4, 24, 12, 33)),
  MoonPreset('Y2K', '1 Jan 2000', DateTime.utc(2000, 1, 1)),
  MoonPreset('Total solar eclipse', '8 Apr 2024', DateTime.utc(2024, 4, 8, 18, 17)),
  MoonPreset('Year 2100', '1 Jan 2100', DateTime.utc(2100, 1, 1)),
];

/// The famous event happening at exactly [t], if any.
MoonPreset? presetAt(DateTime t) {
  for (final p in moonPresets) {
    if (p.utc.isAtSameMomentAs(t)) return p;
  }
  return null;
}

/// Offer the quick jumps, or a date and time of the person's own choosing.
///
/// A preset jumps at once. "Choose date & time" asks for a date, then a time,
/// both in the phone's local time zone. The time of day defaults to the
/// current time of day (or, if a date is already pinned, the time of day that
/// was pinned). Dismissing or cancelling anything changes nothing.
Future<void> pickMoonDateTime(BuildContext context, WidgetRef ref) async {
  final notifier = ref.read(simulationClockProvider.notifier);

  final choice = await showModalBottomSheet<Object>(
    context: context,
    backgroundColor: AppColors.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
    ),
    builder: (_) => const _PresetSheet(),
  );
  if (choice == null || !context.mounted) return;

  if (choice is MoonPreset) {
    // The clock shows local time; the preset is a UTC instant.
    notifier.jumpTo(choice.utc.toLocal());
    return;
  }
  await _pickCustomDateTime(context, ref);
}

class _PresetSheet extends StatelessWidget {
  const _PresetSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('JUMP TO', style: AppTextStyles.label(size: 11)),
            const SizedBox(height: 8),
            ListTile(
              key: const Key('pickCustomDate'),
              contentPadding: EdgeInsets.zero,
              leading:
                  const Icon(Icons.calendar_month, color: AppColors.accent),
              title: Text('Choose date & time…',
                  style: AppTextStyles.value(size: 14)),
              onTap: () => Navigator.of(context).pop('custom'),
            ),
            const Divider(height: 8),
            for (final p in moonPresets)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.history, color: AppColors.accentDim),
                title: Text(p.label, style: AppTextStyles.value(size: 13)),
                trailing: Text(p.detail, style: AppTextStyles.label(size: 11)),
                onTap: () => Navigator.of(context).pop(p),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> _pickCustomDateTime(BuildContext context, WidgetRef ref) async {
  final clock = ref.read(simulationClockProvider);
  final notifier = ref.read(simulationClockProvider.notifier);

  // Never the simulated time of Skip mode – that is a moving target. A live
  // time offset is a steady shift, so the picker starts from the shifted time.
  final basis = (clock.isPinned || (clock.hasOffset && !clock.hasAcceleration))
      ? clock.displayTime
      : notifier.realNow();

  var initialDate = DateUtils.dateOnly(basis);
  if (initialDate.isBefore(pickerFirstDate)) initialDate = pickerFirstDate;
  if (initialDate.isAfter(pickerLastDate)) initialDate = pickerLastDate;

  final date = await showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: pickerFirstDate,
    lastDate: pickerLastDate,
    helpText: 'SHOW THE MOON ON',
  );
  if (date == null || !context.mounted) return;

  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(basis),
    helpText: 'AT (YOUR LOCAL TIME)',
  );
  if (time == null || !context.mounted) return;

  notifier.jumpTo(
    DateTime(date.year, date.month, date.day, time.hour, time.minute),
  );
}
