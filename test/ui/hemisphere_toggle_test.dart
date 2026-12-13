import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/ui/widgets/hemisphere_toggle.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final north = find.byKey(const Key('hemisphere-toggle-north'));
  final south = find.byKey(const Key('hemisphere-toggle-south'));

  /// Hosts the toggle with real state so taps actually flip it.
  Future<List<bool>> pumpToggle(
    WidgetTester tester, {
    bool startNorthern = true,
    double textScale = 1.0,
  }) async {
    final calls = <bool>[];
    var isNorthern = startNorthern;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topRight,
              child: StatefulBuilder(
                builder: (context, setState) => HemisphereToggle(
                  isNorthern: isNorthern,
                  onChanged: (v) {
                    calls.add(v);
                    setState(() => isNorthern = v);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return calls;
  }

  testWidgets('shows both options with arrows', (tester) async {
    await pumpToggle(tester);
    expect(find.text('N'), findsOneWidget);
    expect(find.text('S'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
    expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
  });

  testWidgets('tapping the other side switches and reports it',
      (tester) async {
    final calls = await pumpToggle(tester);
    await tester.tap(south);
    await tester.pumpAndSettle();
    expect(calls, [false]);

    await tester.tap(north);
    await tester.pumpAndSettle();
    expect(calls, [false, true]);
  });

  testWidgets('tapping the already selected side does nothing',
      (tester) async {
    final calls = await pumpToggle(tester);
    await tester.tap(north);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
  });

  testWidgets('each segment has a tap area of at least 44 dp',
      (tester) async {
    await pumpToggle(tester);
    expect(tester.getSize(north).height, greaterThanOrEqualTo(44));
    expect(tester.getSize(south).height, greaterThanOrEqualTo(44));
    expect(tester.getSize(north).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(south).width, greaterThanOrEqualTo(44));
  });

  testWidgets('exposes both hemispheres to screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpToggle(tester);
    expect(find.bySemanticsLabel('Northern Hemisphere view'), findsOneWidget);
    expect(find.bySemanticsLabel('Southern Hemisphere view'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('does not overflow at 2x text scale', (tester) async {
    await pumpToggle(tester, textScale: 2.0);
    expect(tester.takeException(), isNull);
  });
}
