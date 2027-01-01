import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trekperience/core/scenery/diorama.dart';
import 'package:trekperience/core/scenery/scene_spec.dart';

void main() {
  testWidgets('the rows below the edge get their mountains before anybody sees them', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(300, 400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const size = Size(300, 200);
    final places = [
      for (var i = 0; i < 9; i++)
        SceneSpec(seed: 7000 + i, land: Landform.alpine, ground: Ground.meadow),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: ListView(
          itemExtent: size.height,
          children: [for (final place in places) Diorama(scene: place, alive: false)],
        ),
      ),
    );
    bool has(int i) => SceneCache.has(places[i], size);
    expect((has(0), has(1)), (true, true));

    // One after each frame.
    expect((has(2), has(3)), (true, false));
    await tester.pump();
    expect((has(2), has(3)), (true, true));
    await tester.pump();
    expect(has(5), isFalse, reason: 'far away, and not laid out yet');
  });
}
