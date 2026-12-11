import 'package:intl/intl.dart';

/// Shared display formats, so the same kind of value always reads the same.
///
/// * distances: full value, thousands separators ("384,400 km")
/// * event moments: local time, 24 hour ("9 Jan · 23:08")
final _kmFmt = NumberFormat('#,##0', 'en_US');
final _eventDateFmt = DateFormat('d MMM', 'en_US');
final _eventTimeFmt = DateFormat('HH:mm', 'en_US');

/// "384,400 km". Keeps the full value: the Moon's distance only varies between
/// about 357,000 and 406,000 km, so rounding to thousands hides the change.
String formatKm(double km) => '${_kmFmt.format(km.round())} km';

/// "9 Jan · 23:08" in the viewer's local time.
String formatEventDateTime(DateTime moment) {
  final local = moment.toLocal();
  return '${_eventDateFmt.format(local)} · ${_eventTimeFmt.format(local)}';
}

/// A short countdown for compact rows: "less than 1m" under a minute,
/// "3h 08m" up to 24 hours, then "2d 13h".
String formatShortCountdown(Duration remaining) {
  final minutes = remaining.inMinutes;
  if (minutes < 1) return 'less than 1m';

  if (minutes >= 24 * 60) {
    final days = minutes ~/ (24 * 60);
    final hours = (minutes % (24 * 60)) ~/ 60;
    return '${days}d ${hours}h';
  }

  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return '${hours}h ${rest.toString().padLeft(2, '0')}m';
}

/// A countdown for a sentence: "In 3 days · 8 hours" from a day out,
/// "In 3h 08m" under a day, "In less than a minute" under a minute.
String formatCountdownPhrase(Duration remaining) {
  final minutes = remaining.inMinutes;
  if (minutes < 1) return 'In less than a minute';
  if (minutes < 24 * 60) return 'In ${formatShortCountdown(remaining)}';

  String unit(int n, String name) => '$n $name${n == 1 ? '' : 's'}';
  final days = minutes ~/ (24 * 60);
  final hours = (minutes % (24 * 60)) ~/ 60;
  return hours == 0
      ? 'In ${unit(days, 'day')}'
      : 'In ${unit(days, 'day')} · ${unit(hours, 'hour')}';
}

/// How long ago something happened: "Just now" under a minute, then
/// "3h 08m ago" or "1d 3h ago".
String formatAgo(Duration elapsed) {
  if (elapsed.inMinutes < 1) return 'Just now';
  return '${formatShortCountdown(elapsed)} ago';
}

