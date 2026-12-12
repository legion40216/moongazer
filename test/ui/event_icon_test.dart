import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moongazer/core/models/next_lunar_event.dart';
import 'package:moongazer/ui/widgets/event_icon.dart';

void main() {
  testWidgets('every event kind paints without error', (tester) async {
    for (final kind in LunarEventKind.values) {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: EventIcon(kind: kind, size: 22)),
      ));
      expect(tester.takeException(), isNull, reason: kind.name);
      expect(find.byType(EventIcon), findsOneWidget, reason: kind.name);
    }
  });

  testWidgets('is hidden from screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: EventIcon(kind: LunarEventKind.apogee)),
    ));
    expect(find.bySemanticsLabel(RegExp(r'.+')), findsNothing);
    semantics.dispose();
  });

  test('repaints only when the kind changes', () {
    const a = EventIconPainter(LunarEventKind.apogee);
    expect(a.shouldRepaint(const EventIconPainter(LunarEventKind.apogee)), isFalse);
    expect(a.shouldRepaint(const EventIconPainter(LunarEventKind.perigee)), isTrue);
  });
}
