import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/providers.dart';

/// Earliest and latest day the picker offers. Mirrors `ClockRange` (the clock
/// clamps to the same span); see there for why it stops at 1900 and 2100.
final DateTime pickerFirstDate = DateTime(1900, 1, 1);
final DateTime pickerLastDate = DateTime(2100, 12, 31);

/// Ask for a date, then a time, and show the Moon as it is, was or will be
/// then. Both are in the phone's local time zone.
///
/// The time of day defaults to the current time of day (or, if a date is
/// already pinned, the time of day that was pinned). Cancelling either dialog
/// changes nothing.
Future<void> pickMoonDateTime(BuildContext context, WidgetRef ref) async {
  final clock = ref.read(simulationClockProvider);
  final notifier = ref.read(simulationClockProvider.notifier);

  // Never the simulated time of Skip mode – that is a moving target.
  final basis = clock.isPinned ? clock.displayTime : notifier.realNow();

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
