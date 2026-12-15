import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/screens/main_screen.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/moon_phase_icon.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final fakeNow = DateTime(2026, 12, 3, 10, 30); // local

  Widget app() => ProviderScope(
        overrides: [
          simulationClockProvider.overrideWith(
            (ref) => SimulationClockNotifier(now: () => fakeNow),
          ),
          realTimeProvider.overrideWith((ref) => Stream<DateTime>.value(fakeNow)),
        ],
        child: MaterialApp(theme: AppTheme.dark, home: const MainScreen()),
      );

  // The star field animates forever, so pumpAndSettle would never return.
  Future<void> pumpFor(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> openCalendar(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('navCalendar')));
    await pumpFor(tester);
  }

  testWidgets('opens on the month being viewed, with every day', (tester) async {
    await openCalendar(tester);

    expect(find.text('PHASE CALENDAR'), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    for (final d in [1, 15, 31]) {
      expect(find.byKey(Key('cal-day-$d')), findsOneWidget);
    }
    expect(find.byKey(const Key('cal-day-32')), findsNothing);
    expect(find.byType(MoonPhaseIcon), findsNWidgets(31));
    // The four principal phases of the month are labelled.
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Full'), findsOneWidget);
    expect(find.text('1st Q'), findsOneWidget);
    expect(find.text('Last Q'), findsNWidgets(2));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('previous and next move between months', (tester) async {
    await openCalendar(tester);

    await tester.tap(find.byKey(const Key('cal-next')));
    await tester.pump();
    expect(find.text('January 2027'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);

    await tester.tap(find.byKey(const Key('cal-prev')));
    await tester.tap(find.byKey(const Key('cal-prev')));
    await tester.pump();
    expect(find.text('November 2026'), findsOneWidget);

    await tester.tap(find.text('Today'));
    await tester.pump();
    expect(find.text('December 2026'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping a day shows the Moon on that day and goes back',
      (tester) async {
    await openCalendar(tester);

    await tester.tap(find.byKey(const Key('cal-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('cal-day-12')));
    await pumpFor(tester);

    // Back on the main screen, viewing 12 Jan 2027 at the usual time of day.
    expect(find.text('PHASE CALENDAR'), findsNothing);
    expect(find.byKey(const Key('return-to-live-time')), findsOneWidget);
    expect(find.textContaining('12 Jan 2027'), findsWidgets);
    expect(find.byKey(const Key('timeReadout')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping a full-moon day opens at that moment', (tester) async {
    await openCalendar(tester);

    final fullDay = find.ancestor(
      of: find.text('Full'),
      matching: find.byType(InkWell),
    );
    expect(fullDay, findsOneWidget);
    await tester.tap(fullDay);
    await pumpFor(tester);

    expect(find.text('PHASE CALENDAR'), findsNothing);
    expect(find.byKey(const Key('return-to-live-time')), findsOneWidget);
    // 24 Dec 2026 01:28 UTC is the full moon; the exact local clock depends on
    // the zone, the month and year do not.
    expect(find.textContaining('Dec 2026'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping today returns to live', (tester) async {
    await openCalendar(tester);

    // First pick another day, then come back and tap today.
    await tester.tap(find.byKey(const Key('cal-day-20')));
    await pumpFor(tester);
    expect(find.byKey(const Key('return-to-live-time')), findsOneWidget);

    await tester.tap(find.byKey(const Key('navCalendar')));
    await pumpFor(tester);
    await tester.tap(find.byKey(const Key('cal-day-3')));
    await pumpFor(tester);

    expect(find.byKey(const Key('return-to-live-time')), findsNothing);
    expect(find.text('LIVE'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('header-local'))).data,
        '10:30:00');
    expect(tester.widget<Text>(find.byKey(const Key('header-date'))).data,
        '03 Dec 2026');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('moon icons draw for every phase and both hemispheres',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Wrap(children: [
        for (final north in [true, false])
          for (var e = 0.0; e < 360; e += 15)
            MoonPhaseIcon(elongation: e, isNorthernHemisphere: north, size: 24),
      ]),
    ));
    expect(tester.takeException(), isNull);
    expect(find.byType(MoonPhaseIcon), findsNWidgets(48));
  });
}
