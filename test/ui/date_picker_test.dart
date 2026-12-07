import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/screens/main_screen.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/app_header.dart';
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

  Future<void> setUpScreen(WidgetTester tester, DateTime fakeNow) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(fakeNow));
    await tester.pump(const Duration(milliseconds: 100));
  }

  // Pick Date -> "Choose date & time…" -> [day] -> OK -> OK (time).
  Future<void> pickCustom(WidgetTester tester,
      {String opener = 'Pick Date', String? day}) async {
    await tester.tap(find.text(opener));
    await pumpDialog(tester);
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);
    if (day != null) {
      await tester.tap(find.text(day));
      await tester.pump();
    }
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);
  }

  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('live: one clock, LIVE badge, no "Now" line', (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    expect(find.text('VIEWING'), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('REAL-WORLD TIME'), findsNothing);
    expect(find.text('Resume'), findsNothing);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);
    expect(find.textContaining('Now:'), findsNothing);
    expect(find.text('Back to now'), findsNothing);
    expect(find.text('Pick Date'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('pick a date and time: stopped on it, Now shows reality',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    expect(find.text('Apollo 11 landing'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);
    await tester.tap(find.text('15'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);

    // The real-world reference is separate; the VIEWING card remains present.
    expect(find.text('REAL-WORLD TIME'), findsOneWidget);
    expect(find.text('VIEWING'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);
    // The headline date is the selected one...
    expect(find.textContaining('15 Dec 2026'), findsWidgets);
    // ...and the real time is shown in the separate compact strip.
    expect(find.text('10:30:00'), findsOneWidget);
    expect(find.text('3 Dec 2026'), findsOneWidget);
    expect(find.text('SELECTED'), findsOneWidget);

    await tester.tap(find.text('Back to now'));
    await tester.pump();
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('REAL-WORLD TIME'), findsNothing);
    expect(find.textContaining('Now:'), findsNothing);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);
    expect(find.text('Pick Date'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('cancelling the date dialog changes nothing', (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);
    await tester.tap(find.text('Cancel'));
    await pumpDialog(tester);

    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('REAL-WORLD TIME'), findsNothing);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('a preset jumps straight to that moment', (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.text('Total solar eclipse'));
    await pumpDialog(tester);

    // No further dialog: the date is applied at once.
    expect(find.text('REAL-WORLD TIME'), findsOneWidget);
    expect(find.text('Total solar eclipse'), findsOneWidget);
    expect(find.text('SELECTED'), findsOneWidget);
    // 8 Apr 2024 18:17 UTC shown in local time (the day can differ by zone,
    // the month and year cannot).
    expect(find.textContaining('Apr 2024'), findsWidgets);

    await unmount(tester);
  });

  testWidgets('choosing the current date and time is an ordinary selection',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await pickCustom(tester); // today, current time

    expect(find.text('REAL-WORLD TIME'), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('10:30:00'), findsOneWidget);
    expect(find.text('3 Dec 2026'), findsOneWidget);

    await tester.tap(find.text('Back to now'));
    await tester.pump();
    expect(find.text('LIVE'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('Skip Time shows the speed presets; pause and resume work',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    expect(find.text('1 hour/s'), findsNothing);
    await tester.tap(find.text('Skip Time'));
    await tester.pump();

    expect(find.text('REAL-WORLD TIME'), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('ACCELERATING'), findsOneWidget);
    for (final label in ['1x', '1 min/s', '1 hour/s', '1 day/s', '1 week/s']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    ChoiceChip chip(String label) =>
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label));
    expect(chip('1 hour/s').selected, isTrue, reason: 'the original speed');

    await tester.tap(find.text('1 day/s'));
    await tester.pump();
    expect(chip('1 day/s').selected, isTrue);
    expect(chip('1 hour/s').selected, isFalse);

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('Resume'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);

    await tester.tap(find.text('Normal Time'));
    await tester.pump();
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('1 hour/s'), findsNothing);

    await unmount(tester);
  });

  testWidgets('Clear date removes only the date while accelerating',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await pickCustom(tester, day: '15');
    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(find.text('ACCELERATING'), findsOneWidget);
    expect(find.text('Date set'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Clear date'), findsOneWidget);

    await tester.tap(find.text('Clear date'));
    await tester.pump();
    expect(find.text('ACCELERATING'), findsOneWidget);
    expect(find.text('Date set'), findsNothing);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Clear date'), findsNothing);
    expect(find.text('Pick Date'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('Back to now clears the date and the acceleration together',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await pickCustom(tester, day: '15');
    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    await tester.tap(find.text('Back to now'));
    await tester.pump();

    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('REAL-WORLD TIME'), findsNothing);
    expect(find.text('Skip Time'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('Sputnik is named while stopped on it, not once time runs',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.text('Sputnik 1 launch'));
    await pumpDialog(tester);

    expect(find.text('Sputnik 1 launch'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1x'))
            .selected,
        isTrue);

    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(find.text('Sputnik 1 launch'), findsNothing);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Skip Time'), findsOneWidget,
        reason: 'normal speed is not skipping');

    await unmount(tester);
  });

  testWidgets('the header switches between north and south', (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    bool north() => tester
        .widget<AppHeader>(find.byType(AppHeader))
        .isNorthern;
    expect(north(), isTrue);
    await tester.tap(find.byKey(const Key('hemisphere-south')));
    await tester.pump();
    expect(north(), isFalse);
    await tester.tap(find.byKey(const Key('hemisphere-north')));
    await tester.pump();
    expect(north(), isTrue);
    expect(find.textContaining('View:'), findsNothing);

    await unmount(tester);
  });

  test('every preset is inside the supported range', () {
    for (final p in moonPresets) {
      expect(p.utc.isBefore(ClockRange.first), isFalse, reason: p.label);
      expect(p.utc.isAfter(ClockRange.last), isFalse, reason: p.label);
    }
  });
}
