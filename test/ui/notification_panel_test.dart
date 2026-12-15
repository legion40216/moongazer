import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/astronomy/moon_calculator.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/screens/main_screen.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The bell and the panel it drops, around the full moon of 6 Jan 2023.
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final fullMoon =
      MoonCalculator.lunation(DateTime.utc(2023, 1, 6, 20)).fullMoon.toLocal();

  /// The device time, which the tests move on.
  final deviceNow = StateProvider<DateTime>((ref) => fullMoon);

  final bell = find.byKey(const Key('notificationBell'));
  final dot = find.byKey(const Key('notificationDot'));
  final panel = find.byKey(const Key('notificationPanel'));
  final due = find.byKey(const Key('due_fullMoon'));
  final past = find.byKey(const Key('past_fullMoon'));

  Future<ProviderContainer> setUpScreen(WidgetTester tester,
      {required Duration fromFullMoon}) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final start = fullMoon.add(fromFullMoon);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        simulationClockProvider.overrideWith(
          (ref) => SimulationClockNotifier(now: () => start),
        ),
        deviceNow.overrideWith((ref) => start),
        realTimeProvider.overrideWith(
          (ref) => Stream<DateTime>.value(ref.watch(deviceNow)),
        ),
      ],
      child: MaterialApp(theme: AppTheme.dark, home: const MainScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    return ProviderScope.containerOf(tester.element(find.byType(MainScreen)));
  }

  // Never pumpAndSettle: the screen's animations never stop.
  Future<void> wait(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(bell);
    await wait(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('closeNotifications')));
    await wait(tester);
  }

  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('no red dot more than five minutes ahead', (tester) async {
    await setUpScreen(tester, fromFullMoon: const Duration(minutes: -6));
    expect(dot, findsNothing);

    await open(tester);
    expect(due, findsNothing);
    expect(find.text('Nothing due in the next 5 minutes.'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('a due event gets a red dot until the panel is opened',
      (tester) async {
    await setUpScreen(tester, fromFullMoon: const Duration(minutes: -4));
    expect(dot, findsOneWidget);

    await open(tester);
    expect(due, findsOneWidget);
    expect(past, findsNothing);
    expect(find.text('in 4 min'), findsOneWidget);
    // Due above the separator, past below it.
    expect(
        tester.getTopLeft(due).dy,
        lessThan(tester
            .getTopLeft(find.byKey(const Key('notificationSeparator')))
            .dy));
    expect(tester.takeException(), isNull);

    await close(tester);
    expect(panel, findsNothing);
    expect(dot, findsNothing);

    await unmount(tester);
  });

  testWidgets('the card moves to the past list when the event happens',
      (tester) async {
    final container =
        await setUpScreen(tester, fromFullMoon: const Duration(minutes: -4));
    await open(tester);

    container.read(deviceNow.notifier).state =
        fullMoon.add(const Duration(minutes: 1));
    await wait(tester);

    expect(due, findsNothing);
    expect(past, findsOneWidget);
    expect(
        tester.getTopLeft(past).dy,
        greaterThan(tester
            .getTopLeft(find.byKey(const Key('notificationSeparator')))
            .dy));

    await unmount(tester);
  });

  testWidgets('browsing another date leaves the panel on the device clock',
      (tester) async {
    final container =
        await setUpScreen(tester, fromFullMoon: const Duration(minutes: -4));

    container
        .read(simulationClockProvider.notifier)
        .jumpTo(DateTime.utc(1969, 7, 20, 20, 17));
    await tester.pump();

    expect(dot, findsOneWidget);
    await open(tester);
    expect(due, findsOneWidget);

    await unmount(tester);
  });

  testWidgets('swiping Tonight summary moves it to notifications until opened',
      (tester) async {
    await setUpScreen(tester, fromFullMoon: const Duration(hours: 1));

    final homeSummary = find.byKey(const ValueKey('tonight-summary-home'));
    expect(homeSummary, findsOneWidget);
    expect(dot, findsNothing);

    // The row starts below the fold on this small screen.
    await tester.ensureVisible(homeSummary);
    await tester.pump();
    await tester.drag(homeSummary, const Offset(-400, 0));
    // It slides off, then its space closes up.
    await wait(tester);
    await wait(tester);

    expect(find.byKey(const Key('open-tonight')), findsNothing);
    expect(dot, findsOneWidget);

    await tester.ensureVisible(bell);
    await tester.pump();
    await open(tester);
    final notification = find.byKey(const Key('tonightSummaryNotification'));
    expect(notification, findsOneWidget);

    await tester.tap(notification);
    await wait(tester);

    expect(panel, findsNothing);
    expect(find.byKey(const Key('tonightSheet')), findsOneWidget);
    expect(dot, findsNothing);

    await unmount(tester);
  });

  testWidgets('on another date the bell still opens the real night',
      (tester) async {
    final container =
        await setUpScreen(tester, fromFullMoon: const Duration(hours: 1));
    container
        .read(simulationClockProvider.notifier)
        .jumpTo(DateTime.utc(1957, 10, 4, 19, 28));
    await wait(tester);

    final homeSummary = find.byKey(const ValueKey('tonight-summary-home'));
    await tester.ensureVisible(homeSummary);
    await tester.pump();
    expect(find.text('The night sky on your chosen date'), findsOneWidget);
    await tester.drag(homeSummary, const Offset(-400, 0));
    await wait(tester);
    await wait(tester);

    await tester.ensureVisible(bell);
    await tester.pump();
    await open(tester);
    await tester.tap(find.byKey(const Key('tonightSummaryNotification')));
    await wait(tester);

    final sheet = find.byKey(const Key('tonightSheet'));
    expect(find.descendant(of: sheet, matching: find.text('TONIGHT')),
        findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('NIGHT SUMMARY')),
        findsNothing);

    await unmount(tester);
  });

  testWidgets('swiping up closes the panel', (tester) async {
    await setUpScreen(tester, fromFullMoon: const Duration(minutes: -4));
    await open(tester);

    await tester.fling(find.byKey(const Key('notificationHandle')),
        const Offset(0, -200), 1000);
    await wait(tester);

    expect(panel, findsNothing);

    await unmount(tester);
  });

  testWidgets('tapping a card closes the panel and shows its details card',
      (tester) async {
    await setUpScreen(tester, fromFullMoon: const Duration(hours: 1));
    await open(tester);

    await tester.tap(past);
    await wait(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(panel, findsNothing);
    expect(find.byKey(const Key('attentionGlow')), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));

    await unmount(tester);
  });
}
