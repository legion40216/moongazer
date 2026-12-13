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
import 'package:moongazer/ui/screens/calendar_screen.dart';
import 'package:moongazer/ui/widgets/attention_blink.dart';
import 'package:moongazer/ui/widgets/infographic_cards.dart';
import 'package:moongazer/ui/widgets/moon_phase_icon.dart';
import 'package:moongazer/ui/widgets/phase_sheet.dart';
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

  /// The row for an event kind: the featured one or a compact one.
  Finder eventRow(String kind) => find.byWidgetPredicate((w) =>
      w.key == Key('upcomingRow_$kind') ||
      w.key == Key('upcomingFeatured_$kind'));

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
    String expectedCountdown(WidgetTester tester, DateTime Function(MoonState) phase) {
      final state = stateOf(tester);
      return formatShortCountdown(phase(state).difference(state.displayTime));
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

    testWidgets('tapping an event scrolls to its card', (tester) async {
      await setUpScreen(tester);
      tester.view.physicalSize = const Size(400, 800);
      await tester.pump();

      final row = eventRow('apogee');
      final card = find.byType(PeriapsisCard);
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getTopLeft(card).dy, inInclusiveRange(0, 400));

      // Once the scroll arrives, that card alone blinks, then stops.
      final glow = find.byKey(const Key('attentionGlow'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(glow, findsOneWidget);
      expect(
          find.descendant(
              of: find.ancestor(
                  of: card, matching: find.byType(AttentionBlink)),
              matching: glow),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(glow, findsNothing);

      await unmount(tester);
    });

    testWidgets('tapping the upcoming phase opens its details',
        (tester) async {
      await setUpScreen(tester);

      await tester.tap(find.byKey(const Key('nextPhaseName')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(PhaseDetails), findsOneWidget);
      expect(text(tester, 'phaseSheetTitle'), 'Full Moon');

      await unmount(tester);
    });

    testWidgets('the centred link under the phase goes to the lunar cycle',
        (tester) async {
      await setUpScreen(tester);

      final link = find.byKey(const Key('viewLunarCycle'));
      final summary = find.byKey(const Key('nextPhaseSummary'));
      expect(tester.getTopLeft(link).dy,
          greaterThan(tester.getBottomLeft(summary).dy));
      expect(tester.getCenter(link).dx,
          closeTo(tester.getCenter(summary).dx, 0.5));

      await tester.tap(link);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byKey(const Key('attentionGlow')), findsOneWidget);
      expect(find.byType(CalendarScreen), findsNothing);

      await unmount(tester);
    });

    testWidgets('the lunar cycle card opens the calendar', (tester) async {
      await setUpScreen(tester);

      final link = find.descendant(
          of: find.byType(LunarEventsCard),
          matching: find.byKey(const Key('viewLunarCalendar')));
      await tester.ensureVisible(link);
      await tester.pump();
      await tester.tap(link);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(CalendarScreen), findsOneWidget);

      await unmount(tester);
    });

    testWidgets('tapping the Next line does nothing', (tester) async {
      await setUpScreen(tester);

      await tester.tap(find.byKey(const Key('nextPhaseSummaryValue')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(PhaseDetails), findsNothing);
      expect(find.byKey(const Key('attentionGlow')), findsNothing);

      await unmount(tester);
    });

    testWidgets('keeps Upcoming above the lunar phase', (tester) async {
      await setUpScreen(tester);

      final upcoming = tester.getTopLeft(find.byKey(const Key('upcomingHeading'))).dy;
      final phase = tester.getTopLeft(find.byKey(const Key('nextPhaseSection'))).dy;
      expect(phase, greaterThan(upcoming));
      expect(text(tester, 'nextPhaseName'), contains('Full Moon'));
      expect(text(tester, 'nextPhaseSummaryLabel'), 'Next');
      final followingDate =
          formatEventDateTime(stateOf(tester).lastQuarter).split(' · ').first;
      expect(text(tester, 'nextPhaseSummaryValue'), 'Last Quarter • $followingDate');
      // Its own Moon sits just before the name.
      final icon = find.byKey(const Key('nextPhaseSummaryIcon'));
      expect(tester.widget<MoonPhaseIcon>(icon).elongation,
          phaseElongation(LunarEventKind.lastQuarter));
      expect(
          tester.getTopRight(icon).dx,
          lessThan(tester
              .getTopLeft(find.byKey(const Key('nextPhaseSummaryValue')))
              .dx));
      // The countdown sits on the right, leaving room only for the chevron.
      expect(
          tester.getTopRight(find.byKey(const Key('nextPhaseCountdown'))).dx,
          closeTo(
              tester.getTopRight(find.byKey(const Key('nextPhaseSummary'))).dx -
                  22,
              0.1));

      await unmount(tester);
    });

    testWidgets('without a location there is no moonrise or moonset row',
        (tester) async {
      await setUpScreen(tester);

      expect(eventRow('moonrise'), findsNothing);
      expect(eventRow('moonset'), findsNothing);
      expect(eventRow('apogee'), findsOneWidget);

      await unmount(tester);
    });

    testWidgets('with a location the next moonrise or moonset is listed',
        (tester) async {
      await setUpScreen(tester,
          prefs: {'location': kCities.first.toLocation().encode()});
      await tester.pump(const Duration(milliseconds: 100));

      final riseSet = nextRiseOrSet(stateOf(tester));
      expect(riseSet, isNotNull);
      expect(eventRow(riseSet!.kind.name),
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
          expectedCountdown(tester, (m) => m.fullMoon));
      expect(text(tester, 'nextPhaseCountdown'), startsWith('3h'));

      await tester.tap(find.byKey(const Key('timeOffsetForward')));
      await tester.pump();
      expect(text(tester, 'nextPhaseCountdown'),
          expectedCountdown(tester, (m) => m.fullMoon));
      expect(text(tester, 'nextPhaseCountdown'), startsWith('2h'));

      // Past the full moon: on to the last quarter, about a week away, and
      // no longer "approaching".
      clockOf(tester).setOffset(const Duration(hours: 4));
      await tester.pump();
      expect(text(tester, 'nextPhaseHeading'), 'UPCOMING LUNAR PHASE');
      expect(text(tester, 'nextPhaseName'), contains('Last Quarter'));
      expect(text(tester, 'nextPhaseCountdown'),
          expectedCountdown(tester, (m) => m.lastQuarter));
      expect(text(tester, 'nextPhaseCountdown'), contains('d '));

      await unmount(tester);
    });

    testWidgets('counts from a picked date', (tester) async {
      await setUpScreen(tester);

      clockOf(tester).jumpTo(DateTime.utc(2023, 1, 8, 7));
      await tester.pump();

      // Between the full moon and the last quarter (14 Jan).
      expect(text(tester, 'nextPhaseName'), contains('Last Quarter'));
      expect(text(tester, 'nextPhaseCountdown'),
          expectedCountdown(tester, (m) => m.lastQuarter));

      await unmount(tester);
    });

    testWidgets('places Just Passed between Upcoming and Lunar Phase',
        (tester) async {
      await setUpScreen(tester);
      expect(find.byKey(const Key('recentHeading')), findsNothing);

      clockOf(tester).jumpTo(stateOf(tester).fullMoon.add(const Duration(hours: 2)));
      await tester.pump();

      expect(find.byKey(const Key('recentHeading')), findsOneWidget);
      final upcomingY = tester.getTopLeft(find.byKey(const Key('upcomingHeading'))).dy;
      final recentY = tester.getTopLeft(find.byKey(const Key('recentHeading'))).dy;
      final phaseY = tester.getTopLeft(find.byKey(const Key('nextPhaseSection'))).dy;
      expect(recentY, greaterThan(upcomingY));
      expect(phaseY, greaterThan(recentY));
      await tester.tap(find.byKey(const Key('recentToggle')));
      // Not pumpAndSettle: the main screen never stops animating. Run out
      // the card's 220 ms expand instead.
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('recentRow_fullMoon')), findsOneWidget);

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
      MoonState Function(MoonState)? tweak,
      ValueChanged<LunarEventKind>? onEventTap,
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
                    UpcomingCard(
                      state: shown,
                      onEventTap: onEventTap,
                      onPhaseTap: onEventTap == null ? null : (_) {},
                    ),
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
        of: key.startsWith('upcomingRow_')
            ? eventRow(key.substring('upcomingRow_'.length))
            : find.byKey(Key(key)),
        matching: find.text(label));

    Future<void> unmount(WidgetTester tester) =>
        tester.pumpWidget(const SizedBox());

    testWidgets('tappable entries show chevrons in one column',
        (tester) async {
      await pumpCard(tester, textScale: 2, onEventTap: (_) {});
      expect(tester.takeException(), isNull);

      // The upcoming rows and the lunar phase.
      final chevrons = find.byIcon(Icons.chevron_right);
      final count = chevrons.evaluate().length;
      expect(count, greaterThanOrEqualTo(2));
      final edge = tester.getTopRight(chevrons.first).dx;
      for (var i = 1; i < count; i++) {
        expect(tester.getTopRight(chevrons.at(i)).dx, closeTo(edge, 0.1));
      }

      await unmount(tester);
    });

    testWidgets('entries that lead nowhere show no chevron', (tester) async {
      await pumpCard(tester);

      expect(find.byIcon(Icons.chevron_right), findsNothing);

      await unmount(tester);
    });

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
      expect(eventRow('solarEclipse'), findsOneWidget);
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

    testWidgets('soonest event stays lightly featured without a progress bar',
        (tester) async {
      await pumpCard(tester, tweak: eclipseIn(const Duration(hours: 5)));
      expect(
          find.byKey(const Key('upcomingFeatured_solarEclipse')),
          findsOneWidget);
      expect(find.byKey(const Key('upcomingFeaturedName')), findsOneWidget);
      expect(
          find.byKey(const Key('upcomingFeaturedCountdown')), findsOneWidget);
      expect(eventRow('apogee'), findsOneWidget);
      expect(find.byKey(const Key('upcomingProgress')), findsNothing);
      await unmount(tester);
    });

    // Three hours after the full moon, with a moonrise an hour ago.
    MoonState afterFullMoon(MoonState s) => s.copyWith(
          displayTime: s.fullMoon.add(const Duration(hours: 3)),
          lastMoonrise: s.fullMoon.add(const Duration(hours: 2)),
        );

    testWidgets('Just passed is absent when nothing happened lately',
        (tester) async {
      await pumpCard(tester);
      expect(find.byKey(const Key('recentHeading')), findsNothing);
      await unmount(tester);
    });

    testWidgets('Just passed is a centered collapsed divider with a count',
        (tester) async {
      await pumpCard(
        tester,
        tweak: (s) => s.copyWith(
          displayTime: s.fullMoon.add(const Duration(hours: 3)),
        ),
      );

      expect(find.byKey(const Key('recentHeading')), findsOneWidget);
      expect(find.byKey(const Key('recentCount')), findsOneWidget);
      expect(find.byKey(const Key('recentEventsExpanded')), findsNothing);
      expect(find.byKey(const Key('recentRow_fullMoon')), findsNothing);

      await tester.tap(find.byKey(const Key('recentToggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('recentRow_fullMoon')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('recentAgo_fullMoon'))).data,
        formatAgo(const Duration(hours: 3)),
      );
      await unmount(tester);
    });

    testWidgets('expanding Just passed lists events newest first',
        (tester) async {
      await pumpCard(tester, tweak: afterFullMoon);
      await tester.tap(find.byKey(const Key('recentToggle')));
      await tester.pumpAndSettle();

      final rise =
          tester.getTopLeft(find.byKey(const Key('recentRow_moonrise'))).dy;
      final full =
          tester.getTopLeft(find.byKey(const Key('recentRow_fullMoon'))).dy;
      expect(rise, lessThan(full));
      await unmount(tester);
    });

    testWidgets('Just Passed stays inside the Upcoming card', (tester) async {
      await pumpCard(tester, tweak: afterFullMoon);
      expect(find.byKey(const Key('upcomingCard')), findsOneWidget);
      expect(find.byKey(const Key('recentHeading')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('upcomingCard')),
          matching: find.byKey(const Key('recentHeading')),
        ),
        findsOneWidget,
      );
      await unmount(tester);
    });

    testWidgets('collapsed history divider fits at 2x text scale',
        (tester) async {
      await pumpCard(
        tester,
        textScale: 2,
        tweak: afterFullMoon,
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('recentHeading')), findsOneWidget);
      expect(find.byKey(const Key('recentEventsExpanded')), findsNothing);
      await unmount(tester);
    });

    testWidgets('an eclipse over 60 days away has no row', (tester) async {
      await pumpCard(tester, tweak: eclipseIn(const Duration(days: 90)));
      expect(eventRow('solarEclipse'), findsNothing);
      await unmount(tester);
    });

    testWidgets('an eclipse within 60 days has a normal row', (tester) async {
      await pumpCard(tester, tweak: eclipseIn(const Duration(days: 30)));
      expect(eventRow('solarEclipse'), findsOneWidget);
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
      expect(eventRow('lunarEclipse'), findsOneWidget);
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
      expect(eventRow('solarEclipse'), findsOneWidget);
      expect(inside('nextPhaseSection', 'Full Moon'), findsOneWidget);
      expect(inside('upcomingRow_solarEclipse', 'Full Moon'), findsNothing);
      await unmount(tester);
    });
  });
}
