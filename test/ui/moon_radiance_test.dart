import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/ui/widgets/moon_sphere.dart';

void main() {
  group('Moon radiance tuning', () {
    test('the four contributions have independent controls', () {
      expect(MoonRadianceTuning.innerIntensity, greaterThan(0));
      expect(MoonRadianceTuning.midIntensity, greaterThan(0));
      expect(MoonRadianceTuning.outerIntensity, greaterThan(0));
      expect(MoonRadianceTuning.ambientIntensity, greaterThan(0));

      expect(MoonRadianceTuning.innerRadius,
          lessThan(MoonRadianceTuning.midRadius));
      expect(MoonRadianceTuning.midRadius,
          lessThan(MoonRadianceTuning.outerRadius));
      expect(MoonRadianceTuning.outerRadius,
          lessThanOrEqualTo(0.30));

      expect(MoonRadianceTuning.innerFalloff, greaterThan(0));
      expect(MoonRadianceTuning.midFalloff, greaterThan(0));
      expect(MoonRadianceTuning.outerFalloff, greaterThan(0));
      expect(MoonRadianceTuning.ambientFalloff, greaterThan(0));

      expect({
        MoonRadianceTuning.innerColor,
        MoonRadianceTuning.midColor,
        MoonRadianceTuning.outerColor,
        MoonRadianceTuning.ambientColor,
      }, hasLength(4));
    });
  });

  testWidgets('expanded shader bounds do not change MoonSphere layout size',
      (tester) async {
    const moonSize = 220.0;
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: MoonSphere(
            illumination: 0.5,
            elongation: 90,
            isNorthernHemisphere: true,
            size: moonSize,
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(MoonSphere)),
        const Size(moonSize, moonSize));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getSize(find.byType(MoonSphere)),
        const Size(moonSize, moonSize));
  });
}
