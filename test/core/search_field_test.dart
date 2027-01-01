import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/ui/search_field.dart';

import '../support/kit.dart';

void main() {
  setUpAll(loadFonts);

  late TextEditingController typed;
  late List<String> asked;
  setUp(() {
    typed = TextEditingController();
    asked = [];
    addTearDown(typed.dispose);
  });

  Widget field() => SearchField(
    controller: typed,
    hint: 'Name, city, company or phone',
    shortHint: 'Name or phone',
    onChanged: asked.add,
  );

  testWidgets('a cross clears it, once there is something to clear', (tester) async {
    await pumpPart(tester, field());
    expect(find.byTooltip('Clear the search'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Karthik');
    await tester.pump();
    await tester.tap(find.byTooltip('Clear the search'));
    await tester.pump();

    expect(typed.text, isEmpty);
    expect(asked, ['Karthik', '']);
    expect(find.byTooltip('Clear the search'), findsNothing);
  });

  testWidgets('the hint is whole, however large the letters are', (tester) async {
    await pumpPart(tester, field());
    expect(find.text('Name, city, company or phone'), findsOneWidget);

    await pumpPart(tester, field(), size: const Size(320, 640), textScale: 2);
    expect(find.text('Name or phone'), findsOneWidget);
  });

  // A button inside the field's own decoration is lost to screen readers, with
  // an error, while the field stands at the edge of a list.
  testWidgets('the cross can be found at the edge of a list', (tester) async {
    final semantics = tester.ensureSemantics();
    typed.text = 'Brahmatal';
    await pumpPart(
      tester,
      SizedBox(height: 300, child: ListView(children: [field(), const SizedBox(height: 900)])),
    );
    for (var y = 0.0; y < 60; y += 4) {
      tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(y);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'scrolled by $y');
    }
    semantics.dispose();
  });
}
