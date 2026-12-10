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
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/next_phase_card.dart';
import 'package:moongazer/ui/widgets/upcoming_events_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reference moments (UTC): full moon 6 Jan 2023 23:08, then apogee
/// 8 Jan 2023 09:19. All widget tests use an injected simulation clock.
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('phase countdown formatting', () {
    test('uses a short label under one minute', () {
      expect(formatPhaseCountdown(const Duration(seconds: 59)), 'less than 1m');
    });

    test('shows hours and minutes below 24 hours', () {
      expect(formatPhaseCountdown(const Duration(hours: 3, minutes: 8)),
          '3h 08m');
    });

    test('starts at one minute', () {
      expect(formatPhaseCountdown(const Duration(minutes: 1)), '0h 01m');
    });

    test('stays in hours and minutes just under 24 hours', () {
      expect(formatPhaseCountdown(const Duration(hours: 23, minutes: 59)),
          '23h 59m');
    });

    test('switches to days and hours at exactly 24 hours', () {
      expect(formatPhaseCountdown(const Duration(hours: 24)), '1d 0h');
    });

    test('switches to days and hours at 24 hours', () {
      expect(formatPhaseCountdown(const Duration(days: 2, hours: 13, minutes: 59)),
          '2d 13h');
    });
  });

  group('spoken countdown', () {
    test('says hours and minutes', () {
      expect(phaseCountdownSpoken(const Duration(hours: 3, minutes: 8)),
          'in 3 hours and 8 minutes');
    });

    test('uses singular units', () {
      expect(phaseCountdownSpoken(const Duration(hours: 1, minutes: 1)),
          'in 1 hour and 1 minute');
    });

    test('leaves out zero parts', () {
      expect(phaseCountdownSpoken(const Duration(minutes: 45)),
          'in 45 minutes');
      expect(phaseCountdownSpoken(const Duration(hours: 2)), 'in 2 hours');
      expect(phaseCountdownSpoken(const Duration(hours: 24)), 'in 1 day');
      expect(phaseCountdownSpoken(const Duration(days: 2, hours: 13)),
          'in 2 days and 13 hours');
    });

    test('says less than a minute under one minute', () {
      expect(phaseCountdownSpoken(const Duration(seconds: 59)),
          'in less than a minute');
    });
  });

  var clockNow = DateTime.utc(2023, 1, 6, 20);

  final overrides = [
    simulationClockProvider.overrideWith(
      (ref) => SimulationClockNotifier(now: () => clockNow),
    ),
    realTimeProvider.overrideWith((ref) => Stream<DateTime>.value(clockNow)),
  ];

  group('choosing the phase', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      clockNow = DateTime.utc(2023, 1, 6, 20);
    });

    ProviderContainer makeContainer() {
      final c = ProviderContainer(overrides: overrides);
      addTearDown(c.dispose);
      return c;
    }

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 30));

    test('uses the same time as the Lunar Events card', () async {
      final state = makeContainer().read(moonStateProvider);
      final event = nextPhase(state)!;
      expect(event.kind, LunarEventKind.fullMoon);
      expect(event.time, state.fullMoon);
      await settle();
    });

    test('moves to the next phase as soon as the current one passes', () async {
      final c = makeContainer();
      final full = nextPhase(c.read(moonStateProvider))!;
      c.read(simulationClockProvider.notifier)
          .jumpTo(full.time.add(const Duration(minutes: 1)));

      final next = nextPhase(c.read(moonStateProvider))!;
      expect(next.kind, LunarEventKind.lastQuarter);
      expect(next.time.isAfter(full.time), isTrue);
      await settle();
    });

    test('nextPhase excludes apsides', () async {
      final c = makeContainer();
      final full = nextMajorEvent(c.read(moonStateProvider))!;
      c.read(simulationClockProvider.notifier)
          .jumpTo(full.time.add(const Duration(minutes: 1)));
      final state = c.read(moonStateProvider);

      expect(nextMajorEvent(state)!.kind, LunarEventKind.apogee);
      expect(nextPhase(state)!.kind, LunarEventKind.lastQuarter);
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
      double textScale = 1,
    }) async {
      SharedPreferences.setMockInitialValues(prefs);
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      clockNow = DateTime.utc(2023, 1, 6, 20).toLocal();
      await tester.pumpWidget(ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: const MainScreen(),
          ),
        ),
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

    DateTime phaseTime(WidgetTester tester, DateTime Function(MoonState) phase) {
      final state = ProviderScope.containerOf(
              tester.element(find.byType(MainScreen)))
          .read(moonStateProvider);
      return phase(state);
    }

    testWidgets('sits below the slider and VIEWING card', (tester) async {
      await setUpScreen(tester);
      final card = tester.getTopLeft(find.byKey(const Key('nextPhaseCard'))).dy;
      expect(card,
          greaterThan(tester.getTopLeft(find.byKey(const Key('timeOffsetCard'))).dy));
      expect(card, greaterThan(tester.getTopLeft(find.text('VIEWING')).dy));
      expect(find.byKey(const Key('nextRiseSetName')), findsNothing);
      await unmount(tester);
    });

    testWidgets('compact countdown follows the simulated time offset',
        (tester) async {
      await setUpScreen(tester);
      expect(text(tester, 'nextPhaseHeading'), 'NEXT PHASE');
      expect(text(tester, 'nextPhaseName'), contains('Full Moon'));
      final start = ProviderScope.containerOf(
              tester.element(find.byType(MainScreen)))
          .read(moonStateProvider);
      expect(
        text(tester, 'nextPhaseCountdown'),
        formatPhaseCountdown(start.fullMoon.difference(start.displayTime)),
      );

      await tester.tap(find.byKey(const Key('timeOffsetForward')));
      await tester.pump();
      final expected = formatPhaseCountdown(
        phaseTime(tester, (m) => m.fullMoon)
            .difference(ProviderScope.containerOf(
              tester.element(find.byType(MainScreen)),
            ).read(moonStateProvider).displayTime),
      );
      expect(text(tester, 'nextPhaseCountdown'), expected);

      await unmount(tester);
    });

    testWidgets('date-picker jumps use the injected simulation clock',
        (tester) async {
      await setUpScreen(tester);
      clockOf(tester).jumpTo(DateTime.utc(2023, 1, 8, 7));
      await tester.pump();
      expect(text(tester, 'nextPhaseName'), contains('Last Quarter'));
      final state = ProviderScope.containerOf(
              tester.element(find.byType(MainScreen)))
          .read(moonStateProvider);
      expect(
        text(tester, 'nextPhaseCountdown'),
        formatPhaseCountdown(
            nextPhase(state)!.time.difference(state.displayTime)),
      );
      await unmount(tester);
    });

    testWidgets('Skip Time advances and rolls over to the next phase',
        (tester) async {
      await setUpScreen(tester);
      clockOf(tester).startSkip();
      clockNow = clockNow.add(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 200));
      expect(text(tester, 'nextPhaseName'), contains('Last Quarter'));
      await unmount(tester);
    });

    testWidgets('announces the card once, with phase and countdown',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await setUpScreen(tester);
      final state = ProviderScope.containerOf(
              tester.element(find.byType(MainScreen)))
          .read(moonStateProvider);
      final spoken = phaseCountdownSpoken(
          nextPhase(state)!.time.difference(state.displayTime));
      expect(
        find.bySemanticsLabel(
            RegExp('^Next phase: Full Moon, ${RegExp.escape(spoken)}')),
        findsOneWidget,
      );

      // Disposed here, not in a tear-down: the framework checks for open
      // handles before tear-down callbacks run.
      semantics.dispose();
      await unmount(tester);
    });

    testWidgets('does not overflow at large text scale', (tester) async {
      await setUpScreen(tester, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('nextPhaseCard')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('location does not change which phase is shown', (tester) async {
      await setUpScreen(tester,
          prefs: {'location': kCities.first.toLocation().encode()});
      await tester.pump();
      expect(text(tester, 'nextPhaseName'), contains('Full Moon'));
      await unmount(tester);
    });
  });

  group('at phone width', () {
    Future<void> pumpCards(
      WidgetTester tester, {
      double textScale = 1,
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
                    NextPhaseCard(state: state),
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
          formatPhaseCountdown(state.nextApogee.difference(state.displayTime));
      expect(
        find.descendant(
            of: find.byKey(const Key('upcomingEventsCard')),
            matching: find.text(apogee)),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('neither card overflows at 2x text scale', (tester) async {
      await pumpCards(tester, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('nextPhaseCard')), findsOneWidget);
      expect(find.byKey(const Key('upcomingEventsCard')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
