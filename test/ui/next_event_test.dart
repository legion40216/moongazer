import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/core/data/cities.dart';
import 'package:moongazer/core/models/moon_state.dart';
import 'package:moongazer/core/models/next_lunar_event.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/screens/main_screen.dart';
import 'package:moongazer/ui/format.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/next_phase_card.dart';
import 'package:moongazer/ui/widgets/upcoming_events_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The "next lunar phase" card under the time offset slider.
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

  group('phase countdown formatting', () {
    test('uses a short label under one minute', () {
      expect(formatShortCountdown(const Duration(seconds: 59)), 'less than 1m');
    });

    test('shows hours and minutes below 24 hours', () {
      expect(formatShortCountdown(const Duration(hours: 3, minutes: 8)),
          '3h 08m');
    });

    test('starts at one minute', () {
      expect(formatShortCountdown(const Duration(minutes: 1)), '0h 01m');
    });

    test('stays in hours and minutes just under 24 hours', () {
      expect(formatShortCountdown(const Duration(hours: 23, minutes: 59)),
          '23h 59m');
    });

    test('switches to days and hours at exactly 24 hours', () {
      expect(formatShortCountdown(const Duration(hours: 24)), '1d 0h');
    });

    test('switches to days and hours at 24 hours', () {
      expect(formatShortCountdown(const Duration(days: 2, hours: 13, minutes: 59)),
          '2d 13h');
    });
  });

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

    test('nextPhase skips apsides and agrees with nextMajorEvent', () async {
      final c = makeContainer();
      final full = nextMajorEvent(c.read(moonStateProvider))!;
      expect(nextPhase(c.read(moonStateProvider))!.kind, LunarEventKind.fullMoon);

      // After the full moon, nextMajorEvent is the apogee; nextPhase must
      // go on to the following real phase instead.
      c
          .read(simulationClockProvider.notifier)
          .jumpTo(full.time.add(const Duration(minutes: 1)));
      final state = c.read(moonStateProvider);
      final phase = nextPhase(state)!;

      expect(nextMajorEvent(state)!.kind, LunarEventKind.apogee);
      expect(phase.kind, LunarEventKind.lastQuarter);
      expect(phase.time, state.lastQuarter);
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

    /// The countdown shows DAYS : HOURS : MINUTES as separate numbers.
    /// Returns [days, hours, minutes].
    List<int> countdown(WidgetTester tester) => find
        .descendant(
          of: find.byKey(const Key('nextPhaseCountdown')),
          matching: find.byType(Text),
        )
        .evaluate()
        .map((e) => (e.widget as Text).data!)
        .where((s) => int.tryParse(s) != null)
        .map(int.parse)
        .toList();

    /// What the countdown should read for [phase], computed from the same
    /// MoonState the screen uses: [days, hours, minutes].
    List<int> expectedCountdown(
        WidgetTester tester, DateTime Function(MoonState) phase) {
      final state = ProviderScope.containerOf(
              tester.element(find.byType(MainScreen)))
          .read(moonStateProvider);
      final left = phase(state).difference(state.displayTime);
      return [left.inDays, left.inHours % 24, left.inMinutes % 60];
    }

    SimulationClockNotifier clockOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(MainScreen)))
            .read(simulationClockProvider.notifier);

    testWidgets('sits below the slider and the VIEWING card', (tester) async {
      await setUpScreen(tester);

      final card = tester.getTopLeft(find.byKey(const Key('nextPhaseCard'))).dy;
      expect(
          card,
          greaterThan(
              tester.getTopLeft(find.byKey(const Key('timeOffsetCard'))).dy));
      expect(card, greaterThan(tester.getTopLeft(find.text('VIEWING')).dy));
      expect(find.byKey(const Key('nextRiseSetName')), findsNothing);

      await unmount(tester);
    });

    testWidgets('the countdown and the event follow the time offset',
        (tester) async {
      await setUpScreen(tester);
      expect(text(tester, 'nextPhaseHeading'), 'APPROACHING PHASE');
      expect(text(tester, 'nextPhaseName'), contains('Full Moon'));
      expect(countdown(tester), expectedCountdown(tester, (m) => m.fullMoon));
      expect(countdown(tester).sublist(0, 2), [0, 3]); // 20:00 -> 23:08

      await tester.tap(find.byKey(const Key('timeOffsetForward')));
      await tester.pump();
      expect(countdown(tester), expectedCountdown(tester, (m) => m.fullMoon));
      expect(countdown(tester).sublist(0, 2), [0, 2]);

      // Past the full moon: the card moves on to the last quarter, a week
      // away, and no longer says "approaching".
      clockOf(tester).setOffset(const Duration(hours: 4));
      await tester.pump();
      expect(text(tester, 'nextPhaseHeading'), 'NEXT LUNAR PHASE');
      expect(text(tester, 'nextPhaseName'), contains('Last Quarter'));
      expect(countdown(tester), expectedCountdown(tester, (m) => m.lastQuarter));
      expect(countdown(tester)[0], inInclusiveRange(6, 8)); // about a week

      await unmount(tester);
    });

    testWidgets('counts from a picked date', (tester) async {
      await setUpScreen(tester);

      clockOf(tester).jumpTo(DateTime.utc(2023, 1, 8, 7));
      await tester.pump();

      // Between the full moon and the last quarter (14 Jan).
      expect(text(tester, 'nextPhaseName'), contains('Last Quarter'));
      expect(countdown(tester), expectedCountdown(tester, (m) => m.lastQuarter));
      expect(countdown(tester)[0], inInclusiveRange(5, 6));

      await unmount(tester);
    });

    testWidgets('keeps up with Skip Time', (tester) async {
      await setUpScreen(tester);

      clockOf(tester).startSkip(); // one hour per second
      clockNow = clockNow.add(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 200));

      // Four hours on, the full moon (23:08) has passed.
      expect(text(tester, 'nextPhaseName'), contains('Last Quarter'));

      await unmount(tester);
    });

    testWidgets('a location does not change the phase card', (tester) async {
      await setUpScreen(tester,
          prefs: {'location': kCities.first.toLocation().encode()});
      await tester.pump();

      expect(text(tester, 'nextPhaseName'), contains('Full Moon'),
          reason: 'rise and set never take over the phase card');
      expect(countdown(tester), expectedCountdown(tester, (m) => m.fullMoon));

      await unmount(tester);
    });
  });

  group('at phone width', () {
    Future<void> pumpCards(
      WidgetTester tester, {
      double textScale = 1,
      bool showPhaseCard = true,
    }) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      clockNow = DateTime.utc(2023, 1, 6, 20).toLocal();
      await tester.pumpWidget(ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(360, 800),
              textScaler: TextScaler.linear(textScale),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: Consumer(builder: (context, ref, _) {
                  final state = ref.watch(moonStateProvider);
                  return Column(children: [
                    if (showPhaseCard) NextPhaseCard(state: state),
                    UpcomingEventsCard(state: state),
                  ]);
                }),
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
    }

    Finder inCard(String cardKey, String label) => find.descendant(
        of: find.byKey(Key(cardKey)), matching: find.text(label));

    testWidgets('a phase shows only in the phase card', (tester) async {
      await pumpCards(tester);
      expect(inCard('nextPhaseCard', 'Full Moon'), findsOneWidget);
      expect(inCard('upcomingEventsCard', 'Full Moon'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a non-phase event shows only in Upcoming Events',
        (tester) async {
      await pumpCards(tester);
      expect(inCard('upcomingEventsCard', 'Apogee'), findsOneWidget);
      expect(inCard('nextPhaseCard', 'Apogee'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Upcoming Events uses the short countdown format',
        (tester) async {
      await pumpCards(tester);
      final state = ProviderScope.containerOf(
              tester.element(find.byKey(const Key('nextPhaseCard'))))
          .read(moonStateProvider);
      final apogee =
          formatShortCountdown(state.nextApogee.difference(state.displayTime));
      expect(
        find.descendant(
            of: find.byKey(const Key('upcomingEventsCard')),
            matching: find.text(apogee)),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('both cards fit a 360px phone', (tester) async {
      await pumpCards(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('nextPhaseCard')), findsOneWidget);
      expect(find.byKey(const Key('upcomingEventsCard')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Upcoming Events does not overflow at 2x text scale',
        (tester) async {
      await pumpCards(tester, textScale: 2, showPhaseCard: false);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('upcomingEventsCard')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
