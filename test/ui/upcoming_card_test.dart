import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/astronomy/eclipse_calculator.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/core/data/cities.dart';
import 'package:moongazer/core/models/moon_state.dart';
import 'package:moongazer/core/models/next_lunar_event.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/format.dart';
import 'package:moongazer/ui/screens/main_screen.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/recent_events_card.dart';
import 'package:moongazer/ui/widgets/upcoming_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Upcoming card under the time offset slider: events above, the next
/// lunar phase pinned below.
///
/// Reference moments (UTC): full moon 6 Jan 2023 23:08, then apogee
/// 8 Jan 2023 09:19. Expected countdowns are always computed from the same
/// MoonState the screen uses, never typed in.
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

  group('short countdown formatting', () {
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

    test('shows days and hours beyond that', () {
      expect(
          formatShortCountdown(const Duration(days: 2, hours: 13, minutes: 59)),
          '2d 13h');
    });
  });

  group('countdown phrase', () {
    test('says less than a minute under one minute', () {
      expect(formatCountdownPhrase(const Duration(seconds: 30)),
          'In less than a minute');
    });

    test('uses hours and minutes under a day', () {
      expect(formatCountdownPhrase(const Duration(hours: 3, minutes: 8)),
          'In 3h 08m');
      expect(formatCountdownPhrase(const Duration(hours: 23, minutes: 59)),
          'In 23h 59m');
    });

    test('uses days and hours from a day out', () {
      expect(formatCountdownPhrase(const Duration(days: 3, hours: 8, minutes: 40)),
          'In 3 days · 8 hours');
    });

    test('uses singular units and drops a zero part', () {
      expect(formatCountdownPhrase(const Duration(days: 1, hours: 1)),
          'In 1 day · 1 hour');
      expect(formatCountdownPhrase(const Duration(hours: 24)), 'In 1 day');
      expect(formatCountdownPhrase(const Duration(days: 2, minutes: 30)),
          'In 2 days');
    });
  });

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

    // Let the mock preferences and the eclipse search finish before disposal.
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 30));

    test('uses the same time as the Lunar Events card', () async {
      final state = makeContainer().read(moonStateProvider);
      final event = nextPhase(state)!;

      expect(event.kind, LunarEventKind.fullMoon);
      expect(event.time, state.fullMoon);
      await settle();
    });

    test('skips apsides and moves on once a phase has passed', () async {
      final c = makeContainer();
      final full = nextPhase(c.read(moonStateProvider))!;

      c
          .read(simulationClockProvider.notifier)
          .jumpTo(full.time.add(const Duration(minutes: 1)));
      final state = c.read(moonStateProvider);
      final phase = nextPhase(state)!;

      // The apogee comes first now, but it is not a phase.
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

    MoonState stateOf(WidgetTester tester) => ProviderScope.containerOf(
            tester.element(find.byType(MainScreen)))
        .read(moonStateProvider);

    SimulationClockNotifier clockOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(MainScreen)))
            .read(simulationClockProvider.notifier);

    /// What the pinned phase countdown should read for [phase].
    String expectedPhrase(WidgetTester tester, DateTime Function(MoonState) phase) {
      final state = stateOf(tester);
      return formatCountdownPhrase(phase(state).difference(state.displayTime));
    }

    testWidgets('sits below the slider and the VIEWING card', (tester) async {
      await setUpScreen(tester);

      final card = tester.getTopLeft(find.byKey(const Key('upcomingCard'))).dy;
      expect(
          card,
          greaterThan(
              tester.getTopLeft(find.byKey(const Key('timeOffsetCard'))).dy));
      expect(card, greaterThan(tester.getTopLeft(find.text('VIEWING')).dy));
      expect(find.byKey(const Key('nextRiseSetName')), findsNothing);

      await unmount(tester);
    });

    testWidgets('pins the phase below the events', (tester) async {
      await setUpScreen(tester);

      final apsis = tester
          .getTopLeft(find.byKey(const Key('upcomingRow_apogee'))).dy;
      final phase =
          tester.getTopLeft(find.byKey(const Key('nextPhaseSection'))).dy;
      expect(phase, greaterThan(apsis));
      expect(text(tester, 'nextPhaseName'), contains('Full Moon'));

      await unmount(tester);
    });

    testWidgets('without a location there is no moonrise or moonset row',
        (tester) async {
      await setUpScreen(tester);

      expect(find.byKey(const Key('upcomingRow_moonrise')), findsNothing);
      expect(find.byKey(const Key('upcomingRow_moonset')), findsNothing);
      expect(find.byKey(const Key('upcomingRow_apogee')), findsOneWidget);

      await unmount(tester);
    });

    testWidgets('with a location the next moonrise or moonset is listed',
        (tester) async {
      await setUpScreen(tester,
          prefs: {'location': kCities.first.toLocation().encode()});
      await tester.pump(const Duration(milliseconds: 100));

      final riseSet = nextRiseOrSet(stateOf(tester));
      expect(riseSet, isNotNull);
      expect(find.byKey(Key('upcomingRow_${riseSet!.kind.name}')),
          findsOneWidget);
      // The location never changes which phase is next.
      expect(text(tester, 'nextPhaseName'), contains('Full Moon'));

      await unmount(tester);
    });

    testWidgets('the phase countdown and name follow the time offset',
        (tester) async {
      await setUpScreen(tester);
      expect(text(tester, 'nextPhaseHeading'), 'APPROACHING PHASE');
      expect(text(tester, 'nextPhaseName'), contains('Full Moon'));
      expect(text(tester, 'nextPhaseCountdown'),
          expectedPhrase(tester, (m) => m.fullMoon));
      expect(text(tester, 'nextPhaseCountdown'), startsWith('In 3h'));

      await tester.tap(find.byKey(const Key('timeOffsetForward')));
      await tester.pump();
      expect(text(tester, 'nextPhaseCountdown'),
          expectedPhrase(tester, (m) => m.fullMoon));
      expect(text(tester, 'nextPhaseCountdown'), startsWith('In 2h'));

      // Past the full moon: on to the last quarter, about a week away, and
      // no longer "approaching".
      clockOf(tester).setOffset(const Duration(hours: 4));
      await tester.pump();
      expect(text(tester, 'nextPhaseHeading'), 'NEXT LUNAR PHASE');
      expect(text(tester, 'nextPhaseName'), contains('Last Quarter'));
      expect(text(tester, 'nextPhaseCountdown'),
          expectedPhrase(tester, (m) => m.lastQuarter));
      expect(text(tester, 'nextPhaseCountdown'), contains('days'));

      await unmount(tester);
    });

    testWidgets('counts from a picked date', (tester) async {
      await setUpScreen(tester);

      clockOf(tester).jumpTo(DateTime.utc(2023, 1, 8, 7));
      await tester.pump();

      // Between the full moon and the last quarter (14 Jan).
      expect(text(tester, 'nextPhaseName'), contains('Last Quarter'));
      expect(text(tester, 'nextPhaseCountdown'),
          expectedPhrase(tester, (m) => m.lastQuarter));

      await unmount(tester);
    });

    testWidgets('lists what just passed below the Upcoming card',
        (tester) async {
      await setUpScreen(tester);
      expect(find.byKey(const Key('recentCard')), findsNothing);

      clockOf(tester).jumpTo(stateOf(tester).fullMoon.add(const Duration(hours: 2)));
      await tester.pump();

      expect(find.byKey(const Key('recentRow_fullMoon')), findsOneWidget);
      expect(
          tester.getTopLeft(find.byKey(const Key('recentCard'))).dy,
          greaterThan(
              tester.getTopLeft(find.byKey(const Key('upcomingCard'))).dy));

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
  });

  group('at phone width', () {
    Future<void> pumpCard(
      WidgetTester tester, {
      double textScale = 1,
      bool withRecent = false,
      MoonState Function(MoonState)? tweak,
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
                  final shown = tweak?.call(state) ?? state;
                  return Column(children: [
                    UpcomingCard(state: shown),
                    if (withRecent) RecentEventsCard(state: shown),
                  ]);
                }),
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
    }

    MoonState Function(MoonState) eclipseIn(Duration d,
            {bool solar = true}) =>
        (s) {
          final eclipse = EclipseEvent(
            date: s.displayTime.add(d),
            isSolar: solar,
            type: EclipseType.total,
          );
          return solar
              ? s.copyWith(nextSolarEclipse: eclipse)
              : s.copyWith(nextLunarEclipse: eclipse);
        };

    Finder inside(String key, String label) => find.descendant(
        of: find.byKey(Key(key)), matching: find.text(label));

    Future<void> unmount(WidgetTester tester) =>
        tester.pumpWidget(const SizedBox());

    testWidgets('fits a 360px phone', (tester) async {
      await pumpCard(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('upcomingCard')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('fits at 2x text scale with every row showing',
        (tester) async {
      await pumpCard(tester,
          textScale: 2, tweak: eclipseIn(const Duration(hours: 5)));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('upcomingRow_solarEclipse')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('a phase shows only in the phase section', (tester) async {
      await pumpCard(tester);
      expect(inside('nextPhaseSection', 'Full Moon'), findsOneWidget);
      expect(inside('upcomingRow_apogee', 'Full Moon'), findsNothing);
      expect(find.text('Full Moon'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('the apsis row uses the short countdown', (tester) async {
      await pumpCard(tester);
      final state = ProviderScope.containerOf(
              tester.element(find.byKey(const Key('upcomingCard'))))
          .read(moonStateProvider);
      final expected =
          formatShortCountdown(state.nextApogee.difference(state.displayTime));
      expect(inside('upcomingRow_apogee', expected), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('the soonest event is featured, with a progress bar',
        (tester) async {
      await pumpCard(tester, tweak: eclipseIn(const Duration(hours: 5)));

      expect(find.byKey(const Key('upcomingFeaturedName')), findsOneWidget);
      expect(
          tester.widget<Text>(find.byKey(const Key('upcomingFeaturedName'))).data,
          'Solar Eclipse');
      expect(
        find.descendant(
            of: find.byKey(const Key('upcomingRow_solarEclipse')),
            matching: find.byKey(const Key('upcomingProgress'))),
        findsOneWidget,
      );
      // The other event is a compact row without a bar.
      expect(find.byKey(const Key('upcomingRow_apogee')), findsOneWidget);
      expect(
        find.descendant(
            of: find.byKey(const Key('upcomingRow_apogee')),
            matching: find.byKey(const Key('upcomingProgress'))),
        findsNothing,
      );
      await unmount(tester);
    });

    testWidgets('a lone event is featured', (tester) async {
      await pumpCard(tester);
      expect(
        find.descendant(
            of: find.byKey(const Key('upcomingRow_apogee')),
            matching: find.byKey(const Key('upcomingProgress'))),
        findsOneWidget,
      );
      await unmount(tester);
    });

    testWidgets('the bar is filled as far as eventProgress says',
        (tester) async {
      await pumpCard(tester);
      final state = ProviderScope.containerOf(
              tester.element(find.byKey(const Key('upcomingCard'))))
          .read(moonStateProvider);
      final expected = eventProgress(
          UpcomingLunarEvent(LunarEventKind.apogee, state.nextApogee),
          state.displayTime);

      final bar = tester.widget<FractionallySizedBox>(find.descendant(
          of: find.byKey(const Key('upcomingProgress')),
          matching: find.byType(FractionallySizedBox)));
      expect(bar.widthFactor, closeTo(expected, 1e-9));
      await unmount(tester);
    });

    // Three hours after the full moon, with a moonrise an hour ago.
    MoonState afterFullMoon(MoonState s) => s.copyWith(
          displayTime: s.fullMoon.add(const Duration(hours: 3)),
          lastMoonrise: s.fullMoon.add(const Duration(hours: 2)),
        );

    testWidgets('Just passed is absent when nothing happened lately',
        (tester) async {
      await pumpCard(tester, withRecent: true);
      expect(find.byKey(const Key('recentCard')), findsNothing);
      await unmount(tester);
    });

    testWidgets('Just passed lists the phase that passed, with how long ago',
        (tester) async {
      await pumpCard(tester,
          withRecent: true,
          tweak: (s) => s.copyWith(
              displayTime: s.fullMoon.add(const Duration(hours: 3))));

      expect(find.byKey(const Key('recentHeading')), findsOneWidget);
      expect(find.byKey(const Key('recentRow_fullMoon')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('recentAgo_fullMoon'))).data,
        formatAgo(const Duration(hours: 3)),
      );
      await unmount(tester);
    });

    testWidgets('Just passed lists the newest first', (tester) async {
      await pumpCard(tester, withRecent: true, tweak: afterFullMoon);

      final rise =
          tester.getTopLeft(find.byKey(const Key('recentRow_moonrise'))).dy;
      final full =
          tester.getTopLeft(find.byKey(const Key('recentRow_fullMoon'))).dy;
      expect(rise, lessThan(full));
      await unmount(tester);
    });

    testWidgets('Just passed sits below the Upcoming card', (tester) async {
      await pumpCard(tester, withRecent: true, tweak: afterFullMoon);
      // Each card's box includes its own margin, so they meet exactly.
      expect(
          tester.getTopLeft(find.byKey(const Key('recentCard'))).dy,
          greaterThanOrEqualTo(
              tester.getBottomLeft(find.byKey(const Key('upcomingCard'))).dy));
      await unmount(tester);
    });

    testWidgets('both cards fit at 2x text scale', (tester) async {
      await pumpCard(tester,
          textScale: 2, withRecent: true, tweak: afterFullMoon);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('recentCard')), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('an eclipse over 60 days away has no row', (tester) async {
      await pumpCard(tester, tweak: eclipseIn(const Duration(days: 90)));
      expect(find.byKey(const Key('upcomingRow_solarEclipse')), findsNothing);
      await unmount(tester);
    });

    testWidgets('an eclipse within 60 days has a normal row', (tester) async {
      await pumpCard(tester, tweak: eclipseIn(const Duration(days: 30)));
      expect(find.byKey(const Key('upcomingRow_solarEclipse')), findsOneWidget);
      expect(find.byKey(const Key('upcomingEmphasis')), findsNothing);
      await unmount(tester);
    });

    testWidgets('an eclipse within a week says so', (tester) async {
      await pumpCard(tester, tweak: eclipseIn(const Duration(days: 5)));
      expect(find.text('WITHIN A WEEK'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('an eclipse within 24 hours says so', (tester) async {
      await pumpCard(tester,
          tweak: eclipseIn(const Duration(hours: 12), solar: false));
      expect(find.byKey(const Key('upcomingRow_lunarEclipse')), findsOneWidget);
      expect(inside('upcomingRow_lunarEclipse', 'WITHIN 24 HOURS'),
          findsOneWidget);
      await unmount(tester);
    });

    testWidgets('an eclipse at the full moon is a row, not the phase',
        (tester) async {
      await pumpCard(tester, tweak: (s) {
        return s.copyWith(
          nextSolarEclipse: EclipseEvent(
            date: s.fullMoon,
            isSolar: true,
            type: EclipseType.total,
          ),
        );
      });
      expect(find.byKey(const Key('upcomingRow_solarEclipse')), findsOneWidget);
      expect(inside('nextPhaseSection', 'Full Moon'), findsOneWidget);
      expect(inside('upcomingRow_solarEclipse', 'Full Moon'), findsNothing);
      await unmount(tester);
    });
  });
}
