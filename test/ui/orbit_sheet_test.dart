import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/orbit_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      home: Scaffold(
        body: SingleChildScrollView(
          child: OrbitDetails(
            now: DateTime.utc(2026, 12, 13),
            perigee: DateTime.utc(2026, 12, 24, 8),
            apogee: DateTime.utc(2027, 1, 7, 8),
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  testWidgets('shows the next perigee and apogee and the sections',
      (tester) async {
    await pump(tester);

    expect(find.textContaining('Next perigee:'), findsOneWidget);
    expect(find.textContaining('Next apogee:'), findsOneWidget);
    expect(find.text('HOW IT WORKS'), findsOneWidget);
    expect(find.text('QUICK FACTS'), findsOneWidget);
  });

  testWidgets('the Moon is drawn larger at perigee than at apogee',
      (tester) async {
    await pump(tester);

    final near = tester.getSize(find.byKey(const Key('perigeeDisc'))).width;
    final far = tester.getSize(find.byKey(const Key('apogeeDisc'))).width;
    expect(near, greaterThan(far));
    expect(far / near, inInclusiveRange(.85, .92));
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('lays out without overflow at ${scale}x text', (tester) async {
      await pump(tester, textScale: scale);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('opens as a bottom sheet', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showOrbitSheet(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byKey(const Key('orbitSheetTitle')), findsOneWidget);

    // Stop the clock's timers before the test ends.
    await tester.pumpWidget(const SizedBox());
  });
}
