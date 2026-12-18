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

  // Opens the speed buttons if they are folded away, then taps one.
  Future<void> tapSpeed(WidgetTester tester, String rate) async {
    final button = find.byKey(Key('rate-$rate'));
    if (button.evaluate().isEmpty) {
      await tester.tap(find.byKey(const Key('speedToggle')));
      await tester.pump();
    }
    await tester.tap(button);
  }

  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  // What Skip time is doing: Off, Running or Paused.
  String skipStatus(WidgetTester tester) {
    final clock =
        ProviderScope.containerOf(tester.element(find.byType(MainScreen)))
            .read(simulationClockProvider);
    if (!clock.isFast) return 'Off';
    return clock.isAccelerationPaused ? 'Paused' : 'Running';
  }
  AccelerationRate clockRate(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MainScreen)))
          .read(simulationClockProvider)
          .rate;

  String readout(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('timeReadout'))).data!;

  // Plain live time: no Viewing card, the header carries the moment.
  void expectIdleAt(WidgetTester tester, String time) {
    expect(find.byKey(const Key('viewingCard')), findsNothing);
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
    expect(find.byKey(const Key('timeReadout')), findsOneWidget);
    expect(find.text('TIME SIMULATION'), findsOneWidget,
        reason: 'the offset now shifts a picked date too');
    expect(find.text('Play'), findsOneWidget);
    // The headline date is the selected one...
    expect(find.textContaining('15 Dec 2026'), findsWidgets);
    // The top strip is the device clock; the picked moment is in the card.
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
    expect(find.text('TIME SIMULATION'), findsOneWidget);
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
    expect(find.text('TIME SIMULATION'), findsOneWidget);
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

  testWidgets('the Time simulation card sits under Return to Live',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    final card = find.byKey(const Key('timeOffsetCard'));

    // Accelerated time: Return to Live, then Viewing, then the controls.
    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(top(panel), lessThan(top(card)));
    expect(find.byKey(const Key('timeReadout')), findsOneWidget);

    await tester.tap(panel);
    await tester.pump();

    // A picked date keeps the same order.
    await pickCustom(tester);
    expect(top(panel), lessThan(top(card)));
    expect(find.byKey(const Key('timeReadout')), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('the picked date has its own card between Viewing and the '
      'controls', (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));
    final selected = find.byKey(const Key('selectedDateCard'));
    final viewing = find.byKey(const Key('viewingCard'));
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    expect(selected, findsNothing);

    await pickCustom(tester);
    expect(top(viewing), lessThan(top(selected)));
    expect(top(selected),
        lessThan(top(find.byKey(const Key('timeOffsetCard')))));
    // The state tag sits with the other tags, on the Viewing card.
    expect(find.descendant(of: viewing, matching: find.text('SELECTED')),
        findsOneWidget);
    for (final part in [
      find.text('Custom date and time'),
      find.byKey(const Key('activeTag')),
      find.byKey(const Key('pickedDateText')),
      find.byKey(const Key('clearPickedDate')),
    ]) {
      expect(find.descendant(of: selected, matching: part), findsOneWidget);
      expect(find.descendant(of: viewing, matching: part), findsNothing);
    }

    await unmount(tester);
  });

  testWidgets('the card holds the picked date and the Skip time status',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));
    final picked = find.byKey(const Key('pickedDateText'));

    await pickCustom(tester);
    expect(picked, findsOneWidget);
    expect(skipStatus(tester), 'Off');

    // Skip Time runs on top of the picked date: both in the one card.
    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(picked, findsOneWidget);
    expect(skipStatus(tester), 'Running');
    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('ACCELERATING'), findsOneWidget);

    // Stop, on the bottom bar, ends Skip Time and keeps the picked date.
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(skipStatus(tester), 'Off');
    expect(picked, findsOneWidget);

    // The date's close goes back to live time.
    await tester.tap(find.byKey(const Key('clearPickedDate')));
    await tester.pump();
    expect(picked, findsNothing);
    expect(find.text('LIVE'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('a speed button starts skipping at that speed and the bottom '
      'bar turns into Stop', (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));
    expect(skipStatus(tester), 'Off');
    expect(find.text('Skip Time'), findsOneWidget);
    expect(find.text('Stop'), findsNothing);

    await tapSpeed(tester, 'day');
    await tester.pump();
    expect(skipStatus(tester), 'Running');
    expect(clockRate(tester), AccelerationRate.day);
    expect(find.text('ACCELERATING'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('Skip Time'), findsNothing);

    // Another speed while running only changes the speed.
    await tapSpeed(tester, 'minute');
    await tester.pump();
    expect(skipStatus(tester), 'Running');
    expect(clockRate(tester), AccelerationRate.minute);

    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(skipStatus(tester), 'Off');
    expect(find.text('LIVE'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('the chevron opens and closes the speed buttons',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));
    final toggle = find.byKey(const Key('speedToggle'));
    final button = find.byKey(const Key('rate-day'));
    String current() =>
        tester.widget<Text>(find.byKey(const Key('speedValue'))).data!;

    expect(button, findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_down), findsOneWidget);
    expect(current(), 'Standard');

    await tester.tap(toggle);
    await tester.pump();
    expect(button, findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_up), findsOneWidget);

    await tester.tap(button);
    await tester.pump();
    await tester.tap(toggle);
    await tester.pump();
    expect(button, findsNothing);
    expect(current(), '1 day/s', reason: 'still readable when closed');

    await unmount(tester);
  });

  testWidgets('a picked date runs at Standard speed without Skip time',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));
    await pickCustom(tester);

    // A picked date is shown on its own, held still.
    expect(find.byKey(const Key('viewingCard')), findsOneWidget);
    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('PLAYING'), findsNothing);
    expect(skipStatus(tester), 'Off');

    await tapSpeed(tester, 'real');
    await tester.pump();
    expect(find.text('PLAYING'), findsOneWidget);
    expect(find.text('ACCELERATING'), findsNothing);
    expect(find.text('SELECTED'), findsOneWidget,
        reason: 'Standard is a speed; the date stays picked');
    expect(skipStatus(tester), 'Off', reason: 'this is not Skip time');
    expect(find.text('Pause'), findsOneWidget);

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget);
    expect(find.text('PLAYING'), findsNothing);

    // Not a way back to live time: the panel to return is still there.
    expect(find.byKey(const Key('return-to-live-time')), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('Standard keeps the moment and drops Skip time to 1x',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));
    await pickCustom(tester);

    await tapSpeed(tester, 'hour');
    await tester.pump();
    clockNow = clockNow.add(const Duration(minutes: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(skipStatus(tester), 'Running');
    expect(find.text('Stop'), findsOneWidget);
    final moment = readout(tester);

    await tapSpeed(tester, 'real');
    await tester.pump();
    expect(readout(tester), moment, reason: 'the time does not jump');
    expect(find.text('ACCELERATING'), findsNothing);
    expect(find.text('PLAYING'), findsOneWidget);
    expect(find.text('SELECTED'), findsOneWidget);
    expect(skipStatus(tester), 'Off');
    // No Skip session left to stop: the bottom bar offers Skip Time again.
    expect(find.text('Stop'), findsNothing);
    expect(find.text('Skip Time'), findsOneWidget);
    expect(find.byKey(const Key('activeTag')), findsNothing);

    await unmount(tester);
  });

  testWidgets('Skip Time can be paused, resumed, and stopped', (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(find.text('ACCELERATING'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    // Skip Time starts at 1 hour/s.
    expect(find.text('1x'), findsNothing);
    expect(skipStatus(tester), 'Running');
    expect(clockRate(tester), AccelerationRate.hour);

    await tapSpeed(tester, 'day');
    await tester.pump();
    expect(clockRate(tester), AccelerationRate.day);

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
    expect(skipStatus(tester), 'Off');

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

  testWidgets('Sputnik keeps its name but stops being ACTIVE once time runs',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.text('Sputnik 1 launch'));
    await pumpDialog(tester);

    expect(find.text('Sputnik 1 launch'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Clear Date'), findsNothing);

    expect(find.byKey(const Key('activeTag')), findsOneWidget);
    expect(find.byKey(const Key('returnToPicked')), findsNothing,
        reason: 'on the pick there is nothing to reset to');
    await tester.tap(find.text('Play'));
    await tester.pump();
    clockNow = clockNow.add(const Duration(minutes: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Sputnik 1 launch'), findsOneWidget);
    expect(find.byKey(const Key('activeTag')), findsNothing);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Skip Time'), findsOneWidget,
        reason: 'normal speed is not skipping');

    await unmount(tester);
  });

  testWidgets('Skip Time from Sputnik drops ACTIVE but keeps the name and SELECTED',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 10, 30));

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.text('Sputnik 1 launch'));
    await pumpDialog(tester);
    expect(find.text('Sputnik 1 launch'), findsOneWidget);
    expect(find.text('SELECTED'), findsOneWidget);
    expect(skipStatus(tester), 'Off', reason: 'not skipping yet');
    expect(find.byKey(const Key('activeTag')), findsOneWidget,
        reason: 'still on the picked moment');

    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    // Let some time pass so the clock moves off the picked moment.
    clockNow = clockNow.add(const Duration(minutes: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Sputnik 1 launch'), findsOneWidget);
    expect(find.byKey(const Key('activeTag')), findsNothing);
    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('ACCELERATING'), findsOneWidget);
    expect(find.text('Date set'), findsOneWidget);
    expect(skipStatus(tester), 'Running');

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('PAUSED'), findsOneWidget);

    await tester.tap(find.byKey(const Key('returnToPicked')));
    await tester.pump();
    expect(find.text('Sputnik 1 launch'), findsOneWidget);
    expect(find.byKey(const Key('activeTag')), findsOneWidget);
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
