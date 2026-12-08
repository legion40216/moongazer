import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/core/data/cities.dart';
import 'package:moongazer/core/models/next_lunar_event.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/screens/main_screen.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The "next lunar event" card under the time offset slider.
///
/// Reference moments (UTC): full moon 6 Jan 2023 23:08, then apogee
/// 8 Jan 2023 09:19.
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  var clockNow = DateTime.utc(2023, 1, 6, 20);

  final overrides = [
    simulationClockProvider.overrideWith(
      (ref) => SimulationClockNotifier(now: () => clockNow),
    ),
    realTimeProvider.overrideWith((ref) => Stream<DateTime>.value(clockNow)),
  ];

  group('choosing the event', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      clockNow = DateTime.utc(2023, 1, 6, 20);
    });

    ProviderContainer makeContainer() {
      final c = ProviderContainer(overrides: overrides);
      addTearDown(c.dispose);
      return c;
    }

    // Let the mock preferences and the eclipse search finish before disposal.
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 30));

    test('uses the same time as the Lunar Events card', () async {
      final state = makeContainer().read(moonStateProvider);
      final event = nextMajorEvent(state)!;

      expect(event.kind, LunarEventKind.fullMoon);
      expect(event.time, state.fullMoon);
      await settle();
    });

    test('moves on once an event has passed', () async {
      final c = makeContainer();
      final full = nextMajorEvent(c.read(moonStateProvider))!;

      c
          .read(simulationClockProvider.notifier)
          .jumpTo(full.time.add(const Duration(minutes: 1)));
      final next = nextMajorEvent(c.read(moonStateProvider))!;

      expect(next.kind, LunarEventKind.apogee);
      expect(next.time.isAfter(full.time), isTrue);
      await settle();
    });

    test('has no moonrise or moonset without a location', () async {
      expect(nextRiseOrSet(makeContainer().read(moonStateProvider)), isNull);
      await settle();
    });
  });

  group('on the main screen', () {
    Future<void> setUpScreen(
      WidgetTester tester, {
      Map<String, Object> prefs = const {},
    }) async {
      SharedPreferences.setMockInitialValues(prefs);
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      clockNow = DateTime.utc(2023, 1, 6, 20).toLocal();
      await tester.pumpWidget(ProviderScope(
        overrides: overrides,
        child: MaterialApp(theme: AppTheme.dark, home: const MainScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> unmount(WidgetTester tester) =>
        tester.pumpWidget(const SizedBox());

    String text(WidgetTester tester, String key) =>
        tester.widget<Text>(find.byKey(Key(key))).data!;

    SimulationClockNotifier clockOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(MainScreen)))
            .read(simulationClockProvider.notifier);

    testWidgets('sits between the slider and the VIEWING card', (tester) async {
      await setUpScreen(tester);

      final card = tester.getTopLeft(find.byKey(const Key('nextEventCard'))).dy;
      expect(
          card,
          greaterThan(
              tester.getTopLeft(find.byKey(const Key('timeOffsetCard'))).dy));
      expect(card, lessThan(tester.getTopLeft(find.text('VIEWING')).dy));
      expect(find.byKey(const Key('nextRiseSetName')), findsNothing);

      await unmount(tester);
    });

    testWidgets('the countdown and the event follow the time offset',
        (tester) async {
      await setUpScreen(tester);
      expect(text(tester, 'nextEventHeading'), 'APPROACHING');
      expect(text(tester, 'nextEventName'), contains('Full Moon'));
      expect(text(tester, 'nextEventCountdown'), startsWith('in 0d 3h'));

      await tester.tap(find.byKey(const Key('timeOffsetForward')));
      await tester.pump();
      expect(text(tester, 'nextEventCountdown'), startsWith('in 0d 2h'));

      // Past the full moon: the apogee is more than a day away.
      clockOf(tester).setOffset(const Duration(hours: 4));
      await tester.pump();
      expect(text(tester, 'nextEventHeading'), 'NEXT LUNAR EVENT');
      expect(text(tester, 'nextEventName'), contains('Apogee'));
      expect(text(tester, 'nextEventCountdown'), startsWith('in 1d 9h'));

      await unmount(tester);
    });

    testWidgets('counts from a picked date', (tester) async {
      await setUpScreen(tester);

      clockOf(tester).jumpTo(DateTime.utc(2023, 1, 8, 7));
      await tester.pump();

      expect(text(tester, 'nextEventName'), contains('Apogee'));
      expect(text(tester, 'nextEventCountdown'), startsWith('in 0d 2h'));

      await unmount(tester);
    });

    testWidgets('keeps up with Skip Time', (tester) async {
      await setUpScreen(tester);

      clockOf(tester).startSkip(); // one hour per second
      clockNow = clockNow.add(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 200));

      expect(text(tester, 'nextEventName'), contains('Apogee'));

      await unmount(tester);
    });

    testWidgets('adds a moonrise or moonset line once there is a location',
        (tester) async {
      await setUpScreen(tester,
          prefs: {'location': kCities.first.toLocation().encode()});
      await tester.pump();

      expect(text(tester, 'nextRiseSetName'), contains('Moon'));
      expect(text(tester, 'nextRiseSetCountdown'), startsWith('in '));
      expect(text(tester, 'nextEventName'), contains('Full Moon'),
          reason: 'rise and set never take over the main line');

      await unmount(tester);
    });
  });
}
