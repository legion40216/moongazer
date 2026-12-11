import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/astronomy/moon_trajectory.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/moon_altitude_chart.dart';

MoonTrajectory _day(DateTime startUtc, double lat, double lon) =>
    MoonTrajectory.compute(
      startUtc: startUtc,
      endUtc: startUtc.add(const Duration(hours: 24)),
      latitude: lat,
      longitude: lon,
    );

void main() {
  const karachiLat = 24.8607, karachiLon = 67.0011;
  const longyearbyenLat = 78.2232, longyearbyenLon = 15.6267;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('moonDayNote', () {
    test('only days that are missing a rise or set get a note', () {
      String? noRise, noSet;
      var ordinary = 0;
      for (var d = 0; d < 30; d++) {
        final t = _day(DateTime.utc(2026, 11, 1).add(Duration(days: d)),
            karachiLat, karachiLon);
        final note = moonDayNote(t);
        if (t.hasRise && t.hasSet) {
          expect(note, isNull);
          ordinary++;
        } else if (!t.hasRise) {
          noRise = note;
        } else {
          noSet = note;
        }
      }
      expect(ordinary, greaterThan(20));
      expect(noRise, 'No moonrise on this date.');
      expect(noSet, 'No moonset on this date.');
    });

    test('polar days say the Moon stays up or down all day', () {
      String? up, down;
      for (var d = 0; d < 30; d++) {
        final t = _day(DateTime.utc(2026, 12, 1).add(Duration(days: d)),
            longyearbyenLat, longyearbyenLon);
        if (t.staysAbove) up = moonDayNote(t);
        if (t.staysBelow) down = moonDayNote(t);
      }
      expect(up, 'The Moon stays above the horizon all day.');
      expect(down, 'The Moon stays below the horizon all day.');
    });
  });

  group('moonAltitudeSummary', () {
    final trajectory = _day(DateTime.utc(2027, 1, 15), karachiLat, karachiLon);

    test('names the peak, rise and set, and whether the Moon is up now', () {
      final up = moonAltitudeSummary(
        trajectory: trajectory,
        nowUtc: DateTime.utc(2027, 1, 15, 12),
        timeZoneName: null,
      );
      expect(up, contains('Highest at'));
      expect(up, contains('Moonrise'));
      expect(up, contains('Moonset'));
      expect(up, contains('above the horizon now'));

      final down = moonAltitudeSummary(
        trajectory: trajectory,
        nowUtc: DateTime.utc(2027, 1, 15, 3),
        timeZoneName: null,
      );
      expect(down, contains('below the horizon now'));
    });
  });

  group('MoonAltitudeChart', () {
    final trajectory = _day(DateTime.utc(2027, 1, 15), karachiLat, karachiLon);
    final noon = DateTime.utc(2027, 1, 15, 12); // Moon up
    final earlyHours = DateTime.utc(2027, 1, 15, 3); // before moonrise

    Future<void> pump(WidgetTester tester, DateTime now) =>
        tester.pumpWidget(MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 340,
                child: MoonAltitudeChart(
                  trajectory: trajectory,
                  nowUtc: now,
                  elongation: 90,
                  isNorthernHemisphere: true,
                  timeZoneName: null,
                ),
              ),
            ),
          ),
        ));

    test('the fixtures really are up at noon and down at 03:00', () {
      expect(trajectory.at(noon).isUp, isTrue);
      expect(trajectory.at(earlyHours).isUp, isFalse);
    });

    testWidgets('marker is solid while the Moon is up, dimmed while it is down',
        (tester) async {
      await pump(tester, noon);
      expect(
          tester.widget<Opacity>(find.byKey(const Key('moonAltitudeMarker'))).opacity,
          1.0);

      await pump(tester, earlyHours);
      expect(
          tester.widget<Opacity>(find.byKey(const Key('moonAltitudeMarker'))).opacity,
          lessThan(1.0));
    });

    testWidgets('marker follows the clock across and up the chart',
        (tester) async {
      await pump(tester, earlyHours);
      final early = tester.getTopLeft(find.byKey(const Key('moonAltitudeMarker')));
      await pump(tester, noon);
      final later = tester.getTopLeft(find.byKey(const Key('moonAltitudeMarker')));

      expect(later.dx, greaterThan(early.dx)); // later in the day: further right
      expect(later.dy, lessThan(early.dy)); // above the horizon: higher up
    });

    testWidgets('no marker when the instant is outside the drawn day',
        (tester) async {
      await pump(tester, DateTime.utc(2027, 1, 17));
      expect(find.byKey(const Key('moonAltitudeMarker')), findsNothing);
    });

    testWidgets('screen readers get one summary of the whole chart',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, earlyHours);
      expect(find.bySemanticsLabel(RegExp('below the horizon now')),
          findsOneWidget);
      await pump(tester, noon);
      expect(find.bySemanticsLabel(RegExp('above the horizon now')),
          findsOneWidget);
      handle.dispose();
    });
  });
}
