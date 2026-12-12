import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moongazer/ui/theme/app_theme.dart';
import 'package:moongazer/ui/widgets/app_choice_chip.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> pumpChips(WidgetTester tester, {required String selected}) {
    return tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Row(children: [
          for (final label in ['Auto', 'Northern'])
            AppChoiceChip(
              label: label,
              selected: label == selected,
              onSelected: () {},
            ),
        ]),
      ),
    ));
  }

  ChoiceChip chipFor(WidgetTester tester, String label) => tester.widget(
        find.ancestor(
          of: find.text(label),
          matching: find.byType(ChoiceChip),
        ),
      );

  testWidgets('the selected chip shows a check and the accent outline',
      (tester) async {
    await pumpChips(tester, selected: 'Auto');
    final chip = chipFor(tester, 'Auto');
    expect(chip.selected, isTrue);
    expect(chip.showCheckmark, isTrue);
    expect(chip.side!.color, AppColors.accent);
    expect(chip.side!.width, greaterThan(1));
  });

  testWidgets('an unselected chip is quiet: dim outline, no accent',
      (tester) async {
    await pumpChips(tester, selected: 'Auto');
    final chip = chipFor(tester, 'Northern');
    expect(chip.selected, isFalse);
    expect(chip.side!.color, AppColors.textDim);
    expect(chip.side!.width, 1);
  });

  testWidgets('tapping a chip reports the selection', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: AppChoiceChip(
          label: 'Southern',
          selected: false,
          onSelected: () => taps++,
        ),
      ),
    ));
    await tester.tap(find.text('Southern'));
    expect(taps, 1);
  });
}
