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

  // The Return to Live control: the one way back to the present.
  final panel = find.byKey(const Key('return-to-live-time'));

  // The clock's idea of "now". Frozen unless a test moves it on.
  var clockNow = DateTime(2026, 12, 3, 10, 30);

  Widget app(DateTime fakeNow) => ProviderScope(
        overrides: [
          simulationClockProvider.overrideWith(
            (ref) => SimulationClockNotifier(now: () => clockNow),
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
    clockNow = fakeNow;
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

  // Plain live time: no VIEWING card, the header carries the moment.
  void expectIdleAt(WidgetTester tester, String time) {
    expect(find.text('VIEWING'), findsNothing);
    expect(tester.widget<Text>(find.byKey(const Key('header-local'))).data, time);
    expect(tester.widget<Text>(find.byKey(const Key('header-date'))).data,
        '03 Dec 2026');
  }

  testWidgets('live: one clock, LIVE badge, no "Now" line', (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    expect(find.text('LIVE'), findsOneWidget);
    expect(find.byKey(const Key('return-to-live-time')), findsNothing);
    expect(find.text('Resume'), findsNothing);
    expectIdleAt(tester, '10:30:00');
    expect(find.textContaining('Now:'), findsNothing);
    expect(find.text('Clear Date'), findsNothing);
    expect(find.text('Pick Date'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('pick a date and time: Observation Date shows selection, Now returns live',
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

    // Observation Date shows the selected moment; the reset control is separate.
    expect(find.byKey(const Key('observationDatePanel')), findsOneWidget);
    expect(find.text('Return to live time'), findsOneWidget);
    expect(find.text('VIEWING'), findsOneWidget);
    expect(find.text('TIME SOURCE'), findsOneWidget,
        reason: 'the offset now shifts a picked date too');
    expect(find.text('Play'), findsOneWidget);
    // The headline date is the selected one...
    expect(find.textContaining('15 Dec 2026'), findsWidgets);
    // The top strip is the device clock; the picked moment is in VIEWING.
    expect(find.text('REAL-WORLD TIME'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('header-date'))).data,
        '03 Dec 2026');
    expect(find.descendant(
        of: panel, matching: find.text('Return to live time')), findsOneWidget);
    expect(find.text('SELECTED'), findsOneWidget);

    await tester.tap(panel);
    await tester.pump();
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.byKey(const Key('return-to-live-time')), findsNothing);
    expect(find.text('TIME SOURCE'), findsOneWidget,
        reason: 'returning to live restores the time-offset source');
    expect(find.textContaining('Now:'), findsNothing);
    expectIdleAt(tester, '10:30:00');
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
    expect(find.byKey(const Key('return-to-live-time')), findsNothing);
    expectIdleAt(tester, '10:30:00');

    await unmount(tester);
  });

  testWidgets('a preset jumps straight to that moment', (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.text('Total solar eclipse'));
    await pumpDialog(tester);

    // No further dialog: the date is applied at once.
    expect(find.byKey(const Key('return-to-live-time')), findsOneWidget);
    expect(find.text('Total solar eclipse'), findsOneWidget);
    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('TIME SOURCE'), findsOneWidget);
    // 8 Apr 2024 18:17 UTC shown in local time (the day can differ by zone,
    // the month and year cannot).
    expect(find.textContaining('Apr 2024'), findsWidgets);

    await unmount(tester);
  });

  testWidgets('choosing the current date and time is an ordinary selection',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await pickCustom(tester); // today, current time

    expect(find.byKey(const Key('return-to-live-time')), findsOneWidget);
    expect(find.text('SELECTED'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('header-local'))).data,
        '10:30:00');
    expect(tester.widget<Text>(find.byKey(const Key('header-date'))).data,
        '03 Dec 2026');

    await tester.tap(panel);
    await tester.pump();
    expect(find.text('LIVE'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('the VIEWING card sits under Return to Live and Time Source',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    final source = find.byKey(const Key('timeOffsetCard'));

    // Accelerated time: Return to Live, then Time Source, then VIEWING.
    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(top(panel), lessThan(top(source)));
    expect(top(source), lessThan(top(find.text('VIEWING'))));

    await tester.tap(panel);
    await tester.pump();

    // A picked date keeps the same order.
    await pickCustom(tester);
    expect(top(panel), lessThan(top(source)));
    expect(top(source), lessThan(top(find.text('VIEWING'))));

    await unmount(tester);
  });

  testWidgets('each modifier has its own card with a working close button',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    final dateCard = find.byKey(const ValueKey('picked-date-card'));
    final skipCard = find.byKey(const ValueKey('skip-time-card'));

    await pickCustom(tester);
    expect(dateCard, findsOneWidget);
    expect(skipCard, findsNothing);

    // Skip Time runs on top of the picked date: both cards, then VIEWING.
    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(dateCard, findsOneWidget);
    expect(skipCard, findsOneWidget);
    expect(top(dateCard), lessThan(top(skipCard)));
    expect(top(skipCard), lessThan(top(find.text('VIEWING'))));
    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('ACCELERATING'), findsOneWidget);

    // ✕ on Skip Time stops it and keeps the picked date.
    await tester.tap(find.byKey(const Key('stopSkipTime')));
    await tester.pump();
    expect(skipCard, findsNothing);
    expect(dateCard, findsOneWidget);

    // ✕ on the date goes back to live time.
    await tester.tap(find.byKey(const Key('clearPickedDate')));
    await tester.pump();
    expect(dateCard, findsNothing);
    expect(find.text('LIVE'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('Skip Time can be paused, resumed, and stopped', (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(find.text('ACCELERATING'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    // Skip Time brings the four speed choices, 1 hour/s first selected.
    for (final label in ['1 min/s', '1 hour/s', '1 day/s', '1 week/s']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('1x'), findsNothing);
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1 hour/s'))
            .selected,
        isTrue);

    await tester.tap(find.text('1 day/s'));
    await tester.pump();
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1 day/s'))
            .selected,
        isTrue);

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);

    await tester.tap(find.text('Play'));
    await tester.pump();
    expect(find.text('ACCELERATING'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);

    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('Skip Time'), findsOneWidget);
    expect(find.text('1 day/s'), findsNothing);

    await unmount(tester);
  });

  testWidgets('the panel cancels Skip and returns to Live from a selected date',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await pickCustom(tester, day: '15');
    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(find.text('ACCELERATING'), findsOneWidget);
    expect(find.text('SELECTED'), findsOneWidget,
        reason: 'the chosen date is still applied while time runs');
    expect(find.text('Date set'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Clear Date'), findsNothing);

    await tester.tap(panel);
    await tester.pump();
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('ACCELERATING'), findsNothing);
    expect(find.text('SELECTED'), findsNothing);
    expect(find.text('Date set'), findsNothing);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Clear Date'), findsNothing);
    expect(find.text('Pick Date'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('the panel cancels Skip and returns to Live',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await pickCustom(tester, day: '15');
    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    await tester.tap(panel);
    await tester.pump();

    expect(find.text('LIVE'), findsOneWidget);
    expect(find.byKey(const Key('return-to-live-time')), findsNothing);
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
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Clear Date'), findsNothing);

    await tester.tap(find.text('Play'));
    await tester.pump();
    expect(find.text('Sputnik 1 launch'), findsNothing);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Skip Time'), findsOneWidget,
        reason: 'normal speed is not skipping');

    await unmount(tester);
  });

  testWidgets('Skip Time from Sputnik drops the event name but keeps SELECTED',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.text('Sputnik 1 launch'));
    await pumpDialog(tester);
    expect(find.text('Sputnik 1 launch'), findsOneWidget);
    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('1 hour/s'), findsNothing, reason: 'not skipping yet');
    expect(find.text('Back to selected date'), findsNothing,
        reason: 'still on the picked moment');

    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    // Let some time pass so the clock moves off the picked moment.
    clockNow = clockNow.add(const Duration(minutes: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Sputnik 1 launch'), findsNothing);
    expect(find.text('Back to selected date'), findsOneWidget);
    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('ACCELERATING'), findsOneWidget);
    expect(find.text('Date set'), findsOneWidget);
    expect(find.text('1 week/s'), findsOneWidget);

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('PAUSED'), findsOneWidget);

    await tester.tap(find.text('Back to selected date'));
    await tester.pump();
    expect(find.text('Sputnik 1 launch'), findsOneWidget);
    expect(find.text('Back to selected date'), findsNothing);
    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('PAUSED'), findsNothing);
    expect(find.text('Play'), findsOneWidget);

    await tester.tap(panel);
    await tester.pump();
    expect(find.text('SELECTED'), findsNothing);
    expect(find.text('LIVE'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('the toggle beside the Moon switches between north and south',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));
    String caption() => tester
        .widget<Text>(find.byKey(const Key('hemisphere-caption')))
        .data!;

    expect(caption(), 'NORTHERN HEMISPHERE');

    await tester.tap(find.byKey(const Key('hemisphere-toggle-south')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(caption(), 'SOUTHERN HEMISPHERE');

    await tester.tap(find.byKey(const Key('hemisphere-toggle-north')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(caption(), 'NORTHERN HEMISPHERE');

    await unmount(tester);
  });

  test('every preset is inside the supported range', () {
    for (final p in moonPresets) {
      expect(p.utc.isBefore(ClockRange.first), isFalse, reason: p.label);
      expect(p.utc.isAfter(ClockRange.last), isFalse, reason: p.label);
    }
  });
}
