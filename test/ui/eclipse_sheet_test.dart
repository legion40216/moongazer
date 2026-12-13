import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/astronomy/eclipse_calculator.dart';
import 'package:moongazer/core/models/geo_location.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/eclipse_diagram.dart';
import 'package:moongazer/ui/widgets/eclipse_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final now = DateTime.utc(2026, 12, 12);
  final solar = EclipseCalculator.nextSolarEclipse(now)!; // 6 Feb 2027
  final lunar = EclipseCalculator.nextLunarEclipse(now)!; // 20 Feb 2027
  const karachi = GeoLocation(
    latitude: 24.86,
    longitude: 67.0,
    name: 'Karachi',
    source: LocationSource.manual,
  );

  Future<void> pump(
    WidgetTester tester,
    EclipseEvent event, {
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
          child: EclipseDetails(
            event: event,
            now: now,
            location: location,
            onSetLocation: () {},
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  testWidgets('a solar eclipse does not claim local visibility',
      (tester) async {
    await pump(tester, solar, location: karachi);

    expect(find.text('Annular Solar Eclipse'), findsOneWidget);
    expect(find.textContaining('not calculated yet'), findsOneWidget);
    expect(find.textContaining('ISO 12312-2'), findsOneWidget);
    expect(find.byKey(const Key('eclipseVerdict')), findsNothing);
    expect(find.byType(EclipseDiagram), findsOneWidget);
    expect(find.text('QUICK FACTS'), findsOneWidget);
  });

  testWidgets('a lunar eclipse says where to look', (tester) async {
    await pump(tester, lunar, location: karachi);

    expect(find.text('Penumbral Lunar Eclipse'), findsOneWidget);
    expect(find.byKey(const Key('eclipseVerdict')), findsOneWidget);
    expect(find.textContaining('look west'), findsOneWidget);
    expect(find.textContaining('weather forecast'), findsOneWidget);
  });

  testWidgets('without a location it offers to set one', (tester) async {
    await pump(tester, lunar);

    expect(find.text('Set location'), findsOneWidget);
    expect(find.byKey(const Key('eclipseVerdict')), findsNothing);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('lays out without overflow at ${scale}x text', (tester) async {
      await pump(tester, lunar, location: karachi, textScale: scale);
      expect(tester.takeException(), isNull);
      await pump(tester, solar, textScale: scale);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('opens as a bottom sheet', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showEclipseSheet(context, solar),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(DraggableScrollableSheet), findsOneWidget);
    expect(find.byKey(const Key('eclipseSheetTitle')), findsOneWidget);

    // Stop the clock's timers before the test ends.
    await tester.pumpWidget(const SizedBox());
  });
}
