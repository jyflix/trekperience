import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/common/scene_hero.dart';
import 'package:trekperience/common/stone_rail.dart';
import 'package:trekperience/common/trek_stone.dart';
import 'package:trekperience/core/scenery/diorama.dart';
import 'package:trekperience/data/catalog/scenes.dart';
import 'package:trekperience/data/catalog/treks_data.dart';

import '../support/app.dart';

/// How far the land behind each stone has slid.
List<double> _slid(WidgetTester tester) => [
  for (final stone in tester.widgetList<TrekStone>(find.byType(TrekStone))) stone.shift!.value.dx,
];

void main() {
  setUpAll(loadFonts);

  testWidgets('the land slides behind the stones, but never past its own edge', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: Center(child: StoneRail(treks: catalogTreks.take(12).toList(), width: 190)),
      ),
      size: const Size(834, 600),
    );
    final before = _slid(tester);
    expect(before.take(3), [0, .8, 1]);

    final rail = find.byType(StoneRail);
    final finger = await tester.startGesture(tester.getCenter(rail));
    await finger.moveBy(const Offset(-24, 0));
    await finger.moveBy(const Offset(-4, 0));
    await tester.pump();
    final touched = _slid(tester);
    for (final (i, was) in before.take(3).indexed) {
      expect(touched[i], closeTo(was, .15), reason: 'a touch must not make the land jump');
    }
    await finger.up();

    for (final way in const [-900.0, -900.0, 1400.0]) {
      await tester.fling(rail, Offset(way / 3, 0), way.abs());
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(_slid(tester), everyElement(inInclusiveRange(-1, 1)));
      }
    }
  });

  testWidgets('a stone takes its land along the way it lies', (tester) async {
    final scene = Scenes.all['brahmatal']!, shift = ValueNotifier(const Offset(.8, 0));
    addTearDown(shift.dispose);
    const card = 'card';
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 190,
            height: 200,
            child: SceneHero.card(
              trekId: 'brahmatal',
              scene: scene,
              card: card,
              shift: shift,
              child: Diorama(scene: scene, shift: shift, alive: false),
            ),
          ),
        ),
      ),
    );
    SceneFlight.owner.value = card;
    addTearDown(() => SceneFlight.owner.value = null);
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => SceneHero.page(
              trekId: 'brahmatal',
              scene: scene,
              child: Diorama(scene: scene, alive: false),
            ),
          ),
        );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final flying = tester.widgetList<Diorama>(
      find.descendant(of: find.byType(Overlay), matching: find.byType(Diorama)),
    );
    expect(flying.where((one) => one.alive && one.shift == shift), hasLength(1));
  });
}
