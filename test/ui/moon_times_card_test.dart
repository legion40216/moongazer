import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/core/data/cities.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/screens/main_screen.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Moonrise & Moonset card. Rise and set times live here, not on the
/// next-phase card.
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final clockNow = DateTime.utc(2023, 1, 6, 20).toLocal();

  Future<void> setUpScreen(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        simulationClockProvider.overrideWith(
          (ref) => SimulationClockNotifier(now: () => clockNow),
        ),
        realTimeProvider.overrideWith(
          (ref) => Stream<DateTime>.value(clockNow),
        ),
      ],
      child: MaterialApp(theme: AppTheme.dark, home: const MainScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('asks for a location when there is none', (tester) async {
    await setUpScreen(tester);

    expect(find.text('Moonrise & Moonset'), findsOneWidget);
    expect(find.text('Set location'), findsOneWidget);
    expect(find.text('NEXT MOONRISE'), findsNothing);
    expect(find.text('NEXT MOONSET'), findsNothing);
    expect(find.byKey(const Key('moonAltitudeChart')), findsNothing);

    await unmount(tester);
  });

  testWidgets('shows moonrise, moonset and the place once there is a location',
      (tester) async {
    await setUpScreen(tester,
        prefs: {'location': kCities.first.toLocation().encode()});
    await tester.pump();

    expect(find.text('Moonrise & Moonset'), findsOneWidget);
    expect(find.text('NEXT MOONRISE'), findsOneWidget);
    expect(find.text('NEXT MOONSET'), findsOneWidget);
    expect(find.text(kCities.first.name), findsWidgets);
    expect(find.text('Change'), findsOneWidget);
    expect(find.text('Set location'), findsNothing);
    // Moonset sits against the card's right edge, in line with the date.
    expect(
        tester.getTopRight(find.text('NEXT MOONSET')).dx,
        closeTo(
            tester.getTopRight(find.byKey(const Key('moonTimesDate'))).dx, 1));

    await unmount(tester);
  });

  testWidgets('draws the day\'s altitude chart with a Moon marker and a date',
      (tester) async {
    final handle = tester.ensureSemantics();
    await setUpScreen(tester,
        prefs: {'location': kCities.first.toLocation().encode()});
    await tester.pump();

    expect(find.byKey(const Key('moonAltitudeChart')), findsOneWidget);
    expect(find.byKey(const Key('moonAltitudeMarker')), findsOneWidget);
    expect(find.byKey(const Key('moonTimesDate')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Moon altitude through the day')),
        findsOneWidget);

    await unmount(tester);
    handle.dispose();
  });
}
