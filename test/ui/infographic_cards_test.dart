import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/astronomy/eclipse_calculator.dart';
import 'package:moongazer/core/astronomy/moon_calculator.dart'
    show MoonPhaseLabel;
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/core/models/moon_state.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/info_cards.dart' show BottomControls;
import 'package:moongazer/ui/widgets/infographic_cards.dart';
import 'package:moongazer/ui/widgets/moon_phase_icon.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The infographic cards on their own, at a phone width, at several text
/// scales. State comes from the real providers at a fixed moment: full moon
/// 6 Jan 2023 23:08 UTC, apogee 8 Jan 2023 09:19 UTC.
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final clockNow = DateTime.utc(2023, 1, 6, 20);

  Future<MoonState> loadState(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      simulationClockProvider.overrideWith(
        (ref) => SimulationClockNotifier(now: () => clockNow),
      ),
      realTimeProvider.overrideWith((ref) => Stream<DateTime>.value(clockNow)),
    ]);
    final state = container.read(moonStateProvider);
    // Let the mock preferences and the eclipse search finish before disposal.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    container.dispose();
    return state;
  }

  Future<void> pumpCard(
    WidgetTester tester,
    Widget card, {
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(body: SingleChildScrollView(child: card)),
    ));
    await tester.pump();
  }

  group('orbit card legend', () {
    testWidgets('names Earth and the Moon, and only those', (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, PeriapsisCard(state: state));

      expect(find.text('Earth'), findsOneWidget);
      expect(find.text('Moon'), findsOneWidget);
      // Perigee and apogee are named once, in the rows below the diagram.
      expect(find.text('PERIGEE'), findsOneWidget);
      expect(find.text('APOGEE'), findsOneWidget);
    });
  });

  group('cycle progress', () {
    test('cycleFraction maps age onto 0..1 and holds to the ends', () {
      expect(cycleFraction(0), 0);
      expect(cycleFraction(29.530588861 / 2), closeTo(0.5, 1e-12));
      expect(cycleFraction(29.530588861), 1);
      expect(cycleFraction(-3), 0);
      expect(cycleFraction(40), 1);
    });

    testWidgets('the lunar progress card shows the age on the 29.5 day scale',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, LunarProgressCard(state: state));
      expect(find.byKey(const Key('cycleProgress')), findsOneWidget);
      expect(find.text('0 days'), findsOneWidget);
      expect(find.text('29.5 days'), findsOneWidget);
      expect(find.text('${state.ageInDays.toStringAsFixed(1)} days elapsed'),
          findsOneWidget);

      final stripRect = tester.getRect(find.byKey(const Key('cycleProgress')));
      final startRect = tester.getRect(find.byKey(const Key('cycleStartLabel')));
      final endRect = tester.getRect(find.byKey(const Key('cycleEndLabel')));
      expect(startRect.left, closeTo(stripRect.left, 0.1));
      expect(endRect.right, closeTo(stripRect.right, 0.1));

      // Five phase markers plus the moving Moon above the track.
      expect(find.byType(MoonPhaseIcon), findsNWidgets(6));
    });

    testWidgets('a screen reader gets one sentence for the strip',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, LunarProgressCard(state: state));

      expect(
        find.bySemanticsLabel(
            RegExp(r'^Moon is \d+\.\d days into the 29\.5-day cycle, .+$')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('lunar conditions card', () {
    testWidgets('draws illumination once, as the ring', (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shows each number once and leaves the phase to the Moon',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      final illumination = (state.illumination * 100).toStringAsFixed(1);
      expect(find.text('Moon at a glance'), findsOneWidget);
      expect(find.text(state.phase.label), findsNothing);
      expect(find.text('$illumination%'), findsOneWidget);
      expect(find.text('${state.ageInDays.toStringAsFixed(2)} days'),
          findsOneWidget);
    });
  });

  testWidgets('a vertical bar separates illumination from moon age',
      (tester) async {
    final state = await loadState(tester);
    await pumpCard(tester, MoonStatusCard(state: state));

    final bar = tester.getRect(find.byKey(const Key('readoutDivider')));
    expect(bar.height, greaterThan(bar.width));
    expect(bar.left,
        greaterThan(tester.getRect(find.text('ILLUMINATION')).right));
    expect(bar.right, lessThan(tester.getRect(find.text('MOON AGE')).left));
  });

  testWidgets('the bar sits halfway between the two readings', (tester) async {
    final state = await loadState(tester);
    // Small text, so that there is spare width on both sides to share.
    await pumpCard(tester, MoonStatusCard(state: state), textScale: .5);

    Rect of(String text) => tester.getRect(find.text(text));
    final illumination = (state.illumination * 100).toStringAsFixed(1);
    final left = math.max(
        of('ILLUMINATION').right, of('$illumination%').right);
    final right = math.min(of('MOON AGE').left,
        of('${state.ageInDays.toStringAsFixed(2)} days').left);
    final bar = tester.getCenter(find.byKey(const Key('readoutDivider'))).dx;

    expect(bar - left, closeTo(right - bar, 1));
  });

  testWidgets('the whole orbit card opens its details', (tester) async {
    final state = await loadState(tester);
    var opened = 0;
    await pumpCard(
        tester, PeriapsisCard(state: state, onViewDetails: () => opened++),
        textScale: 2.0);
    expect(tester.takeException(), isNull);
    expect(find.text('View details'), findsOneWidget);

    // The title and the diagram both lead to the same place.
    await tester.tap(find.text('Orbital range'), warnIfMissed: false);
    await tester.tap(find.text('Earth'), warnIfMissed: false);

    expect(opened, 2);
  });

  testWidgets('tapping an eclipse row selects that eclipse', (tester) async {
    // loadState returns before the eclipse search finishes, and a row with no
    // eclipse yet is not tappable, so fill them in.
    final loaded = await loadState(tester);
    final state = loaded.copyWith(
      nextSolarEclipse:
          EclipseCalculator.nextSolarEclipse(loaded.displayTime),
      nextLunarEclipse:
          EclipseCalculator.nextLunarEclipse(loaded.displayTime),
    );
    final picked = <bool>[];
    // At 2x text, to cover the chevron taking width from the row.
    await pumpCard(tester,
        EclipseCard(state: state, onSelect: (e) => picked.add(e.isSolar)),
        textScale: 2.0);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('eclipseRow_solar')));
    await tester.tap(find.byKey(const Key('eclipseRow_lunar')));

    expect(picked, [true, false]);
  });

  group('screen reader labels', () {
    testWidgets('the illumination ring says the phase and the percentage',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(
        find.bySemanticsLabel(RegExp(r'^Moon .+, \d+\.\d percent illuminated$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the orbit diagram says the distance and where it is heading',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, PeriapsisCard(state: state));

      expect(
        find.bySemanticsLabel(
            RegExp(r'\d{3},\d{3} km away, heading towards (apogee|perigee)$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('each eclipse is one item, and the pictures are not announced',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, EclipseCard(state: state));

      expect(find.bySemanticsLabel(RegExp(r'^Solar eclipse')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Lunar eclipse')), findsOneWidget);
      handle.dispose();
    });
  });

  group('larger system text', () {
    // 1.5 is a common "Large" setting; 2.0 is close to the maximum.
    const scales = [1.0, 1.5, 2.0];

    for (final scale in scales) {
      testWidgets('cards lay out without overflow at ${scale}x text',
          (tester) async {
        final state = await loadState(tester);
        await pumpCard(
          tester,
          Column(children: [
            MoonStatusCard(state: state),
            LunarEventsCard(state: state),
            PeriapsisCard(state: state),
            EclipseCard(state: state),
          ]),
          textScale: scale,
        );

        // A RenderFlex overflow is reported as a framework exception.
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('moon and sun distances stay whole at 2x text',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state), textScale: 2.0);

      expect(tester.takeException(), isNull);
      expect(find.textContaining(' km'), findsNWidgets(2));
      expect(find.textContaining('…'), findsNothing);
    });

    for (final scale in scales) {
      testWidgets('bottom controls stay one height at ${scale}x text',
          (tester) async {
        await pumpCard(
          tester,
          BottomControls(
            isFast: false,
            isPinned: false,
            isPlaying: true,
            soundOn: false,
            onToggleSkip: () {},
            onTogglePlayback: () {},
            onPickDate: () {},
            onToggleSound: () {},
          ),
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        final buttons = find.descendant(
          of: find.byType(BottomControls),
          matching: find.byType(GestureDetector),
        );
        expect(buttons, findsNWidgets(4));
        final heights = [
          for (final b in buttons.evaluate())
            tester.getSize(find.byWidget(b.widget)).height,
        ];
        expect(heights.every((h) => h >= 52), isTrue);
        expect(heights.toSet().length, 1, reason: 'all four match: $heights');
      });
    }
  });
}
)),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('lunar conditions card', () {
    testWidgets('draws illumination once, as the ring', (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shows each number once and leaves the phase to the Moon',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      final illumination = (state.illumination * 100).toStringAsFixed(1);
      expect(find.text('Moon at a glance'), findsOneWidget);
      expect(find.text(state.phase.label), findsNothing);
      expect(find.text('$illumination%'), findsOneWidget);
      expect(find.text('${state.ageInDays.toStringAsFixed(2)} days'),
          findsOneWidget);
    });
  });

  testWidgets('a vertical bar separates illumination from moon age',
      (tester) async {
    final state = await loadState(tester);
    await pumpCard(tester, MoonStatusCard(state: state));

    final bar = tester.getRect(find.byKey(const Key('readoutDivider')));
    expect(bar.height, greaterThan(bar.width));
    expect(bar.left,
        greaterThan(tester.getRect(find.text('ILLUMINATION')).right));
    expect(bar.right, lessThan(tester.getRect(find.text('MOON AGE')).left));
  });

  testWidgets('the bar sits halfway between the two readings', (tester) async {
    final state = await loadState(tester);
    // Small text, so that there is spare width on both sides to share.
    await pumpCard(tester, MoonStatusCard(state: state), textScale: .5);

    Rect of(String text) => tester.getRect(find.text(text));
    final illumination = (state.illumination * 100).toStringAsFixed(1);
    final left = math.max(
        of('ILLUMINATION').right, of('$illumination%').right);
    final right = math.min(of('MOON AGE').left,
        of('${state.ageInDays.toStringAsFixed(2)} days').left);
    final bar = tester.getCenter(find.byKey(const Key('readoutDivider'))).dx;

    expect(bar - left, closeTo(right - bar, 1));
  });

  testWidgets('the whole orbit card opens its details', (tester) async {
    final state = await loadState(tester);
    var opened = 0;
    await pumpCard(
        tester, PeriapsisCard(state: state, onViewDetails: () => opened++),
        textScale: 2.0);
    expect(tester.takeException(), isNull);
    expect(find.text('View details'), findsOneWidget);

    // The title and the diagram both lead to the same place.
    await tester.tap(find.text('Orbital range'), warnIfMissed: false);
    await tester.tap(find.text('Earth'), warnIfMissed: false);

    expect(opened, 2);
  });

  testWidgets('tapping an eclipse row selects that eclipse', (tester) async {
    // loadState returns before the eclipse search finishes, and a row with no
    // eclipse yet is not tappable, so fill them in.
    final loaded = await loadState(tester);
    final state = loaded.copyWith(
      nextSolarEclipse:
          EclipseCalculator.nextSolarEclipse(loaded.displayTime),
      nextLunarEclipse:
          EclipseCalculator.nextLunarEclipse(loaded.displayTime),
    );
    final picked = <bool>[];
    // At 2x text, to cover the chevron taking width from the row.
    await pumpCard(tester,
        EclipseCard(state: state, onSelect: (e) => picked.add(e.isSolar)),
        textScale: 2.0);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('eclipseRow_solar')));
    await tester.tap(find.byKey(const Key('eclipseRow_lunar')));

    expect(picked, [true, false]);
  });

  group('screen reader labels', () {
    testWidgets('the illumination ring says the phase and the percentage',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(
        find.bySemanticsLabel(RegExp(r'^Moon .+, \d+\.\d percent illuminated$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the orbit diagram says the distance and where it is heading',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, PeriapsisCard(state: state));

      expect(
        find.bySemanticsLabel(
            RegExp(r'\d{3},\d{3} km away, heading towards (apogee|perigee)$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('each eclipse is one item, and the pictures are not announced',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, EclipseCard(state: state));

      expect(find.bySemanticsLabel(RegExp(r'^Solar eclipse')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Lunar eclipse')), findsOneWidget);
      handle.dispose();
    });
  });

  group('larger system text', () {
    // 1.5 is a common "Large" setting; 2.0 is close to the maximum.
    const scales = [1.0, 1.5, 2.0];

    for (final scale in scales) {
      testWidgets('cards lay out without overflow at ${scale}x text',
          (tester) async {
        final state = await loadState(tester);
        await pumpCard(
          tester,
          Column(children: [
            MoonStatusCard(state: state),
            LunarEventsCard(state: state),
            PeriapsisCard(state: state),
            EclipseCard(state: state),
          ]),
          textScale: scale,
        );

        // A RenderFlex overflow is reported as a framework exception.
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('moon and sun distances stay whole at 2x text',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state), textScale: 2.0);

      expect(tester.takeException(), isNull);
      expect(find.textContaining(' km'), findsNWidgets(2));
      expect(find.textContaining('…'), findsNothing);
    });

    for (final scale in scales) {
      testWidgets('bottom controls stay one height at ${scale}x text',
          (tester) async {
        await pumpCard(
          tester,
          BottomControls(
            isFast: false,
            isPinned: false,
            isPlaying: true,
            soundOn: false,
            onToggleSkip: () {},
            onTogglePlayback: () {},
            onPickDate: () {},
            onToggleSound: () {},
          ),
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        final buttons = find.descendant(
          of: find.byType(BottomControls),
          matching: find.byType(GestureDetector),
        );
        expect(buttons, findsNWidgets(4));
        final heights = [
          for (final b in buttons.evaluate())
            tester.getSize(find.byWidget(b.widget)).height,
        ];
        expect(heights.every((h) => h >= 52), isTrue);
        expect(heights.toSet().length, 1, reason: 'all four match: $heights');
      });
    }
  });
}
)),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('lunar conditions card', () {
    testWidgets('draws illumination once, as the ring', (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shows each number once and leaves the phase to the Moon',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      final illumination = (state.illumination * 100).toStringAsFixed(1);
      expect(find.text('Moon at a glance'), findsOneWidget);
      expect(find.text(state.phase.label), findsNothing);
      expect(find.text('$illumination%'), findsOneWidget);
      expect(find.text('${state.ageInDays.toStringAsFixed(2)} days'),
          findsOneWidget);
    });
  });

  testWidgets('a vertical bar separates illumination from moon age',
      (tester) async {
    final state = await loadState(tester);
    await pumpCard(tester, MoonStatusCard(state: state));

    final bar = tester.getRect(find.byKey(const Key('readoutDivider')));
    expect(bar.height, greaterThan(bar.width));
    expect(bar.left,
        greaterThan(tester.getRect(find.text('ILLUMINATION')).right));
    expect(bar.right, lessThan(tester.getRect(find.text('MOON AGE')).left));
  });

  testWidgets('the bar sits halfway between the two readings', (tester) async {
    final state = await loadState(tester);
    // Small text, so that there is spare width on both sides to share.
    await pumpCard(tester, MoonStatusCard(state: state), textScale: .5);

    Rect of(String text) => tester.getRect(find.text(text));
    final illumination = (state.illumination * 100).toStringAsFixed(1);
    final left = math.max(
        of('ILLUMINATION').right, of('$illumination%').right);
    final right = math.min(of('MOON AGE').left,
        of('${state.ageInDays.toStringAsFixed(2)} days').left);
    final bar = tester.getCenter(find.byKey(const Key('readoutDivider'))).dx;

    expect(bar - left, closeTo(right - bar, 1));
  });

  testWidgets('the whole orbit card opens its details', (tester) async {
    final state = await loadState(tester);
    var opened = 0;
    await pumpCard(
        tester, PeriapsisCard(state: state, onViewDetails: () => opened++),
        textScale: 2.0);
    expect(tester.takeException(), isNull);
    expect(find.text('View details'), findsOneWidget);

    // The title and the diagram both lead to the same place.
    await tester.tap(find.text('Orbital range'), warnIfMissed: false);
    await tester.tap(find.text('Earth'), warnIfMissed: false);

    expect(opened, 2);
  });

  testWidgets('tapping an eclipse row selects that eclipse', (tester) async {
    // loadState returns before the eclipse search finishes, and a row with no
    // eclipse yet is not tappable, so fill them in.
    final loaded = await loadState(tester);
    final state = loaded.copyWith(
      nextSolarEclipse:
          EclipseCalculator.nextSolarEclipse(loaded.displayTime),
      nextLunarEclipse:
          EclipseCalculator.nextLunarEclipse(loaded.displayTime),
    );
    final picked = <bool>[];
    // At 2x text, to cover the chevron taking width from the row.
    await pumpCard(tester,
        EclipseCard(state: state, onSelect: (e) => picked.add(e.isSolar)),
        textScale: 2.0);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('eclipseRow_solar')));
    await tester.tap(find.byKey(const Key('eclipseRow_lunar')));

    expect(picked, [true, false]);
  });

  group('screen reader labels', () {
    testWidgets('the illumination ring says the phase and the percentage',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(
        find.bySemanticsLabel(RegExp(r'^Moon .+, \d+\.\d percent illuminated$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the orbit diagram says the distance and where it is heading',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, PeriapsisCard(state: state));

      expect(
        find.bySemanticsLabel(
            RegExp(r'\d{3},\d{3} km away, heading towards (apogee|perigee)$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('each eclipse is one item, and the pictures are not announced',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, EclipseCard(state: state));

      expect(find.bySemanticsLabel(RegExp(r'^Solar eclipse')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Lunar eclipse')), findsOneWidget);
      handle.dispose();
    });
  });

  group('larger system text', () {
    // 1.5 is a common "Large" setting; 2.0 is close to the maximum.
    const scales = [1.0, 1.5, 2.0];

    for (final scale in scales) {
      testWidgets('cards lay out without overflow at ${scale}x text',
          (tester) async {
        final state = await loadState(tester);
        await pumpCard(
          tester,
          Column(children: [
            MoonStatusCard(state: state),
            LunarEventsCard(state: state),
            PeriapsisCard(state: state),
            EclipseCard(state: state),
          ]),
          textScale: scale,
        );

        // A RenderFlex overflow is reported as a framework exception.
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('moon and sun distances stay whole at 2x text',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state), textScale: 2.0);

      expect(tester.takeException(), isNull);
      expect(find.textContaining(' km'), findsNWidgets(2));
      expect(find.textContaining('…'), findsNothing);
    });

    for (final scale in scales) {
      testWidgets('bottom controls stay one height at ${scale}x text',
          (tester) async {
        await pumpCard(
          tester,
          BottomControls(
            isFast: false,
            isPinned: false,
            isPlaying: true,
            soundOn: false,
            onToggleSkip: () {},
            onTogglePlayback: () {},
            onPickDate: () {},
            onToggleSound: () {},
          ),
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        final buttons = find.descendant(
          of: find.byType(BottomControls),
          matching: find.byType(GestureDetector),
        );
        expect(buttons, findsNWidgets(4));
        final heights = [
          for (final b in buttons.evaluate())
            tester.getSize(find.byWidget(b.widget)).height,
        ];
        expect(heights.every((h) => h >= 52), isTrue);
        expect(heights.toSet().length, 1, reason: 'all four match: $heights');
      });
    }
  });
}
)),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('lunar conditions card', () {
    testWidgets('draws illumination once, as the ring', (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shows each number once and leaves the phase to the Moon',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      final illumination = (state.illumination * 100).toStringAsFixed(1);
      expect(find.text('Moon at a glance'), findsOneWidget);
      expect(find.text(state.phase.label), findsNothing);
      expect(find.text('$illumination%'), findsOneWidget);
      expect(find.text('${state.ageInDays.toStringAsFixed(2)} days'),
          findsOneWidget);
    });
  });

  testWidgets('a vertical bar separates illumination from moon age',
      (tester) async {
    final state = await loadState(tester);
    await pumpCard(tester, MoonStatusCard(state: state));

    final bar = tester.getRect(find.byKey(const Key('readoutDivider')));
    expect(bar.height, greaterThan(bar.width));
    expect(bar.left,
        greaterThan(tester.getRect(find.text('ILLUMINATION')).right));
    expect(bar.right, lessThan(tester.getRect(find.text('MOON AGE')).left));
  });

  testWidgets('the bar sits halfway between the two readings', (tester) async {
    final state = await loadState(tester);
    // Small text, so that there is spare width on both sides to share.
    await pumpCard(tester, MoonStatusCard(state: state), textScale: .5);

    Rect of(String text) => tester.getRect(find.text(text));
    final illumination = (state.illumination * 100).toStringAsFixed(1);
    final left = math.max(
        of('ILLUMINATION').right, of('$illumination%').right);
    final right = math.min(of('MOON AGE').left,
        of('${state.ageInDays.toStringAsFixed(2)} days').left);
    final bar = tester.getCenter(find.byKey(const Key('readoutDivider'))).dx;

    expect(bar - left, closeTo(right - bar, 1));
  });

  testWidgets('the whole orbit card opens its details', (tester) async {
    final state = await loadState(tester);
    var opened = 0;
    await pumpCard(
        tester, PeriapsisCard(state: state, onViewDetails: () => opened++),
        textScale: 2.0);
    expect(tester.takeException(), isNull);
    expect(find.text('View details'), findsOneWidget);

    // The title and the diagram both lead to the same place.
    await tester.tap(find.text('Orbital range'), warnIfMissed: false);
    await tester.tap(find.text('Earth'), warnIfMissed: false);

    expect(opened, 2);
  });

  testWidgets('tapping an eclipse row selects that eclipse', (tester) async {
    // loadState returns before the eclipse search finishes, and a row with no
    // eclipse yet is not tappable, so fill them in.
    final loaded = await loadState(tester);
    final state = loaded.copyWith(
      nextSolarEclipse:
          EclipseCalculator.nextSolarEclipse(loaded.displayTime),
      nextLunarEclipse:
          EclipseCalculator.nextLunarEclipse(loaded.displayTime),
    );
    final picked = <bool>[];
    // At 2x text, to cover the chevron taking width from the row.
    await pumpCard(tester,
        EclipseCard(state: state, onSelect: (e) => picked.add(e.isSolar)),
        textScale: 2.0);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('eclipseRow_solar')));
    await tester.tap(find.byKey(const Key('eclipseRow_lunar')));

    expect(picked, [true, false]);
  });

  group('screen reader labels', () {
    testWidgets('the illumination ring says the phase and the percentage',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(
        find.bySemanticsLabel(RegExp(r'^Moon .+, \d+\.\d percent illuminated$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the orbit diagram says the distance and where it is heading',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, PeriapsisCard(state: state));

      expect(
        find.bySemanticsLabel(
            RegExp(r'\d{3},\d{3} km away, heading towards (apogee|perigee)$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('each eclipse is one item, and the pictures are not announced',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, EclipseCard(state: state));

      expect(find.bySemanticsLabel(RegExp(r'^Solar eclipse')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Lunar eclipse')), findsOneWidget);
      handle.dispose();
    });
  });

  group('larger system text', () {
    // 1.5 is a common "Large" setting; 2.0 is close to the maximum.
    const scales = [1.0, 1.5, 2.0];

    for (final scale in scales) {
      testWidgets('cards lay out without overflow at ${scale}x text',
          (tester) async {
        final state = await loadState(tester);
        await pumpCard(
          tester,
          Column(children: [
            MoonStatusCard(state: state),
            LunarEventsCard(state: state),
            PeriapsisCard(state: state),
            EclipseCard(state: state),
          ]),
          textScale: scale,
        );

        // A RenderFlex overflow is reported as a framework exception.
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('moon and sun distances stay whole at 2x text',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state), textScale: 2.0);

      expect(tester.takeException(), isNull);
      expect(find.textContaining(' km'), findsNWidgets(2));
      expect(find.textContaining('…'), findsNothing);
    });

    for (final scale in scales) {
      testWidgets('bottom controls stay one height at ${scale}x text',
          (tester) async {
        await pumpCard(
          tester,
          BottomControls(
            isFast: false,
            isPinned: false,
            isPlaying: true,
            soundOn: false,
            onToggleSkip: () {},
            onTogglePlayback: () {},
            onPickDate: () {},
            onToggleSound: () {},
          ),
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        final buttons = find.descendant(
          of: find.byType(BottomControls),
          matching: find.byType(GestureDetector),
        );
        expect(buttons, findsNWidgets(4));
        final heights = [
          for (final b in buttons.evaluate())
            tester.getSize(find.byWidget(b.widget)).height,
        ];
        expect(heights.every((h) => h >= 52), isTrue);
        expect(heights.toSet().length, 1, reason: 'all four match: $heights');
      });
    }
  });
}
)),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('lunar conditions card', () {
    testWidgets('draws illumination once, as the ring', (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shows each number once and leaves the phase to the Moon',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      final illumination = (state.illumination * 100).toStringAsFixed(1);
      expect(find.text('Moon at a glance'), findsOneWidget);
      expect(find.text(state.phase.label), findsNothing);
      expect(find.text('$illumination%'), findsOneWidget);
      expect(find.text('${state.ageInDays.toStringAsFixed(2)} days'),
          findsOneWidget);
    });
  });

  testWidgets('a vertical bar separates illumination from moon age',
      (tester) async {
    final state = await loadState(tester);
    await pumpCard(tester, MoonStatusCard(state: state));

    final bar = tester.getRect(find.byKey(const Key('readoutDivider')));
    expect(bar.height, greaterThan(bar.width));
    expect(bar.left,
        greaterThan(tester.getRect(find.text('ILLUMINATION')).right));
    expect(bar.right, lessThan(tester.getRect(find.text('MOON AGE')).left));
  });

  testWidgets('the bar sits halfway between the two readings', (tester) async {
    final state = await loadState(tester);
    // Small text, so that there is spare width on both sides to share.
    await pumpCard(tester, MoonStatusCard(state: state), textScale: .5);

    Rect of(String text) => tester.getRect(find.text(text));
    final illumination = (state.illumination * 100).toStringAsFixed(1);
    final left = math.max(
        of('ILLUMINATION').right, of('$illumination%').right);
    final right = math.min(of('MOON AGE').left,
        of('${state.ageInDays.toStringAsFixed(2)} days').left);
    final bar = tester.getCenter(find.byKey(const Key('readoutDivider'))).dx;

    expect(bar - left, closeTo(right - bar, 1));
  });

  testWidgets('the whole orbit card opens its details', (tester) async {
    final state = await loadState(tester);
    var opened = 0;
    await pumpCard(
        tester, PeriapsisCard(state: state, onViewDetails: () => opened++),
        textScale: 2.0);
    expect(tester.takeException(), isNull);
    expect(find.text('View details'), findsOneWidget);

    // The title and the diagram both lead to the same place.
    await tester.tap(find.text('Orbital range'), warnIfMissed: false);
    await tester.tap(find.text('Earth'), warnIfMissed: false);

    expect(opened, 2);
  });

  testWidgets('tapping an eclipse row selects that eclipse', (tester) async {
    // loadState returns before the eclipse search finishes, and a row with no
    // eclipse yet is not tappable, so fill them in.
    final loaded = await loadState(tester);
    final state = loaded.copyWith(
      nextSolarEclipse:
          EclipseCalculator.nextSolarEclipse(loaded.displayTime),
      nextLunarEclipse:
          EclipseCalculator.nextLunarEclipse(loaded.displayTime),
    );
    final picked = <bool>[];
    // At 2x text, to cover the chevron taking width from the row.
    await pumpCard(tester,
        EclipseCard(state: state, onSelect: (e) => picked.add(e.isSolar)),
        textScale: 2.0);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('eclipseRow_solar')));
    await tester.tap(find.byKey(const Key('eclipseRow_lunar')));

    expect(picked, [true, false]);
  });

  group('screen reader labels', () {
    testWidgets('the illumination ring says the phase and the percentage',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(
        find.bySemanticsLabel(RegExp(r'^Moon .+, \d+\.\d percent illuminated$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the orbit diagram says the distance and where it is heading',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, PeriapsisCard(state: state));

      expect(
        find.bySemanticsLabel(
            RegExp(r'\d{3},\d{3} km away, heading towards (apogee|perigee)$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('each eclipse is one item, and the pictures are not announced',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, EclipseCard(state: state));

      expect(find.bySemanticsLabel(RegExp(r'^Solar eclipse')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Lunar eclipse')), findsOneWidget);
      handle.dispose();
    });
  });

  group('larger system text', () {
    // 1.5 is a common "Large" setting; 2.0 is close to the maximum.
    const scales = [1.0, 1.5, 2.0];

    for (final scale in scales) {
      testWidgets('cards lay out without overflow at ${scale}x text',
          (tester) async {
        final state = await loadState(tester);
        await pumpCard(
          tester,
          Column(children: [
            MoonStatusCard(state: state),
            LunarEventsCard(state: state),
            PeriapsisCard(state: state),
            EclipseCard(state: state),
          ]),
          textScale: scale,
        );

        // A RenderFlex overflow is reported as a framework exception.
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('moon and sun distances stay whole at 2x text',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state), textScale: 2.0);

      expect(tester.takeException(), isNull);
      expect(find.textContaining(' km'), findsNWidgets(2));
      expect(find.textContaining('…'), findsNothing);
    });

    for (final scale in scales) {
      testWidgets('bottom controls stay one height at ${scale}x text',
          (tester) async {
        await pumpCard(
          tester,
          BottomControls(
            isFast: false,
            isPinned: false,
            isPlaying: true,
            soundOn: false,
            onToggleSkip: () {},
            onTogglePlayback: () {},
            onPickDate: () {},
            onToggleSound: () {},
          ),
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        final buttons = find.descendant(
          of: find.byType(BottomControls),
          matching: find.byType(GestureDetector),
        );
        expect(buttons, findsNWidgets(4));
        final heights = [
          for (final b in buttons.evaluate())
            tester.getSize(find.byWidget(b.widget)).height,
        ];
        expect(heights.every((h) => h >= 52), isTrue);
        expect(heights.toSet().length, 1, reason: 'all four match: $heights');
      });
    }
  });
}
)),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('lunar conditions card', () {
    testWidgets('draws illumination once, as the ring', (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shows each number once and leaves the phase to the Moon',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      final illumination = (state.illumination * 100).toStringAsFixed(1);
      expect(find.text('Moon at a glance'), findsOneWidget);
      expect(find.text(state.phase.label), findsNothing);
      expect(find.text('$illumination%'), findsOneWidget);
      expect(find.text('${state.ageInDays.toStringAsFixed(2)} days'),
          findsOneWidget);
    });
  });

  testWidgets('a vertical bar separates illumination from moon age',
      (tester) async {
    final state = await loadState(tester);
    await pumpCard(tester, MoonStatusCard(state: state));

    final bar = tester.getRect(find.byKey(const Key('readoutDivider')));
    expect(bar.height, greaterThan(bar.width));
    expect(bar.left,
        greaterThan(tester.getRect(find.text('ILLUMINATION')).right));
    expect(bar.right, lessThan(tester.getRect(find.text('MOON AGE')).left));
  });

  testWidgets('the bar sits halfway between the two readings', (tester) async {
    final state = await loadState(tester);
    // Small text, so that there is spare width on both sides to share.
    await pumpCard(tester, MoonStatusCard(state: state), textScale: .5);

    Rect of(String text) => tester.getRect(find.text(text));
    final illumination = (state.illumination * 100).toStringAsFixed(1);
    final left = math.max(
        of('ILLUMINATION').right, of('$illumination%').right);
    final right = math.min(of('MOON AGE').left,
        of('${state.ageInDays.toStringAsFixed(2)} days').left);
    final bar = tester.getCenter(find.byKey(const Key('readoutDivider'))).dx;

    expect(bar - left, closeTo(right - bar, 1));
  });

  testWidgets('the whole orbit card opens its details', (tester) async {
    final state = await loadState(tester);
    var opened = 0;
    await pumpCard(
        tester, PeriapsisCard(state: state, onViewDetails: () => opened++),
        textScale: 2.0);
    expect(tester.takeException(), isNull);
    expect(find.text('View details'), findsOneWidget);

    // The title and the diagram both lead to the same place.
    await tester.tap(find.text('Orbital range'), warnIfMissed: false);
    await tester.tap(find.text('Earth'), warnIfMissed: false);

    expect(opened, 2);
  });

  testWidgets('tapping an eclipse row selects that eclipse', (tester) async {
    // loadState returns before the eclipse search finishes, and a row with no
    // eclipse yet is not tappable, so fill them in.
    final loaded = await loadState(tester);
    final state = loaded.copyWith(
      nextSolarEclipse:
          EclipseCalculator.nextSolarEclipse(loaded.displayTime),
      nextLunarEclipse:
          EclipseCalculator.nextLunarEclipse(loaded.displayTime),
    );
    final picked = <bool>[];
    // At 2x text, to cover the chevron taking width from the row.
    await pumpCard(tester,
        EclipseCard(state: state, onSelect: (e) => picked.add(e.isSolar)),
        textScale: 2.0);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('eclipseRow_solar')));
    await tester.tap(find.byKey(const Key('eclipseRow_lunar')));

    expect(picked, [true, false]);
  });

  group('screen reader labels', () {
    testWidgets('the illumination ring says the phase and the percentage',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(
        find.bySemanticsLabel(RegExp(r'^Moon .+, \d+\.\d percent illuminated$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the orbit diagram says the distance and where it is heading',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, PeriapsisCard(state: state));

      expect(
        find.bySemanticsLabel(
            RegExp(r'\d{3},\d{3} km away, heading towards (apogee|perigee)$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('each eclipse is one item, and the pictures are not announced',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, EclipseCard(state: state));

      expect(find.bySemanticsLabel(RegExp(r'^Solar eclipse')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Lunar eclipse')), findsOneWidget);
      handle.dispose();
    });
  });

  group('larger system text', () {
    // 1.5 is a common "Large" setting; 2.0 is close to the maximum.
    const scales = [1.0, 1.5, 2.0];

    for (final scale in scales) {
      testWidgets('cards lay out without overflow at ${scale}x text',
          (tester) async {
        final state = await loadState(tester);
        await pumpCard(
          tester,
          Column(children: [
            MoonStatusCard(state: state),
            LunarEventsCard(state: state),
            PeriapsisCard(state: state),
            EclipseCard(state: state),
          ]),
          textScale: scale,
        );

        // A RenderFlex overflow is reported as a framework exception.
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('moon and sun distances stay whole at 2x text',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state), textScale: 2.0);

      expect(tester.takeException(), isNull);
      expect(find.textContaining(' km'), findsNWidgets(2));
      expect(find.textContaining('…'), findsNothing);
    });

    for (final scale in scales) {
      testWidgets('bottom controls stay one height at ${scale}x text',
          (tester) async {
        await pumpCard(
          tester,
          BottomControls(
            isFast: false,
            isPinned: false,
            isPlaying: true,
            soundOn: false,
            onToggleSkip: () {},
            onTogglePlayback: () {},
            onPickDate: () {},
            onToggleSound: () {},
          ),
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        final buttons = find.descendant(
          of: find.byType(BottomControls),
          matching: find.byType(GestureDetector),
        );
        expect(buttons, findsNWidgets(4));
        final heights = [
          for (final b in buttons.evaluate())
            tester.getSize(find.byWidget(b.widget)).height,
        ];
        expect(heights.every((h) => h >= 52), isTrue);
        expect(heights.toSet().length, 1, reason: 'all four match: $heights');
      });
    }
  });
}
)),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('lunar conditions card', () {
    testWidgets('draws illumination once, as the ring', (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shows each number once and leaves the phase to the Moon',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      final illumination = (state.illumination * 100).toStringAsFixed(1);
      expect(find.text('Moon at a glance'), findsOneWidget);
      expect(find.text(state.phase.label), findsNothing);
      expect(find.text('$illumination%'), findsOneWidget);
      expect(find.text('${state.ageInDays.toStringAsFixed(2)} days'),
          findsOneWidget);
    });
  });

  testWidgets('a vertical bar separates illumination from moon age',
      (tester) async {
    final state = await loadState(tester);
    await pumpCard(tester, MoonStatusCard(state: state));

    final bar = tester.getRect(find.byKey(const Key('readoutDivider')));
    expect(bar.height, greaterThan(bar.width));
    expect(bar.left,
        greaterThan(tester.getRect(find.text('ILLUMINATION')).right));
    expect(bar.right, lessThan(tester.getRect(find.text('MOON AGE')).left));
  });

  testWidgets('the bar sits halfway between the two readings', (tester) async {
    final state = await loadState(tester);
    // Small text, so that there is spare width on both sides to share.
    await pumpCard(tester, MoonStatusCard(state: state), textScale: .5);

    Rect of(String text) => tester.getRect(find.text(text));
    final illumination = (state.illumination * 100).toStringAsFixed(1);
    final left = math.max(
        of('ILLUMINATION').right, of('$illumination%').right);
    final right = math.min(of('MOON AGE').left,
        of('${state.ageInDays.toStringAsFixed(2)} days').left);
    final bar = tester.getCenter(find.byKey(const Key('readoutDivider'))).dx;

    expect(bar - left, closeTo(right - bar, 1));
  });

  testWidgets('the whole orbit card opens its details', (tester) async {
    final state = await loadState(tester);
    var opened = 0;
    await pumpCard(
        tester, PeriapsisCard(state: state, onViewDetails: () => opened++),
        textScale: 2.0);
    expect(tester.takeException(), isNull);
    expect(find.text('View details'), findsOneWidget);

    // The title and the diagram both lead to the same place.
    await tester.tap(find.text('Orbital range'), warnIfMissed: false);
    await tester.tap(find.text('Earth'), warnIfMissed: false);

    expect(opened, 2);
  });

  testWidgets('tapping an eclipse row selects that eclipse', (tester) async {
    // loadState returns before the eclipse search finishes, and a row with no
    // eclipse yet is not tappable, so fill them in.
    final loaded = await loadState(tester);
    final state = loaded.copyWith(
      nextSolarEclipse:
          EclipseCalculator.nextSolarEclipse(loaded.displayTime),
      nextLunarEclipse:
          EclipseCalculator.nextLunarEclipse(loaded.displayTime),
    );
    final picked = <bool>[];
    // At 2x text, to cover the chevron taking width from the row.
    await pumpCard(tester,
        EclipseCard(state: state, onSelect: (e) => picked.add(e.isSolar)),
        textScale: 2.0);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('eclipseRow_solar')));
    await tester.tap(find.byKey(const Key('eclipseRow_lunar')));

    expect(picked, [true, false]);
  });

  group('screen reader labels', () {
    testWidgets('the illumination ring says the phase and the percentage',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(
        find.bySemanticsLabel(RegExp(r'^Moon .+, \d+\.\d percent illuminated$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the orbit diagram says the distance and where it is heading',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, PeriapsisCard(state: state));

      expect(
        find.bySemanticsLabel(
            RegExp(r'\d{3},\d{3} km away, heading towards (apogee|perigee)$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('each eclipse is one item, and the pictures are not announced',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, EclipseCard(state: state));

      expect(find.bySemanticsLabel(RegExp(r'^Solar eclipse')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Lunar eclipse')), findsOneWidget);
      handle.dispose();
    });
  });

  group('larger system text', () {
    // 1.5 is a common "Large" setting; 2.0 is close to the maximum.
    const scales = [1.0, 1.5, 2.0];

    for (final scale in scales) {
      testWidgets('cards lay out without overflow at ${scale}x text',
          (tester) async {
        final state = await loadState(tester);
        await pumpCard(
          tester,
          Column(children: [
            MoonStatusCard(state: state),
            LunarEventsCard(state: state),
            PeriapsisCard(state: state),
            EclipseCard(state: state),
          ]),
          textScale: scale,
        );

        // A RenderFlex overflow is reported as a framework exception.
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('moon and sun distances stay whole at 2x text',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state), textScale: 2.0);

      expect(tester.takeException(), isNull);
      expect(find.textContaining(' km'), findsNWidgets(2));
      expect(find.textContaining('…'), findsNothing);
    });

    for (final scale in scales) {
      testWidgets('bottom controls stay one height at ${scale}x text',
          (tester) async {
        await pumpCard(
          tester,
          BottomControls(
            isFast: false,
            isPinned: false,
            isPlaying: true,
            soundOn: false,
            onToggleSkip: () {},
            onTogglePlayback: () {},
            onPickDate: () {},
            onToggleSound: () {},
          ),
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        final buttons = find.descendant(
          of: find.byType(BottomControls),
          matching: find.byType(GestureDetector),
        );
        expect(buttons, findsNWidgets(4));
        final heights = [
          for (final b in buttons.evaluate())
            tester.getSize(find.byWidget(b.widget)).height,
        ];
        expect(heights.every((h) => h >= 52), isTrue);
        expect(heights.toSet().length, 1, reason: 'all four match: $heights');
      });
    }
  });
}
)),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('lunar conditions card', () {
    testWidgets('draws illumination once, as the ring', (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shows each number once and leaves the phase to the Moon',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      final illumination = (state.illumination * 100).toStringAsFixed(1);
      expect(find.text('Moon at a glance'), findsOneWidget);
      expect(find.text(state.phase.label), findsNothing);
      expect(find.text('$illumination%'), findsOneWidget);
      expect(find.text('${state.ageInDays.toStringAsFixed(2)} days'),
          findsOneWidget);
    });
  });

  testWidgets('a vertical bar separates illumination from moon age',
      (tester) async {
    final state = await loadState(tester);
    await pumpCard(tester, MoonStatusCard(state: state));

    final bar = tester.getRect(find.byKey(const Key('readoutDivider')));
    expect(bar.height, greaterThan(bar.width));
    expect(bar.left,
        greaterThan(tester.getRect(find.text('ILLUMINATION')).right));
    expect(bar.right, lessThan(tester.getRect(find.text('MOON AGE')).left));
  });

  testWidgets('the bar sits halfway between the two readings', (tester) async {
    final state = await loadState(tester);
    // Small text, so that there is spare width on both sides to share.
    await pumpCard(tester, MoonStatusCard(state: state), textScale: .5);

    Rect of(String text) => tester.getRect(find.text(text));
    final illumination = (state.illumination * 100).toStringAsFixed(1);
    final left = math.max(
        of('ILLUMINATION').right, of('$illumination%').right);
    final right = math.min(of('MOON AGE').left,
        of('${state.ageInDays.toStringAsFixed(2)} days').left);
    final bar = tester.getCenter(find.byKey(const Key('readoutDivider'))).dx;

    expect(bar - left, closeTo(right - bar, 1));
  });

  testWidgets('the whole orbit card opens its details', (tester) async {
    final state = await loadState(tester);
    var opened = 0;
    await pumpCard(
        tester, PeriapsisCard(state: state, onViewDetails: () => opened++),
        textScale: 2.0);
    expect(tester.takeException(), isNull);
    expect(find.text('View details'), findsOneWidget);

    // The title and the diagram both lead to the same place.
    await tester.tap(find.text('Orbital range'), warnIfMissed: false);
    await tester.tap(find.text('Earth'), warnIfMissed: false);

    expect(opened, 2);
  });

  testWidgets('tapping an eclipse row selects that eclipse', (tester) async {
    // loadState returns before the eclipse search finishes, and a row with no
    // eclipse yet is not tappable, so fill them in.
    final loaded = await loadState(tester);
    final state = loaded.copyWith(
      nextSolarEclipse:
          EclipseCalculator.nextSolarEclipse(loaded.displayTime),
      nextLunarEclipse:
          EclipseCalculator.nextLunarEclipse(loaded.displayTime),
    );
    final picked = <bool>[];
    // At 2x text, to cover the chevron taking width from the row.
    await pumpCard(tester,
        EclipseCard(state: state, onSelect: (e) => picked.add(e.isSolar)),
        textScale: 2.0);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('eclipseRow_solar')));
    await tester.tap(find.byKey(const Key('eclipseRow_lunar')));

    expect(picked, [true, false]);
  });

  group('screen reader labels', () {
    testWidgets('the illumination ring says the phase and the percentage',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state));

      expect(
        find.bySemanticsLabel(RegExp(r'^Moon .+, \d+\.\d percent illuminated$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the orbit diagram says the distance and where it is heading',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, PeriapsisCard(state: state));

      expect(
        find.bySemanticsLabel(
            RegExp(r'\d{3},\d{3} km away, heading towards (apogee|perigee)$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('each eclipse is one item, and the pictures are not announced',
        (tester) async {
      final handle = tester.ensureSemantics();
      final state = await loadState(tester);
      await pumpCard(tester, EclipseCard(state: state));

      expect(find.bySemanticsLabel(RegExp(r'^Solar eclipse')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Lunar eclipse')), findsOneWidget);
      handle.dispose();
    });
  });

  group('larger system text', () {
    // 1.5 is a common "Large" setting; 2.0 is close to the maximum.
    const scales = [1.0, 1.5, 2.0];

    for (final scale in scales) {
      testWidgets('cards lay out without overflow at ${scale}x text',
          (tester) async {
        final state = await loadState(tester);
        await pumpCard(
          tester,
          Column(children: [
            MoonStatusCard(state: state),
            LunarEventsCard(state: state),
            PeriapsisCard(state: state),
            EclipseCard(state: state),
          ]),
          textScale: scale,
        );

        // A RenderFlex overflow is reported as a framework exception.
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('moon and sun distances stay whole at 2x text',
        (tester) async {
      final state = await loadState(tester);
      await pumpCard(tester, MoonStatusCard(state: state), textScale: 2.0);

      expect(tester.takeException(), isNull);
      expect(find.textContaining(' km'), findsNWidgets(2));
      expect(find.textContaining('…'), findsNothing);
    });

    for (final scale in scales) {
      testWidgets('bottom controls stay one height at ${scale}x text',
          (tester) async {
        await pumpCard(
          tester,
          BottomControls(
            isFast: false,
            isPinned: false,
            isPlaying: true,
            soundOn: false,
            onToggleSkip: () {},
            onTogglePlayback: () {},
            onPickDate: () {},
            onToggleSound: () {},
          ),
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        final buttons = find.descendant(
          of: find.byType(BottomControls),
          matching: find.byType(GestureDetector),
        );
        expect(buttons, findsNWidgets(4));
        final heights = [
          for (final b in buttons.evaluate())
            tester.getSize(find.byWidget(b.widget)).height,
        ];
        expect(heights.every((h) => h >= 52), isTrue);
        expect(heights.toSet().length, 1, reason: 'all four match: $heights');
      });
    }
  });
}
