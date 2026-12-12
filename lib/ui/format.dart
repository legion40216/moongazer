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
