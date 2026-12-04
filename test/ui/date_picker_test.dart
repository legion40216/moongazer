import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/screens/main_screen.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    // Never try to download fonts during tests.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget app(DateTime fakeNow) => ProviderScope(
        overrides: [
          simulationClockProvider.overrideWith(
            (ref) => SimulationClockNotifier(now: () => fakeNow),
          ),
        ],
        child: MaterialApp(theme: AppTheme.dark, home: const MainScreen()),
      );

  // The star field animates forever, so pumpAndSettle would never return.
  Future<void> pumpDialog(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets(
      'pick a date and time -> PINNED shows that moment; RETURN TO LIVE TIME returns',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fakeNow = DateTime(2026, 12, 3, 10, 30); // local
    await tester.pumpWidget(app(fakeNow));
    await tester.pump(const Duration(milliseconds: 100));

    // Live: no badge, the real time is shown.
    expect(find.text('📅 PINNED'), findsNothing);
    expect(find.text('RETURN TO LIVE TIME'), findsNothing);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);
    expect(find.text('Pick Date'), findsOneWidget);

    // Date dialog opens on today's month; choose the 15th, then OK.
    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.text('15'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);

    // Time dialog opens on the current time of day; accept it.
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);

    // Pinned to 15 Dec 2026 at the same time of day.
    expect(find.text('📅 PINNED'), findsOneWidget);
    expect(find.text('10:30:00  15 Dec 2026'), findsOneWidget);
    expect(find.text('Selected time (local):'), findsOneWidget);
    expect(find.text('Date set'), findsOneWidget);
    expect(find.text('RETURN TO LIVE TIME'), findsOneWidget);

    // RETURN TO LIVE TIME: live again, badge gone.
    await tester.tap(find.text('RETURN TO LIVE TIME'));
    await tester.pump();
    expect(find.text('📅 PINNED'), findsNothing);
    expect(find.text('RETURN TO LIVE TIME'), findsNothing);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);
    expect(find.text('Pick Date'), findsOneWidget);

    // Unmount so the clock timer and star-field animation are disposed.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('cancelling the date dialog changes nothing', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(DateTime(2026, 12, 3, 10, 30)));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.text('Cancel'));
    await pumpDialog(tester);

    expect(find.text('📅 PINNED'), findsNothing);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
