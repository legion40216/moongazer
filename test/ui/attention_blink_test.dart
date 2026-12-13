import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/ui/widgets/attention_blink.dart';

void main() {
  final glow = find.byKey(const Key('attentionGlow'));

  for (final disableAnimations in [false, true]) {
    testWidgets(
        'shows only while blinking (animations off: $disableAnimations)',
        (tester) async {
      final key = GlobalKey<AttentionBlinkState>();
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: disableAnimations),
          child: AttentionBlink(
            key: key,
            child: const SizedBox(width: 200, height: 100),
          ),
        ),
      ));
      expect(glow, findsNothing);

      key.currentState!.blink();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(glow, findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      expect(glow, findsNothing);
    });
  }
}
