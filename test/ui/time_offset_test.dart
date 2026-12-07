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

  Future<void> setUpScreen(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    clockNow = DateTime(2026, 12, 3, 10, 30);
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  final forward = find.byKey(const Key('timeOffsetForward'));
  final back = find.byKey(const Key('timeOffsetBack'));
  final sliderFinder = find.byKey(const Key('timeOffsetSlider'));

  String value(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const Key('timeOffsetValue')))
      .data!;
  String caption(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const Key('timeOffsetCaption')))
      .data!;
  Slider slider(WidgetTester tester) => tester.widget<Slider>(sliderFinder);
  bool buttonEnabled(WidgetTester tester, Finder button) => tester
          .widget<TextButton>(find.descendant(
              of: button, matching: find.byType(TextButton)))
          .onPressed !=
      null;

  Future<void> nudge(WidgetTester tester, Finder button, [int times = 1]) async {
    for (var i = 0; i < times; i++) {
      await tester.tap(button);
      await tester.pump();
    }
  }

  testWidgets('the strip sits above the VIEWING card, at zero, with the '
      'slider centred', (tester) async {
    await setUpScreen(tester);

    expect(find.text('TIME SOURCE'), findsOneWidget);
    expect(find.text('TIME OFFSET'), findsOneWidget);
    expect(value(tester), '0h');
    expect(caption(tester), 'Following your device clock');
    expect(slider(tester).value, 0);
    expect(slider(tester).min, -360);
    expect(slider(tester).max, 360);
    expect(slider(tester).onChanged, isNotNull);
    expect(find.text('-6h'), findsOneWidget);
    expect(find.text('+6h'), findsOneWidget);

    // Above VIEWING, below the Moon; no Skip control of its own.
    expect(tester.getTopLeft(find.byKey(const Key('timeOffsetCard'))).dy,
        lessThan(tester.getTopLeft(find.text('VIEWING')).dy));
    expect(find.text('Skip Time'), findsOneWidget);

    // Untouched live time looks exactly as before.
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('OFFSET'), findsNothing);
    expect(find.text('REAL-WORLD TIME'), findsNothing);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('the hour buttons shift live time and tag it OFFSET',
      (tester) async {
    await setUpScreen(tester);

    await nudge(tester, forward, 2);
    expect(value(tester), '+2h');
    expect(caption(tester), 'Device time 10:30:00');
    expect(find.text('OFFSET'), findsOneWidget);
    expect(find.text('LIVE'), findsNothing);
    expect(find.text('12:30:00  3 Dec 2026'), findsOneWidget);
    expect(slider(tester).value, 120);
    // A steady shift is not away from live time: nothing is pinned.
    expect(find.text('SELECTED'), findsNothing);
    expect(find.text('Clear Date'), findsNothing);
    expect(find.text('Pick Date'), findsOneWidget);

    await nudge(tester, back, 3);
    expect(value(tester), '-1h');
    expect(find.text('09:30:00  3 Dec 2026'), findsOneWidget);

    await nudge(tester, forward);
    expect(value(tester), '0h');
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('OFFSET'), findsNothing);

    await unmount(tester);
  });

  testWidgets('the slider sets the offset in five minute steps', (tester) async {
    await setUpScreen(tester);

    expect(slider(tester).divisions, 144);
    slider(tester).onChanged!(150);
    await tester.pump();
    expect(value(tester), '+2h 30m');
    expect(find.text('13:00:00  3 Dec 2026'), findsOneWidget);

    slider(tester).onChanged!(-45);
    await tester.pump();
    expect(value(tester), '-45m');
    expect(find.text('09:45:00  3 Dec 2026'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('it stops at six hours each way', (tester) async {
    await setUpScreen(tester);

    await nudge(tester, forward, 6);
    expect(value(tester), '+6h');
    expect(buttonEnabled(tester, forward), isFalse);
    expect(buttonEnabled(tester, back), isTrue);

    await nudge(tester, back, 12);
    expect(value(tester), '-6h');
    expect(buttonEnabled(tester, back), isFalse);
    expect(buttonEnabled(tester, forward), isTrue);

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
    expect(find.text('12:30:00  3 Dec 2026'), findsOneWidget);
    // Still adjustable while paused: the frozen moment moves.
    await nudge(tester, forward);
    expect(find.text('13:30:00  3 Dec 2026'), findsOneWidget);
    expect(find.text('PAUSED'), findsOneWidget);

    clockNow = clockNow.add(const Duration(minutes: 20));
    await tester.tap(find.text('Play'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('OFFSET'), findsOneWidget);
    expect(value(tester), '+3h');
    expect(find.text('13:50:00  3 Dec 2026'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('Skip Time starts from the shifted moment, dims the strip, '
      'and Stop returns to it', (tester) async {
    await setUpScreen(tester);
    await nudge(tester, forward, 2);

    await tester.tap(find.text('Skip Time'));
    await tester.pump();
    expect(find.text('ACCELERATING'), findsOneWidget);
    expect(find.text('12:30:00  3 Dec 2026'), findsOneWidget);
    expect(slider(tester).onChanged, isNull);
    expect(buttonEnabled(tester, forward), isFalse);
    expect(buttonEnabled(tester, back), isFalse);
    expect(caption(tester), 'Available on live time only');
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

  testWidgets('picking a date clears the offset and dims the strip',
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
    expect(value(tester), '0h');
    expect(slider(tester).onChanged, isNull);
    expect(caption(tester), 'Available on live time only');

    // Clearing the date goes back to plain live time, not the old offset.
    await tester.tap(find.text('Clear Date'));
    await tester.pump();
    expect(find.text('LIVE'), findsOneWidget);
    expect(value(tester), '0h');
    expect(slider(tester).onChanged, isNotNull);
    expect(find.text('10:30:00  3 Dec 2026'), findsOneWidget);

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
    expect(find.text('12:30:00  3 Dec 2026'), findsOneWidget);

    await unmount(tester);
  });
}
