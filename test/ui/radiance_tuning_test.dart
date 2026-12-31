import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/ui/widgets/lunar_radiance.dart';
import 'package:moongazer/ui/widgets/radiance_tuner_sheet.dart';
import 'package:moongazer/ui/widgets/radiance_tuning.dart';

void main() {
  tearDown(() => radianceTuning.value = RadianceTuning.defaults);

  group('RadianceTuning', () {
    test('starts at exactly the shipped constants', () {
      const t = RadianceTuning.defaults;
      expect(t.rimAmp, LunarRadiance.rimAmp);
      expect(t.rimScale, LunarRadiance.rimScale);
      expect(t.coronaAmp, LunarRadiance.coronaAmp);
      expect(t.coronaEdgeStart, LunarRadiance.coronaEdgeStart);
      expect(t.coronaEdgeEnd, LunarRadiance.coronaEdgeEnd);
      expect(t.coronaDecay, LunarRadiance.coronaDecay);
      expect(t.hazeAmp, LunarRadiance.hazeAmp);
      expect(t.hazeScale, LunarRadiance.hazeScale);
      expect(t.hazeFadeStart, LunarRadiance.hazeFadeStart);
      expect(t.reach, LunarRadiance.reach);
      expect(t.intensity, LunarRadiance.intensity);
      expect(t.darkAccentAmp, LunarRadiance.darkAccentAmp);
      expect(t.tintRim, LunarRadiance.tintRim);
      expect(t.tintCorona, LunarRadiance.tintCorona);
      expect(t.tintHaze, LunarRadiance.tintHaze);
    });

    test('the live value starts at the defaults', () {
      expect(radianceTuning.value, same(RadianceTuning.defaults));
    });

    test('copyWith changes only what it is given', () {
      final t = RadianceTuning.defaults.copyWith(hazeAmp: 0.3);
      expect(t.hazeAmp, 0.3);
      expect(t.coronaAmp, LunarRadiance.coronaAmp);
      expect(t.tintHaze, LunarRadiance.tintHaze);
    });

    test('sanitised keeps every fade ending after it starts', () {
      final t = RadianceTuning.defaults
          .copyWith(
            reach: 0.6,
            hazeFadeStart: 2.0,
            coronaEdgeStart: 1.0,
            coronaEdgeEnd: 0.3,
          )
          .sanitised;
      expect(t.hazeFadeStart, lessThan(t.reach));
      expect(t.coronaEdgeEnd, greaterThan(t.coronaEdgeStart));
    });

    test('sanitised leaves sensible values alone', () {
      final t = RadianceTuning.defaults.sanitised;
      expect(t.reach, LunarRadiance.reach);
      expect(t.hazeFadeStart, LunarRadiance.hazeFadeStart);
      expect(t.coronaEdgeEnd, LunarRadiance.coronaEdgeEnd);
    });

    test('canvas size follows the live reach', () {
      expect(RadianceTuning.defaults.canvasSide(200),
          closeTo(LunarRadiance.canvasSide(200), 1e-9));
      expect(RadianceTuning.defaults.copyWith(reach: 2.0).canvasSide(200),
          closeTo(200 * 3.0, 1e-9));
    });

    test('copies out as Dart constants to paste back', () {
      final text = RadianceTuning.defaults.toDartConstants();
      expect(text, contains('rimAmp = 0.381'));
      expect(text, contains('reach = ${LunarRadiance.reach.toStringAsFixed(3)}'));
      expect(text, contains('tintHaze = [0.620, 0.760, 1.000]'));
      expect(text, contains('darkAccentAmp = 0.280'));
    });
  });

  group('glow tuner sheet', () {
    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showRadianceTuner(context),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('moving a slider changes the live glow, Reset restores it',
        (tester) async {
      await open(tester);
      expect(find.text('Glow tuner'), findsOneWidget);
      expect(radianceTuning.value.intensity, LunarRadiance.intensity);

      await tester.drag(
          find.byKey(const Key('tune-Overall strength')), const Offset(60, 0));
      await tester.pump();
      expect(radianceTuning.value.intensity,
          greaterThan(LunarRadiance.intensity));

      await tester.tap(find.byKey(const Key('tune-reset')));
      await tester.pump();
      expect(radianceTuning.value.intensity, LunarRadiance.intensity);
    });
  });
}
