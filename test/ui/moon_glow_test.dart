import 'package:flutter_test/flutter_test.dart';
import 'dart:ui' show Color;
import 'package:moongazer/ui/widgets/moon_glow.dart';

void main() {
  group('MoonGlow v1.0 defaults', () {
    test('exposes the four agreed artistic controls', () {
      expect(MoonGlow.glowIntensity, 0.85);
      expect(MoonGlow.atmosphereScale, 1.24);
      expect(MoonGlow.darkSideIntensity, 0.12);
      expect(MoonGlow.hazeFalloffLit, 2.6);
    });

    test('keeps the shared palette and profile constants fixed', () {
      expect(MoonGlow.glowColorSunlit, const Color(0xFFDCE8FF));
      expect(MoonGlow.glowColorDark, const Color(0xFF6E8EC4));
      expect(MoonGlow.coreFalloff, 5.5);
      expect(MoonGlow.hazeFalloffDark, 4.2);
      expect(MoonGlow.coreMix, 0.6);
      expect(MoonGlow.phaseBias, 0.075);
      expect(MoonGlow.phaseWrap, 0.425);
    });

    test('canvas diameter follows atmosphereScale', () {
      expect(MoonGlow.canvasSide(200), closeTo(248, 1e-9));
    });

    test('controls remain inside their intended ranges', () {
      expect(MoonGlow.glowIntensity, inInclusiveRange(0, 5));
      expect(MoonGlow.atmosphereScale, inInclusiveRange(1.05, 1.50));
      expect(MoonGlow.darkSideIntensity, inInclusiveRange(0, 1.5));
      expect(MoonGlow.hazeFalloffLit, inInclusiveRange(1, 6));
    });
  });
}
