import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/screens/calendar_screen.dart';
import 'package:moongazer/ui/screens/main_screen.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/info_cards.dart' show BottomControls;
import 'package:moongazer/ui/widgets/nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  // A fixed clock, and no real-time stream that would leave a timer behind.
  final clockNow = DateTime.utc(2023, 1, 6, 20).toLocal();
  final overrides = [
    simulationClockProvider.overrideWith(
      (ref) => SimulationClockNotifier(now: () => clockNow),
    ),
    realTimeProvider.overrideWith((ref) => Stream<DateTime>.value(clockNow)),
  ];

  // Never pumpAndSettle: the screen's clock keeps ticking.
  Future<void> pumpScreen(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: overrides,
      child: MaterialApp(theme: AppTheme.dark, home: const MainScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> tapAndWait(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('the tabs sit directly above the controls', (tester) async {
    await pumpScreen(tester);

    expect(tester.getBottomLeft(find.byType(MainNavBar)).dy,
        tester.getTopLeft(find.byType(BottomControls)).dy);

    await unmount(tester);
  });

  testWidgets('Calendar opens the phase calendar', (tester) async {
    await pumpScreen(tester);
    await tapAndWait(tester, 'navCalendar');

    expect(find.byType(CalendarScreen), findsOneWidget);
    // Its day cells fit a narrow phone.
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('Explore leads to the detail sheets', (tester) async {
    await pumpScreen(tester);
    await tapAndWait(tester, 'navExplore');
    expect(find.byKey(const Key('explorePhase')), findsOneWidget);

    await tapAndWait(tester, 'exploreOrbit');
    expect(find.byKey(const Key('orbitSheetTitle')), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('Settings holds location, reminders, sound and hemisphere',
      (tester) async {
    await pumpScreen(tester);
    await tapAndWait(tester, 'navSettings');

    for (final key in [
      'settingsLocation',
      'settingsReminders',
      'settingsSound',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget);
    }
    expect(find.text('South'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await unmount(tester);
  });

  testWidgets('Home returns to the top', (tester) async {
    await pumpScreen(tester);
    final hero = find.byKey(const ValueKey('hero'));
    final top = tester.getTopLeft(hero).dy;

    await tester.drag(
        find.byType(SingleChildScrollView).first, const Offset(0, -600));
    await tester.pump();
    expect(tester.getTopLeft(hero).dy, lessThan(top));

    await tapAndWait(tester, 'navHome');
    expect(tester.getTopLeft(hero).dy, top);

    await unmount(tester);
  });
}
