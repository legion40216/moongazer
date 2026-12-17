import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/screens/main_screen.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The time offset strip on the main screen, and how it sits with the
/// other controls (Pause/Play, Skip Time, Pick Date).
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  var clockNow = DateTime(2026, 12, 3, 10, 30);

  Widget app() => ProviderScope(
        overrides: [
          simulationClockProvider.overrideWith(
            (ref) => SimulationClockNotifier(now: () => clockNow),
          ),
          realTimeProvider.overrideWith(
            (ref) => Stream<DateTime>.value(clockNow),
          ),
        ],
        child: MaterialApp(theme: AppTheme.dark, home: const MainScreen()),
      );

  Future<void> pumpDialog(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> setUpScreen(WidgetTester tester, [DateTime? at]) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    clockNow = at ?? DateTime(2026, 12, 3, 10, 30);
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 100));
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

  // The slider's steps, in place of the old nudge buttons.
  const forward = Duration(hours: 1);
  const back = Duration(hours: -1);
  const forward5m = Duration(minutes: 5);
  const back5m = Duration(minutes: -5);
  final sliderFinder = find.byKey(const Key('timeOffsetSlider'));
  // The Return to Live control is the one way back to the present.
  final panel = find.byKey(const Key('return-to-live-time'));

  // Plain live time: no Viewing card, the header carries the moment.
  void expectIdleAt(WidgetTester tester, String time) {
    expect(find.byKey(const Key('viewingCard')), findsNothing);
    expect(tester.widget<Text>(find.byKey(const Key('header-local'))).data, time);
  }

  String value(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const Key('timeOffsetValue')))
      .data!;
  String caption(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const Key('timeOffsetCaption')))
      .data!;
  Slider slider(WidgetTester tester) => tester.widget<Slider>(sliderFinder);
  String readout(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('timeReadout'))).data!;
  String readoutDate(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('timeReadoutDate'))).data!;
  // The card's readout shows "HH:mm:ss" and, beside the date, the UTC time.
  void expectReadout(WidgetTester tester, String time, String date) {
    expect(readout(tester), time);
    expect(readoutDate(tester), contains(date));
  }

  // Moves the slider by [step], [times] times, as dragging it would. It stops
  // at the ends, like the slider does.
  Future<void> nudge(WidgetTester tester, Duration step, [int times = 1]) async {
    for (var i = 0; i < times; i++) {
      final next = (slider(tester).value + step.inMinutes)
          .clamp(slider(tester).min, slider(tester).max)
          .toDouble();
      slider(tester).onChanged!(next);
      await tester.pump();
    }
  }

  testWidgets('the strip starts at zero with the slider centred and no '
      'readout', (tester) async {
    await setUpScreen(tester);

    expect(find.text('TIME SIMULATION'), findsOneWidget);
    expect(find.text('Time adjustment'), findsOneWidget);
    expect(value(tester), '0h');
    expect(caption(tester), 'Moves the Moon, not your device clock');
    expect(slider(tester).value, 0);
    expect(slider(tester).min, -360);
    expect(slider(tester).max, 360);
    expect(slider(tester).onChanged, isNotNull);
    expect(find.text('\u22126 hours'), findsOneWidget);
    expect(find.text('+6 hours'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    // The strip has no reset of its own; going back is the panel's job.
    expect(find.byKey(const Key('timeOffsetReturn')), findsNothing);
    expect(find.text('RETURN TO LIVE'), findsNothing);

    // No Skip control of its own.
    expect(find.text('Skip Time'), findsOneWidget);

    // Untouched live time looks exactly as before.
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('OFFSET'), findsNothing);
    expect(find.text('REAL-WORLD TIME'), findsNothing);
    expectIdleAt(tester, '10:30:00');

    await unmount(tester);
  });

  testWidgets('the Viewing card appears for an offset and goes when it is '
      'zero again', (tester) async {
    await setUpScreen(tester);
    expect(find.byKey(const Key('viewingCard')), findsNothing);
    expect(find.text('VIEWING'), findsNothing);

    await nudge(tester, forward);
    expect(find.byKey(const Key('viewingCard')), findsOneWidget);
    expect(find.text('VIEWING'), findsOneWidget);
    expectReadout(tester, '11:30:00', '3 Dec 2026');
    // The readout is the Viewing card's; the slider is the other card's.
    expect(
        find.descendant(
            of: find.byKey(const Key('viewingCard')), matching: sliderFinder),
        findsNothing);

    await nudge(tester, back);
    expectIdleAt(tester, '10:30:00');

    await unmount(tester);
  });

  testWidgets('Reset shows only when the controls differ and puts them back',
      (tester) async {
    await setUpScreen(tester);
    final reset = find.byKey(const Key('timeSimulationReset'));
    expect(reset, findsNothing);

    await nudge(tester, forward, 2);
    expect(reset, findsOneWidget);
    await tester.tap(reset);
    await tester.pump();
    expect(value(tester), '0h');
    expect(slider(tester).value, 0);
    expect(reset, findsNothing);
    expectIdleAt(tester, '10:30:00');

    await unmount(tester);
  });

  testWidgets('Reset drops Skip time to Standard and keeps the moment on '
      'screen', (tester) async {
    await setUpScreen(tester);
    final reset = find.byKey(const Key('timeSimulationReset'));

    await tapSpeed(tester, 'hour');
    await tester.pump();
    clockNow = clockNow.add(const Duration(minutes: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('ACCELERATING'), findsOneWidget);
    expect(reset, findsOneWidget);
    final moment = readout(tester);

    await tester.tap(reset);
    await tester.pump();
    expect(find.text('ACCELERATING'), findsNothing);
    expect(find.text('PLAYING'), findsOneWidget);
    expect(readout(tester), moment, reason: 'Reset is not a rollback');
    expect(find.text('Skip Time'), findsOneWidget);
    expect(reset, findsNothing);

    await unmount(tester);
  });

  testWidgets('a drag from zero carries on as the cards appear', (tester) async {
    await setUpScreen(tester);

    final gesture = await tester.startGesture(tester.getCenter(sliderFinder));
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump();
    final first = slider(tester).value;
    expect(first, greaterThan(0));
    expect(find.byKey(const Key('timeReadout')), findsOneWidget);

    await gesture.moveBy(const Offset(200, 0));
    await tester.pump();
    expect(slider(tester).value, greaterThan(first));
    await gesture.up();

    await unmount(tester);
  });

  testWidgets('the hour buttons shift live time; Return to Live does not duplicate '
      'the observation date', (tester) async {
    await setUpScreen(tester);

    await nudge(tester, forward, 2);
    expect(value(tester), '+2h');
    expect(caption(tester), 'Moves the Moon, not your device clock');
    expect(find.text('OFFSET'), findsOneWidget);
    expectReadout(tester, '12:30:00', '3 Dec 2026');
    expect(slider(tester).value, 120);

    // The top strip shows device time; the card carries the shifted moment.
    expect(find.byKey(const Key('observationDatePanel')), findsOneWidget);
    expect(find.text('REAL-WORLD TIME'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('header-local'))).data,
        '10:30:00');
    expect(tester.widget<Text>(find.byKey(const Key('header-date'))).data,
        '03 Dec 2026');
    expect(find.text('Return to live time'), findsOneWidget);
    // Return to Live is an action label, not a separate LIVE status tag.
    expect(find.text('LIVE'), findsNothing);
    // A steady shift is not a picked date.
    expect(find.text('SELECTED'), findsNothing);
    expect(find.text('Clear Date'), findsNothing);
    expect(find.text('Pick Date'), findsOneWidget);

    await nudge(tester, back, 3);
    expect(value(tester), '-1h');
    expectReadout(tester, '09:30:00', '3 Dec 2026');

    await unmount(tester);
  });

  testWidgets('the centre mark reads Now only on plain live time',
      (tester) async {
    await setUpScreen(tester);
    expect(find.text('Now'), findsOneWidget);

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('Now'), findsNothing);
    expect(find.text('No shift'), findsOneWidget);
    expect(caption(tester), 'Shifts the moment on screen');

    await unmount(tester);
  });

  testWidgets('tapping NOW brings the slider back to zero', (tester) async {
    await setUpScreen(tester);
    await nudge(tester, forward, 3);
    expect(value(tester), '+3h');

    await tester.tap(find.byKey(const Key('timeOffsetNow')));
    await tester.pump();
    expect(value(tester), '0h');
    expect(slider(tester).value, 0);
    expectIdleAt(tester, '10:30:00');

    await unmount(tester);
  });

  testWidgets('returning the offset slider to zero hides the panel',
      (tester) async {
    await setUpScreen(tester);
    final top = tester.getTopLeft(find.byKey(const Key('timeOffsetCard'))).dy;

    await nudge(tester, forward);
    expect(panel, findsOneWidget);
    final withPanel =
        tester.getTopLeft(find.byKey(const Key('timeOffsetCard'))).dy;
    expect(withPanel, greaterThan(top));

    // Returning to zero means the viewing time is live again.
    await nudge(tester, back);
    expect(value(tester), '0h');
    expect(panel, findsNothing);
    expect(tester.getTopLeft(find.byKey(const Key('timeOffsetCard'))).dy,
        lessThan(withPanel));

    // Moving away from zero in the opposite direction shows it again.
    await nudge(tester, back);
    expect(value(tester), '-1h');
    expect(panel, findsOneWidget);

    // Returning to zero from a negative offset also hides it.
    await nudge(tester, forward);
    expect(value(tester), '0h');
    expect(panel, findsNothing);

    await unmount(tester);
  });

  testWidgets('tapping the panel returns to live, clears the offset and '
      'plays', (tester) async {
    await setUpScreen(tester);
    await nudge(tester, forward, 2);

    await tester.tap(panel);
    await tester.pump();
    expect(panel, findsNothing);
    expect(find.text('REAL-WORLD TIME'), findsNothing);
    expect(value(tester), '0h');
    expect(slider(tester).value, 0);
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('OFFSET'), findsNothing);
    expectIdleAt(tester, '10:30:00');
    expect(find.text('Pause'), findsOneWidget);

    // A second visit works the same way.
    await nudge(tester, forward, 3);
    expect(panel, findsOneWidget);
    await tester.tap(panel);
    await tester.pump();
    expect(panel, findsNothing);
    expect(value(tester), '0h');

    await unmount(tester);
  });

  testWidgets('five-minute buttons move the offset by one slider step',
      (tester) async {
    await setUpScreen(tester);

    await nudge(tester, forward5m);
    expect(value(tester), '+5m');
    expect(slider(tester).value, 5);
    expectReadout(tester, '10:35:00', '3 Dec 2026');
    expect(panel, findsOneWidget);

    await nudge(tester, back5m);
    expect(value(tester), '0h');
    expect(slider(tester).value, 0);
    expectIdleAt(tester, '10:30:00');
    expect(panel, findsNothing);

    await nudge(tester, back5m);
    expect(value(tester), '-5m');
    expect(slider(tester).value, -5);
    expectReadout(tester, '10:25:00', '3 Dec 2026');
    expect(panel, findsOneWidget);

    await nudge(tester, forward5m);
    expect(value(tester), '0h');
    expect(panel, findsNothing);

    await unmount(tester);
  });

  testWidgets('the panel resets a paused offset to playing live time',
      (tester) async {
    await setUpScreen(tester);
    await nudge(tester, forward, 2);
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget);

    clockNow = clockNow.add(const Duration(minutes: 7));
    await tester.tap(panel);
    await tester.pump();
    expect(panel, findsNothing);
    expect(find.text('PAUSED'), findsNothing);
    expect(find.text('Pause'), findsOneWidget);
    expect(value(tester), '0h');
    expectIdleAt(tester, '10:37:00');

    await unmount(tester);
  });

  testWidgets('the panel resets Skip Time that began from an offset',
      (tester) async {
    await setUpScreen(tester);
    await nudge(tester, forward, 2);
    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(find.text('ACCELERATING'), findsOneWidget);

    await tester.tap(panel);
    await tester.pump();
    expect(panel, findsNothing);
    expect(find.text('ACCELERATING'), findsNothing);
    expect(find.text('Skip Time'), findsOneWidget);
    expect(value(tester), '0h');
    expect(find.text('LIVE'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('the panel is the reset for a picked date, and there is no Clear Date',
      (tester) async {
    Future<void> pickDay15() async {
      await tester.tap(find.text('Pick Date'));
      await pumpDialog(tester);
      await tester.tap(find.byKey(const Key('pickCustomDate')));
      await pumpDialog(tester);
      await tester.tap(find.text('15'));
      await tester.pump();
      await tester.tap(find.text('OK'));
      await pumpDialog(tester);
      await tester.tap(find.text('OK'));
      await pumpDialog(tester);
    }

    await setUpScreen(tester);
    await nudge(tester, forward, 2);
    await pickDay15();
    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('Clear Date'), findsNothing);
    expect(find.text('OFFSET'), findsNothing, reason: 'picking cleared it');

    await tester.tap(panel);
    await tester.pump();
    expect(find.text('SELECTED'), findsNothing);
    expect(find.text('Clear Date'), findsNothing);
    expect(panel, findsNothing);
    expect(find.text('LIVE'), findsOneWidget);
    expectIdleAt(tester, '10:30:00');
    expect(value(tester), '0h');

    await unmount(tester);
  });

  testWidgets('crossing midnight updates Observation Date and the card',
      (tester) async {
    await setUpScreen(tester, DateTime(2026, 12, 3, 23, 0));

    await nudge(tester, forward, 3);
    // Device time stays put; the card moves to the next day.
    expect(tester.widget<Text>(find.byKey(const Key('header-local'))).data,
        '23:00:00');
    expect(tester.widget<Text>(find.byKey(const Key('header-date'))).data,
        '03 Dec 2026');
    expect(find.textContaining('4 Dec 2026'), findsWidgets);
    expect(find.text('Return to live time'), findsOneWidget);

    await nudge(tester, back, 6);
    expect(find.textContaining('3 Dec 2026'), findsWidgets);

    await unmount(tester);
  });

  testWidgets('the slider sets the offset in five minute steps', (tester) async {
    await setUpScreen(tester);

    expect(slider(tester).divisions, 144);
    slider(tester).onChanged!(150);
    await tester.pump();
    expect(value(tester), '+2h 30m');
    expectReadout(tester, '13:00:00', '3 Dec 2026');

    slider(tester).onChanged!(-45);
    await tester.pump();
    expect(value(tester), '-45m');
    expectReadout(tester, '09:45:00', '3 Dec 2026');

    await unmount(tester);
  });

  testWidgets('it stops at six hours each way', (tester) async {
    await setUpScreen(tester);

    await nudge(tester, forward, 6);
    expect(value(tester), '+6h');
    expect(slider(tester).value, slider(tester).max);

    await nudge(tester, back, 12);
    expect(value(tester), '-6h');
    expect(slider(tester).value, slider(tester).min);

    await unmount(tester);
  });

  testWidgets('Pause and Play keep the offset', (tester) async {
    await setUpScreen(tester);
    await nudge(tester, forward, 2);

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('PAUSED'), findsOneWidget);
    expect(value(tester), '+2h');
    expectReadout(tester, '12:30:00', '3 Dec 2026');
    // Still adjustable while paused: the frozen moment moves.
    await nudge(tester, forward);
    expectReadout(tester, '13:30:00', '3 Dec 2026');
    expect(find.text('PAUSED'), findsOneWidget);

    clockNow = clockNow.add(const Duration(minutes: 20));
    await tester.tap(find.text('Play'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('OFFSET'), findsOneWidget);
    expect(value(tester), '+3h');
    expectReadout(tester, '13:30:00', '3 Dec 2026');

    await unmount(tester);
  });

  testWidgets('Skip Time starts from the shifted moment, keeps the strip live, '
      'and Stop returns to it', (tester) async {
    await setUpScreen(tester);
    await nudge(tester, forward, 2);

    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(find.text('ACCELERATING'), findsOneWidget);
    expectReadout(tester, '12:30:00', '3 Dec 2026');
    expect(slider(tester).onChanged, isNotNull);
    expect(caption(tester), 'Shifts the running time');
    expect(value(tester), '+2h');

    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.text('ACCELERATING'), findsNothing);
    expect(find.text('OFFSET'), findsOneWidget);
    expect(value(tester), '+2h');
    expect(slider(tester).onChanged, isNotNull);
    expect(find.text('Skip Time'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('picking a date clears the offset; the strip then shifts that date',
      (tester) async {
    await setUpScreen(tester);
    await nudge(tester, forward, 2);

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);
    await tester.tap(find.text('15'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);

    expect(find.text('SELECTED'), findsOneWidget);
    expect(find.text('OFFSET'), findsNothing);
    // The strip stays, back at zero, and now shifts the picked date.
    expect(value(tester), '0h');
    expect(caption(tester), 'Shifts from your picked date');
    expect(slider(tester).onChanged, isNotNull);
    await nudge(tester, forward);
    expect(value(tester), '+1h');
    expect(find.text('SELECTED'), findsOneWidget);
    await nudge(tester, back);
    expect(value(tester), '0h');

    // Clearing the date goes back to plain live time, not the old offset.
    await tester.tap(panel);
    await tester.pump();
    expect(find.text('LIVE'), findsOneWidget);
    expect(value(tester), '0h');
    expect(slider(tester).onChanged, isNotNull);
    expectIdleAt(tester, '10:30:00');

    await unmount(tester);
  });

  testWidgets('the date picker opens on the shifted time', (tester) async {
    await setUpScreen(tester);
    await nudge(tester, forward, 2);

    await tester.tap(find.text('Pick Date'));
    await pumpDialog(tester);
    await tester.tap(find.byKey(const Key('pickCustomDate')));
    await pumpDialog(tester);
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);
    await tester.tap(find.text('OK'));
    await pumpDialog(tester);

    // Today at the time the person was looking at (12:30), not 10:30.
    expect(find.text('SELECTED'), findsOneWidget);
    expectReadout(tester, '12:30:00', '3 Dec 2026');

    await unmount(tester);
  });
}
