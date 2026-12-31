import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/core/astronomy/moon_calculator.dart';
import 'package:moongazer/ui/screens/moon_viewer_screen.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/radiance_tuning.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> pump(WidgetTester tester, {double textScale = 1.0}) async {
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
      home: MoonViewerView(
        phase: MoonPhase.waxingCrescent,
        illumination: 0.169,
        elongation: 48.6,
        isNorthernHemisphere: true,
        displayTime: DateTime(2026, 12, 13, 17, 18),
      ),
    ));
    await tester.pump();
  }

  VoidCallback? resetAction(WidgetTester tester) => tester
      .widget<OutlinedButton>(find.byKey(const Key('reset-sky-view')))
      .onPressed;

  testWidgets('shows the phase, illumination and date', (tester) async {
    await pump(tester);

    expect(find.text(MoonPhase.waxingCrescent.label), findsOneWidget);
    expect(find.text('16.9% lit'), findsOneWidget);
    expect(find.textContaining('13 Dec 2026'), findsOneWidget);
  });

  testWidgets('long-pressing the title opens the glow tuner', (tester) async {
    addTearDown(() => radianceTuning.value = RadianceTuning.defaults);
    await pump(tester);
    expect(find.text('Glow tuner'), findsNothing);

    await tester.longPress(find.byKey(const Key('moon-viewer-title')));
    // Not pumpAndSettle: the star field animates forever.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Glow tuner'), findsOneWidget);
  });

  testWidgets('dragging turns the moon and Reset returns to the sky view',
      (tester) async {
    await pump(tester);
    expect(resetAction(tester), isNull, reason: 'already in the sky view');

    await tester.drag(
        find.byKey(const Key('moon-viewer-drag')), const Offset(60, 20));
    await tester.pump();
    expect(resetAction(tester), isNotNull);

    await tester.tap(find.byKey(const Key('reset-sky-view')));
    await tester.pump();
    expect(resetAction(tester), isNull);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('lays out without overflow at ${scale}x text', (tester) async {
      await pump(tester, textScale: scale);
      expect(tester.takeException(), isNull);
    });
  }
}
