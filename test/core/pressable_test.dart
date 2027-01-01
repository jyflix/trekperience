import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/motion/pressable.dart';
import 'package:trekperience/core/theme/theme.dart';
import 'package:trekperience/core/ui/stone_road.dart';

Future<void> _show(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: TrailTheme.day,
    home: Scaffold(body: ListView(children: [child])),
  ),
);

/// What a screen reader hears, and whether a double tap does something there.
Map<String, bool> _heard(WidgetTester tester) => {
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.label.isNotEmpty) node.label: node.getSemanticsData().hasAction(SemanticsAction.tap),
};

void main() {
  testWidgets('a lone button does not lend its tap to the texts around it', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(
      tester,
      Column(
        children: [
          const Text('A long story.'),
          Pressable(onTap: () {}, child: const Text('Read on')),
        ],
      ),
    );
    expect(_heard(tester), {'A long story.': false, 'Read on': true});
    semantics.dispose();
  });

  testWidgets('every stone of a road is its own, though only one can be tapped', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(
      tester,
      StoneRoad(
        stops: [
          const RoadStop('Seen', done: true),
          RoadStop('Closed', onTap: () {}),
        ],
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(_heard(tester).values, [false, true]);
    semantics.dispose();
  });
}
