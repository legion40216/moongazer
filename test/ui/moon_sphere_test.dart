import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/ui/widgets/moon_canvas_widget.dart';
import 'package:moongazer/ui/widgets/moon_sphere.dart';

void main() {
  testWidgets('shows the 2D moon until the shader and textures are ready',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: MoonSphere(
            illumination: 0.169,
            elongation: 48.6,
            isNorthernHemisphere: true,
            size: 220,
          ),
        ),
      ),
    ));

    // Nothing has loaded yet on the first frame: the Moon is never blank.
    expect(find.byType(MoonCanvasWidget), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the size it was given', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: MoonSphere(
            key: Key('sphere'),
            illumination: 0.5,
            elongation: 90,
            isNorthernHemisphere: false,
            size: 180,
          ),
        ),
      ),
    ));

    expect(tester.getSize(find.byKey(const Key('sphere'))), const Size(180, 180));
  });
}
