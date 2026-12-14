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
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    tzdata.initializeTimeZones();
  });

  final clockNow = DateTime.utc(2026, 12, 12, 10).toLocal();

  Future<void> openSheet(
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
    await tester.ensureVisible(find.byKey(const Key('open-tonight')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('open-tonight')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('sums up the night for the saved location', (tester) async {
    final city = kCities.firstWhere((c) => c.name == 'Karachi');
    await openSheet(tester, prefs: {'location': city.toLocation().encode()});

    expect(find.byKey(const Key('tonightSheet')), findsOneWidget);
    expect(find.text('TONIGHT'), findsOneWidget);
    expect(find.text('Night of 12 Dec · Karachi'), findsOneWidget);
    expect(find.byKey(const Key('tonightHeadline')), findsOneWidget);
    expect(find.textContaining('Waxing means getting bigger'), findsOneWidget);
    expect(find.text('From sunset to sunrise.'), findsOneWidget);
    expect(find.text('Dark sky'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('without a location it explains the phase and asks for one',
      (tester) async {
    await openSheet(tester);

    expect(find.byKey(const Key('tonightPhase')), findsOneWidget);
    expect(find.textContaining('Set your location to see when it gets dark'),
        findsOneWidget);
    expect(find.byKey(const Key('tonightHeadline')), findsNothing);

    await unmount(tester);
  });
}
