import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/models/geo_location.dart';
import 'package:moongazer/core/models/next_lunar_event.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/phase_sheet.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final now = DateTime.utc(2026, 12, 13);
  final fullMoon = UpcomingLunarEvent(
      LunarEventKind.fullMoon, DateTime.utc(2026, 12, 24, 1, 28));
  final newMoon = UpcomingLunarEvent(
      LunarEventKind.newMoon, DateTime.utc(2027, 1, 7, 20, 24));
  const karachi = GeoLocation(
    latitude: 24.86,
    longitude: 67.0,
    name: 'Karachi',
    source: LocationSource.manual,
  );

  Future<void> pump(
    WidgetTester tester,
    UpcomingLunarEvent phase, {
    GeoLocation? location,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: PhaseDetails(
            phase: phase,
            now: now,
            location: location,
            isNorthernHemisphere: true,
            onSetLocation: () {},
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  testWidgets('a full Moon shows its moment, distance and visibility',
      (tester) async {
    await pump(tester, fullMoon, location: karachi);

    expect(find.text('WHAT IS A FULL MOON?'), findsOneWidget);
    expect(find.text('EXACT DATE AND TIME'), findsOneWidget);
    expect(find.textContaining(' km'), findsWidgets);
    expect(find.textContaining('100% lit'), findsOneWidget);
    expect(find.byKey(const Key('phaseVerdict')), findsOneWidget);
    expect(find.textContaining('Moonrise '), findsOneWidget);
    expect(find.textContaining('Moonset '), findsOneWidget);
  });

  testWidgets('a new Moon is not offered as something to watch',
      (tester) async {
    await pump(tester, newMoon, location: karachi);

    expect(find.textContaining('can\'t normally be seen'), findsOneWidget);
    expect(find.byKey(const Key('phaseVerdict')), findsNothing);
  });

  testWidgets('without a location it offers to set one', (tester) async {
    await pump(tester, fullMoon);

    expect(find.text('Set location'), findsOneWidget);
    expect(find.byKey(const Key('phaseVerdict')), findsNothing);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('lays out without overflow at ${scale}x text', (tester) async {
      await pump(tester, fullMoon, location: karachi, textScale: scale);
      expect(tester.takeException(), isNull);
    });
  }
}
