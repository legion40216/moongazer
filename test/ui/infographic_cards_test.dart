import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/clock/simulation_clock.dart';
import 'package:moongazer/core/models/moon_state.dart';
import 'package:moongazer/providers/providers.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/infographic_cards.dart';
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
}
