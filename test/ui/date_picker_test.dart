import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/screens/main_screen.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/date_time_picker.dart';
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
          realTimeProvider.overrideWith(
            (ref) => Stream<DateTime>.value(fakeNow),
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
      'pick a date and time -> PINNED shows that moment; Back to now returns',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fakeNow = DateTime(2026, 12, 3, 10, 30); // local
    await tester.pumpWidget(app(fakeNow));
    await tester.pump(const Duration(milliseconds: 100));

    // Live: no badge, the real time is shown.
    expect(find.text('CUSTOM DATE & TIME'), findsNothing);
    expect(find.text('CLEAR MODIFIERS · RETURN TO LIVE TIME'), findsNothing);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);
    expect(find.text('Pick Date'), findsOneWidget);

    // The sheet of quick jumps opens first; choose the custom date route.
    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);
    expect(find.text('Apollo 11 landing'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);

    // Date dialog opens on today's month; choose the 15th, then OK.
    await tester.tap(find.text('15'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);

    // Time dialog opens on the current time of day; accept it.
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);

    // Pinned to 15 Dec 2026 at the same time of day.
    expect(find.text('CUSTOM DATE & TIME'), findsOneWidget);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);
    expect(find.text('Tue, 15 Dec 2026 · 10:30'), findsOneWidget);
    expect(find.text('EDIT DATE & TIME'), findsNothing);
    expect(find.byTooltip('Remove custom date'), findsOneWidget);
    expect(find.text('Date set'), findsOneWidget);
    expect(find.text('CLEAR MODIFIERS · RETURN TO LIVE TIME'), findsNothing);

    // Remove only the custom-date modifier.
    await tester.tap(find.byTooltip('Remove custom date'));
    await tester.pump();
    expect(find.text('CUSTOM DATE & TIME'), findsNothing);
    expect(find.text('CLEAR MODIFIERS · RETURN TO LIVE TIME'), findsNothing);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);
    expect(find.text('Pick Date'), findsOneWidget);

    // Unmount so the clock timer and star-field animation are disposed.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('acceleration speed choices appear in the modifier card',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(DateTime(2026, 12, 3, 10, 30)));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('ACCELERATION SPEED'), findsNothing);
    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(find.text('TIME ACCELERATION'), findsOneWidget);
    expect(find.text('ACCELERATION SPEED'), findsOneWidget);
    expect(find.text('1×  Standard'), findsOneWidget);
    expect(find.text('2×  Double'), findsOneWidget);
    expect(find.text('3×  Triple'), findsOneWidget);

    await tester.tap(find.text('2×  Double'));
    await tester.pump();
    expect(find.text('2h / sec'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.byTooltip('Remove time acceleration'), findsOneWidget);

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);

    await tester.tap(find.text('Normal Time'));
    await tester.pump();
    expect(find.text('CUSTOM DATE & TIME'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('choosing the current date and time does not create a pin',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(DateTime(2026, 12, 3, 10, 30)));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);

    expect(find.text('CUSTOM DATE & TIME'), findsNothing);
    expect(find.text('CLEAR MODIFIERS · RETURN TO LIVE TIME'), findsNothing);
    expect(find.text('Pick Date'), findsOneWidget);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('choosing today and the current time clears an existing date modifier',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(DateTime(2026, 12, 5, 10, 30)));
    await tester.pump(const Duration(milliseconds: 100));

    // First pin the Moon to tomorrow.
    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);
    await tester.tap(find.text('6'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);
    expect(find.text('CUSTOM DATE & TIME'), findsOneWidget);

    // Pick today's date and accept the current time.
    await tester.tap(find.text('Date set'));
    await pumpDialog(tester);
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);
    await tester.tap(find.text('5'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);

    expect(find.text('CUSTOM DATE & TIME'), findsNothing);
    expect(find.text('Pick Date'), findsOneWidget);
    expect(find.text('10:30:00  5 Dec 2026'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('removing acceleration leaves the custom date active',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(DateTime(2026, 12, 5, 10, 30)));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);
    await tester.tap(find.text('6'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);

    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(find.byTooltip('Remove custom date'), findsOneWidget);
    expect(find.byTooltip('Remove time acceleration'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove time acceleration'));
    await tester.pump();
    expect(find.text('CUSTOM DATE & TIME'), findsOneWidget);
    expect(find.byTooltip('Remove custom date'), findsOneWidget);
    expect(find.byTooltip('Remove time acceleration'), findsNothing);
    expect(find.text('Date set'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove custom date'));
    await tester.pump();
    expect(find.text('CUSTOM DATE & TIME'), findsNothing);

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
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);
    await tester.tap(find.text('Cancel'));
    await pumpDialog(tester);

    expect(find.text('CUSTOM DATE & TIME'), findsNothing);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a preset jumps straight to that moment', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(DateTime(2026, 12, 3, 10, 30)));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.text('Total solar eclipse'));
    await pumpDialog(tester);

    // No further dialog: the date is applied at once.
    expect(find.text('CUSTOM DATE & TIME'), findsOneWidget);
    expect(find.text('Date set'), findsOneWidget);
    // 8 Apr 2024 18:17 UTC, shown in local time (the day can differ by zone,
    // the month and year cannot).
    expect(find.textContaining('Apr 2024'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
  });

  test('every preset is inside the supported range', () {
    for (final p in moonPresets) {
      expect(p.utc.isBefore(ClockRange.first), isFalse, reason: p.label);
      expect(p.utc.isAfter(ClockRange.last), isFalse, reason: p.label);
    }
  });
}
